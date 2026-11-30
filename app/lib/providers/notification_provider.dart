import 'dart:async';
import 'dart:convert';
import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:flutter/material.dart';
import '../../data/models/notif_model.dart';

class NotificationProvider extends ChangeNotifier {
  List<NotifModel> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  String? _token;
  Future<void>? _fetchFuture;
  bool _forceFetchQueued = false;
  bool _socketConnected = false;
  Timer? _refreshRetry;
  bool _disposed = false;

  StreamSubscription? _eventSubscription;

  List<NotifModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;

  NotificationProvider() {
    _listenToEvents();
  }

  // Setup token TANPA auto-fetch untuk menghindari double request saat startup
  void setToken(String? token) {
    if (token != _token) {
      _notifications = [];
      _unreadCount = 0;
      if (_fetchFuture != null && token != null) _forceFetchQueued = true;
    }
    _token = token;
    // fetchNotifications() dihapus dari sini karena sudah dipanggil paralel di AppProvider
  }

  void _listenToEvents() {
    _eventSubscription = appEventBus.stream.listen((event) {
      debugPrint("🎯 Step 3: Provider nangkep event: ${event.runtimeType}");
      if (event is SystemNotificationReceived) {
        debugPrint("🎯 Step 4: Menjalankan fetchNotifications()");
        unawaited(fetchNotifications(force: true));
        _refreshRetry?.cancel();
        _refreshRetry = Timer(
          const Duration(milliseconds: 800),
          () => fetchNotifications(force: true),
        );
      } else if (event is SocketStatusChanged) {
        debugPrint("🎯 Step 4: Socket status changed: ${event.isConnected}");
        if (event.isConnected && !_socketConnected) {
          unawaited(fetchNotifications(force: true));
        }
        _socketConnected = event.isConnected;
      } else if (event is OutletSwitched) {
        debugPrint("🎯 Step 4: App data refreshed, fetch notifications...");
        unawaited(fetchNotifications(force: true));
      } else if (event is UserLoggedOut) {
        _refreshRetry?.cancel();
        setToken(null);
        notifyListeners();
      }
    });
  }

  Future<void> fetchNotifications({bool force = false}) async {
    if (_token == null || _disposed) return;
    if (_fetchFuture != null) {
      if (force) _forceFetchQueued = true;
      return _fetchFuture!;
    }

    _fetchFuture = _fetchNotifications(force: force);
    try {
      return await _fetchFuture!;
    } finally {
      _fetchFuture = null;
      if (_forceFetchQueued) {
        _forceFetchQueued = false;
        await fetchNotifications(force: true);
      }
    }
  }

  Future<void> _fetchNotifications({required bool force}) async {
    final token = _token;
    if (_notifications.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      // FIX: Hapus trailing slash "/" agar tidak kena redirect 301
      final res = force
          ? await ApiClient.get("/notifications?refresh=1", token: token)
          : await ApiClient.getWithCache("/notifications", token: token);
      if (token != _token || _disposed) return;

      if (res.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(res.body);
        final List data = body['data'] ?? [];
        _notifications = data.map((e) => NotifModel.fromJson(e)).toList();
        _updateUnreadCount();
      }
    } catch (e) {
      debugPrint("❌ Fetch Notif Error: $e");
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> markAsRead(int nrId) async {
    if (_token == null) return;
    try {
      // FIX: Pastikan endpoint bersih dari slash di akhir
      final res = await ApiClient.patch(
        "/notifications/read/$nrId",
        token: _token,
      );
      if (res.statusCode == 200) {
        final index = _notifications.indexWhere((n) => n.id == nrId);
        if (index != -1 && _notifications[index].status == 0) {
          _notifications[index] = _notifications[index].copyWith(status: 1);
          _updateUnreadCount();
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint("❌ Read Notif Error: $e");
    }
  }

  Future<void> markAllRead() async {
    if (_token == null || _unreadCount == 0) return;
    try {
      // FIX: Bersihkan endpoint
      final res = await ApiClient.patch(
        "/notifications/read-all",
        token: _token,
      );
      if (res.statusCode == 200) {
        _notifications = _notifications
            .map((n) => n.copyWith(status: 1))
            .toList();
        _updateUnreadCount();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("❌ Read All Error: $e");
    }
  }

  Future<void> markSelectedRead(Set<int> ids) async {
    if (_token == null || ids.isEmpty) return;
    try {
      final res = await ApiClient.patch(
        "/notifications/read-selected",
        token: _token,
        body: {"ids": ids.toList()},
      );
      if (res.statusCode == 200) {
        _notifications = _notifications.map((n) {
          return ids.contains(n.id) ? n.copyWith(status: 1) : n;
        }).toList();
        _updateUnreadCount();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("❌ Read Selected Error: $e");
    }
  }

  Future<void> deleteSelected(Set<int> ids) async {
    if (_token == null || ids.isEmpty) return;
    try {
      final res = await ApiClient.patch(
        "/notifications/delete-selected",
        token: _token,
        body: {"ids": ids.toList()},
      );
      if (res.statusCode == 200) {
        _notifications = _notifications
            .where((n) => !ids.contains(n.id))
            .toList();
        _updateUnreadCount();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("❌ Delete Selected Error: $e");
    }
  }

  void _updateUnreadCount() {
    _unreadCount = _notifications.where((n) => n.status == 0).length;
  }

  @override
  void dispose() {
    _disposed = true;
    _forceFetchQueued = false;
    _refreshRetry?.cancel();
    _eventSubscription?.cancel();
    super.dispose();
  }
}

extension NotifModelX on NotifModel {
  NotifModel copyWith({int? status}) {
    return NotifModel(
      id: id,
      masterId: masterId,
      judul: judul,
      pesan: pesan,
      kategori: kategori,
      imageUrl: imageUrl,
      status: status ?? this.status,
      createdAt: createdAt,
      notificationType: notificationType,
      ctaLabel: ctaLabel,
      schemaVersion: schemaVersion,
      payload: payload,
    );
  }
}
