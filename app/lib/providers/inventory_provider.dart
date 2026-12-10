import 'dart:convert';
import 'dart:async';

import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class InventoryProvider extends ChangeNotifier {
  StreamSubscription<AppEvent>? _eventSub;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;
  int _totalItems = 0;
  int _lowStock = 0;
  int _outOfStock = 0;
  List<Map<String, dynamic>> _items = const [];
  List<Map<String, dynamic>> _categories = const [];
  Map<String, dynamic>? _setting;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;
  int get totalItems => _totalItems;
  int get lowStock => _lowStock;
  int get outOfStock => _outOfStock;
  List<Map<String, dynamic>> get items => _items;
  List<Map<String, dynamic>> get categories => _categories;
  List<Map<String, dynamic>> _units = [];

  /// ID barang terakhir yang disimpan (untuk unggah foto setelah buat baru).
  String? lastSavedItemID;
  List<Map<String, dynamic>> get units => _units;
  Map<String, dynamic>? get setting => _setting;

  InventoryProvider() {
    _eventSub = appEventBus.stream.listen((event) {
      if (event is OutletSwitched) {
        _units = [];
        _hasLoaded = false;
        _error = null;
        notifyListeners();
      }
      if (event is UserLoggedOut) _resetForLogout();
    });
  }
  bool get isStockAdjustmentDue {
    if (_setting?['reminder_enabled'] != true) return false;
    final lastReminder = DateTime.tryParse(
      _setting?['last_reminder_at']?.toString() ?? '',
    );
    if (lastReminder == null) return false;
    final lastAdjusted = DateTime.tryParse(
      _setting?['last_adjusted_at']?.toString() ?? '',
    );
    return lastAdjusted == null || lastAdjusted.isBefore(lastReminder);
  }

  String _message(Map<String, dynamic> body, String fallback) =>
      body['message']?.toString() ?? fallback;

  void _resetForLogout() {
    _units = [];
    _hasLoaded = false;
    _isLoading = false;
    _error = null;
    _totalItems = 0;
    _lowStock = 0;
    _outOfStock = 0;
    _items = const [];
    _categories = const [];
    _setting = null;
    notifyListeners();
  }

  Future<void> fetchOverview({String query = '', String status = ''}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final params = <String>[];
      if (query.trim().isNotEmpty) {
        params.add('q=${Uri.encodeQueryComponent(query.trim())}');
      }
      if (status.isNotEmpty) params.add('status=$status');
      final suffix = params.isEmpty ? '' : '?${params.join('&')}';
      final response = await ApiClient.get(
        '/inventory$suffix',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200 || body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal memuat inventory');
      }
      final data = body['data'] as Map<String, dynamic>? ?? const {};
      final summary = data['summary'] as Map<String, dynamic>? ?? const {};
      _totalItems = (summary['total_items'] as num?)?.toInt() ?? 0;
      _lowStock = (summary['low_stock'] as num?)?.toInt() ?? 0;
      _outOfStock = (summary['out_of_stock'] as num?)?.toInt() ?? 0;
      _items = List<Map<String, dynamic>>.from(data['items'] ?? const []);
      _categories = List<Map<String, dynamic>>.from(
        data['categories'] ?? const [],
      );
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      debugPrint('InventoryProvider: $error');
    } finally {
      _isLoading = false;
      _hasLoaded = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<bool> adjustStock({
    required String itemID,
    required String type,
    required double quantity,
    String note = '',
  }) async {
    try {
      final response = await ApiClient.post(
        '/inventory/items/$itemID/stock',
        token: AuthStorage.token,
        body: {'type': type, 'quantity': quantity, 'note': note},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) throw Exception(body['message']);
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<Map<String, dynamic>?> batchUpdateStock(
    List<Map<String, dynamic>> items,
  ) async {
    _error = null;
    try {
      final response = await ApiClient.post(
        '/inventory/stock-updates',
        token: AuthStorage.token,
        body: {'items': items},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Update stok gagal'));
      }
      final result = Map<String, dynamic>.from(body['data'] ?? const {});
      return result;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<Map<String, dynamic>?> reconcileStock(
    List<Map<String, dynamic>> items, {
    required String defaultReason,
  }) async {
    _error = null;
    try {
      final response = await ApiClient.post(
        '/inventory/stock-adjustments',
        token: AuthStorage.token,
        body: {'default_reason': defaultReason, 'items': items},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Sesuaikan Stok gagal'));
      }
      await fetchOverview();
      await fetchSetting();
      return Map<String, dynamic>.from(body['data'] ?? const {});
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchAdjustmentSessions() async {
    final response = await ApiClient.get(
      '/inventory/stock-adjustments',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat riwayat penyesuaian stok'));
    }
    return List<Map<String, dynamic>>.from(body['data'] ?? const []);
  }

  Future<bool> saveItem({
    String? id,
    required String name,
    required String categoryID,
    required String unit,
    required String usageUnit,
    required double usageConversion,
    required double minimumStock,
    double initialStock = 0,
    double? purchaseTotal,
    String? supplier,
    String? note,
  }) async {
    _error = null;
    lastSavedItemID = id;
    try {
      final existing = id == null
          ? null
          : _items.firstWhere((row) => row['id'] == id, orElse: () => {});
      final payload = {
        'supplier': supplier ?? existing?['supplier'] ?? '',
        'note': note ?? existing?['note'] ?? '',
        'name': name,
        'category_id': categoryID,
        'unit': unit,
        'usage_unit': usageUnit,
        'usage_conversion': usageConversion,
        'minimum_stock': minimumStock,
        if (id == null) 'stock': initialStock,
        if (id == null && purchaseTotal != null)
          'purchase_total': purchaseTotal,
      };
      final response = id == null
          ? await ApiClient.post(
              '/inventory/items',
              token: AuthStorage.token,
              body: payload,
            )
          : await ApiClient.put(
              '/inventory/items/$id',
              token: AuthStorage.token,
              body: payload,
            );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal menyimpan barang'));
      }
      final data = body['data'];
      if (data is Map && data['id'] != null) {
        lastSavedItemID = data['id'].toString();
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteItem(String id) async {
    _error = null;
    try {
      final response = await ApiClient.delete(
        '/inventory/items/$id',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal mengarsipkan barang'));
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchArchivedItems({
    String query = '',
  }) async {
    final trimmed = query.trim();
    final suffix = trimmed.isEmpty
        ? ''
        : '?q=${Uri.encodeQueryComponent(trimmed)}';
    final response = await ApiClient.get(
      '/inventory/items/archived$suffix',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat barang yang diarsipkan'));
    }
    return List<Map<String, dynamic>>.from(body['data'] ?? const []);
  }

  Future<bool> restoreItem(String id) async {
    _error = null;
    try {
      final response = await ApiClient.post(
        '/inventory/items/$id/restore',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal memulihkan barang'));
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> permanentlyDeleteItem(String id) async {
    _error = null;
    try {
      final response = await ApiClient.delete(
        '/inventory/items/$id/permanent',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal menghapus barang permanen'));
      }
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchMovements(String itemID) async {
    final response = await ApiClient.get(
      '/inventory/items/$itemID/movements?limit=50',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat riwayat stok'));
    }
    return List<Map<String, dynamic>>.from(body['data'] ?? const []);
  }

  Future<List<Map<String, dynamic>>> fetchAllMovements({
    String type = '',
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final params = <String>[];
    if (type.isNotEmpty) params.add('type=${Uri.encodeQueryComponent(type)}');
    String date(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    if (startDate != null) params.add('start_date=${date(startDate)}');
    if (endDate != null) params.add('end_date=${date(endDate)}');
    final suffix = params.isEmpty ? '' : '?${params.join('&')}';
    final response = await ApiClient.get(
      '/inventory/movements$suffix',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat riwayat inventory'));
    }
    return List<Map<String, dynamic>>.from(body['data'] ?? const []);
  }

  Future<Map<String, dynamic>> fetchAnalytics({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    String date(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final params = <String>[];
    if (startDate != null) params.add('start_date=${date(startDate)}');
    if (endDate != null) params.add('end_date=${date(endDate)}');
    final suffix = params.isEmpty ? '' : '?${params.join('&')}';
    final response = await ApiClient.get(
      '/inventory/analytics$suffix',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat analitik inventory'));
    }
    return Map<String, dynamic>.from(body['data'] ?? const {});
  }

  Future<Map<String, dynamic>> fetchSetting() async {
    final response = await ApiClient.get(
      '/inventory/settings',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] != true) {
      throw Exception(_message(body, 'Gagal memuat pengaturan inventory'));
    }
    _setting = Map<String, dynamic>.from(body['data'] ?? const {});
    notifyListeners();
    return _setting!;
  }

  Future<bool> saveSetting(Map<String, dynamic> setting) async {
    _error = null;
    try {
      final response = await ApiClient.put(
        '/inventory/settings',
        token: AuthStorage.token,
        body: setting,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal menyimpan pengaturan'));
      }
      await fetchSetting();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> saveCategory({
    String? id,
    required String name,
    required String iconKey,
  }) async {
    _error = null;
    try {
      final response = id == null
          ? await ApiClient.post(
              '/inventory/categories',
              token: AuthStorage.token,
              body: {'name': name, 'icon_key': iconKey},
            )
          : await ApiClient.put(
              '/inventory/categories/$id',
              token: AuthStorage.token,
              body: {'name': name, 'icon_key': iconKey},
            );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal menyimpan kategori');
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCategory(String id) async {
    _error = null;
    try {
      final response = await ApiClient.delete(
        '/inventory/categories/$id',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal menghapus kategori');
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> fetchUnits() async {
    try {
      final response = await ApiClient.get(
        '/inventory/units',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] == true) {
        _units = List<Map<String, dynamic>>.from(
          (body['data'] as List? ?? []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> saveUnit({String? id, required String name}) async {
    _error = null;
    try {
      final response = id == null
          ? await ApiClient.post(
              '/inventory/units',
              token: AuthStorage.token,
              body: {'name': name},
            )
          : await ApiClient.put(
              '/inventory/units/$id',
              token: AuthStorage.token,
              body: {'name': name},
            );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal menyimpan satuan');
      }
      await fetchUnits();
      if (id != null) await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteUnit(String id) async {
    _error = null;
    try {
      final response = await ApiClient.delete(
        '/inventory/units/$id',
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(body['message'] ?? 'Gagal menghapus satuan');
      }
      await fetchUnits();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> uploadItemPhoto(String itemID, String path) async {
    _error = null;
    try {
      final request = http.MultipartRequest(
        'POST',
        ApiClient.buildUri('/inventory/items/$itemID/photo'),
      );
      request.headers['Authorization'] = 'Bearer ${AuthStorage.token}';
      request.files.add(await http.MultipartFile.fromPath('foto', path));
      final response = await http.Response.fromStream(await request.send());
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['status'] != true) {
        throw Exception(_message(body, 'Gagal mengunggah foto'));
      }
      await fetchOverview();
      return true;
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
