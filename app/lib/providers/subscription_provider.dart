import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:purchases_flutter/purchases_flutter.dart';

import '../core/events/app_events.dart';
import '../core/utils/api_client.dart';
import '../core/utils/auth_storage.dart';
import '../data/models/subscription_model.dart';

/// Hasil satu percobaan pembelian.
enum PurchaseOutcome { success, cancelled, failed }

/// State membership outlet aktif + pembelian lewat RevenueCat.
///
/// Alur: [load] -> status & katalog dari API, RevenueCat di-[logIn] dengan
/// `revenuecat_user` dari API -> [buy] membeli produk store lalu
/// mengklaimnya ke API (`POST /subscriptions/claim`) untuk outlet aktif.
class SubscriptionProvider with ChangeNotifier {
  SubscriptionProvider() {
    _eventSub = appEventBus.stream.where((e) => e is MembershipChanged).listen((
      _,
    ) {
      loadStatus(outletId: _watchedOutletId);
    });
  }

  StreamSubscription<AppEvent>? _eventSub;

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  static const _iosKey = String.fromEnvironment('REVENUECAT_IOS_API_KEY');
  static const _androidKey = String.fromEnvironment(
    'REVENUECAT_ANDROID_API_KEY',
  );

  OutletAccess? _access;
  List<SubscriptionPlan> _plans = [];
  List<SubscriptionPurchaseRecord> _history = [];
  Map<String, StoreProduct> _storeProducts = {};
  bool _isLoading = false;
  bool _isPurchasing = false;
  String? _error;
  String? _rcUser;
  bool _rcConfigured = false;

  OutletAccess? get access => _access;
  List<SubscriptionPlan> get plans => _plans;
  List<SubscriptionPurchaseRecord> get history => _history;
  bool get isLoading => _isLoading;
  bool get isPurchasing => _isPurchasing;
  String? get error => _error;

  /// Null bila status belum dimuat (pemanggil boleh fallback ke logika lama).
  List<String>? get features =>
      _access?.isExpired == true ? const [] : _access?.features;

  StoreProduct? storeProduct(String productId) => _storeProducts[productId];

  static String? get _platformKey {
    if (kIsWeb) return null;
    final key = Platform.isIOS || Platform.isMacOS ? _iosKey : _androidKey;
    return key.isEmpty || key.contains('PLACEHOLDER') ? null : key;
  }

  bool get storeAvailable => _platformKey != null;

  // ---------------------------------------------------------------------
  // Pembayaran langsung (Midtrans & transfer manual).
  // Hanya di Android: aturan App Store 3.1.1 mewajibkan IAP di iOS.
  // ---------------------------------------------------------------------

  PaymentOptions _paymentOptions = const PaymentOptions();
  List<PaymentOrder> _orders = [];

  PaymentOptions get paymentOptions => _paymentOptions;
  List<PaymentOrder> get orders => _orders;
  List<PaymentOrder> get openOrders => _orders.where((o) => o.isOpen).toList();

  static bool get directPaymentPlatform => !kIsWeb && Platform.isAndroid;

  bool get midtransAvailable =>
      directPaymentPlatform && _paymentOptions.midtransEnabled;
  bool get manualAvailable =>
      directPaymentPlatform && _paymentOptions.manualEnabled;
  bool get directAvailable => midtransAvailable || manualAvailable;

  Future<void> _loadPaymentOptions() async {
    if (!directPaymentPlatform) return;
    final res = await ApiClient.get(
      '/subscriptions/payment-options',
      token: AuthStorage.token,
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      _paymentOptions = PaymentOptions.fromJson(
        Map<String, dynamic>.from(data['data'] ?? {}),
      );
    }
  }

  Future<void> loadOrders(String? outletId) async {
    if (!directPaymentPlatform) return;
    final q = outletId == null ? '' : '?outlet_id=$outletId';
    final res = await ApiClient.get(
      '/subscriptions/orders$q',
      token: AuthStorage.token,
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      final payload = Map<String, dynamic>.from(data['data'] ?? {});
      _orders = (payload['orders'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => PaymentOrder.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    }
  }

  /// Buat order `MIDTRANS` atau `MANUAL`. Mengembalikan order atau pesan error.
  Future<(PaymentOrder?, String)> createOrder({
    required String outletId,
    required String productId,
    required String method,
  }) async {
    _isPurchasing = true;
    notifyListeners();
    try {
      final res = await ApiClient.post(
        '/subscriptions/orders',
        token: AuthStorage.token,
        body: {
          'outlet_id': outletId,
          'product_id': productId,
          'method': method,
        },
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['status'] == true) {
        final payload = Map<String, dynamic>.from(data['data'] ?? {});
        final order = PaymentOrder.fromJson(
          Map<String, dynamic>.from(payload['order'] ?? {}),
        );
        _orders = [order, ..._orders.where((o) => o.id != order.id)];
        return (order, 'Order dibuat');
      }
      return (null, data['message']?.toString() ?? 'Gagal membuat order');
    } catch (e) {
      return (null, 'Gagal membuat order: $e');
    } finally {
      _isPurchasing = false;
      notifyListeners();
    }
  }

  /// Ambil status terbaru order (server juga menyinkronkan Midtrans).
  Future<PaymentOrder?> refreshOrder(String orderId, String outletId) async {
    final res = await ApiClient.get(
      '/subscriptions/orders/$orderId?outlet_id=$outletId',
      token: AuthStorage.token,
    );
    final data = jsonDecode(res.body);
    if (res.statusCode != 200 || data['status'] != true) return null;
    final payload = Map<String, dynamic>.from(data['data'] ?? {});
    final order = PaymentOrder.fromJson(
      Map<String, dynamic>.from(payload['order'] ?? {}),
    );
    if (payload['access'] is Map) {
      _access = OutletAccess.fromJson(
        Map<String, dynamic>.from(payload['access']),
      );
    }
    _replaceOrder(order);
    if (order.isPaid) await _loadHistory(outletId);
    notifyListeners();
    return order;
  }

  Future<(PaymentOrder?, String)> uploadProof({
    required PaymentOrder order,
    required File file,
    String note = '',
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(
          '${ApiClient.baseUrl}/subscriptions/orders/${order.id}/proof',
        ),
      );
      request.headers['Authorization'] = 'Bearer ${AuthStorage.token}';
      request.fields['outlet_id'] = order.outletId;
      if (note.isNotEmpty) request.fields['note'] = note;
      request.files.add(await http.MultipartFile.fromPath('proof', file.path));
      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );
      final data = jsonDecode(await streamed.stream.bytesToString());
      if (streamed.statusCode == 200 && data['status'] == true) {
        final updated = PaymentOrder.fromJson(
          Map<String, dynamic>.from(data['data'] ?? {}),
        );
        _replaceOrder(updated);
        notifyListeners();
        return (updated, 'Bukti terkirim, menunggu verifikasi admin');
      }
      return (null, data['message']?.toString() ?? 'Gagal mengunggah bukti');
    } catch (e) {
      return (null, 'Gagal mengunggah bukti: $e');
    }
  }

  Future<bool> cancelOrder(PaymentOrder order) async {
    final res = await ApiClient.post(
      '/subscriptions/orders/${order.id}/cancel',
      token: AuthStorage.token,
      body: {'outlet_id': order.outletId},
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      _replaceOrder(
        PaymentOrder.fromJson(Map<String, dynamic>.from(data['data'] ?? {})),
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  void _replaceOrder(PaymentOrder order) {
    final i = _orders.indexWhere((o) => o.id == order.id);
    if (i >= 0) {
      _orders[i] = order;
    } else {
      _orders = [order, ..._orders];
    }
  }

  Future<void> loadStatus({String? outletId}) async {
    try {
      final q = outletId == null ? '' : '?outlet_id=$outletId';
      final res = await ApiClient.get(
        '/subscriptions/status$q',
        token: AuthStorage.token,
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['status'] == true) {
        final payload = Map<String, dynamic>.from(data['data'] ?? {});
        _access = OutletAccess.fromJson(
          Map<String, dynamic>.from(payload['access'] ?? {}),
        );
        final rcUser = payload['revenuecat_user']?.toString() ?? '';
        _rcUser = rcUser.isEmpty ? null : rcUser;
        _error = null;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⛔ subscription status: $e');
    }
  }

  /// Muat status, katalog, riwayat, dan harga dari store.
  Future<void> load({String? outletId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await loadStatus(outletId: outletId);
      await Future.wait([
        _loadPlans(),
        _loadHistory(outletId),
        _loadPaymentOptions(),
        loadOrders(outletId),
      ]);
      await _loadStoreProducts();
    } catch (e) {
      _error = 'Gagal memuat paket langganan';
      debugPrint('⛔ subscription load: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadPlans() async {
    final res = await ApiClient.get(
      '/subscriptions/plans',
      token: AuthStorage.token,
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      _plans = (data['data'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SubscriptionPlan.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
  }

  Future<void> _loadHistory(String? outletId) async {
    final q = outletId == null ? '' : '?outlet_id=$outletId';
    final res = await ApiClient.get(
      '/subscriptions/history$q',
      token: AuthStorage.token,
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      _history = (data['data'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => SubscriptionPurchaseRecord.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    }
  }

  Future<bool> _ensureRevenueCat() async {
    final key = _platformKey;
    if (key == null || _rcUser == null) return false;
    if (!_rcConfigured) {
      await Purchases.configure(
        PurchasesConfiguration(key)..appUserID = _rcUser,
      );
      _rcConfigured = true;
    } else {
      await Purchases.logIn(_rcUser!);
    }
    return true;
  }

  Future<void> _loadStoreProducts() async {
    if (!await _ensureRevenueCat()) return;
    final ids = _plans
        .expand((p) => p.products)
        .map((p) => p.productId)
        .where((id) => id.isNotEmpty)
        .toList();
    if (ids.isEmpty) return;
    try {
      final products = await Purchases.getProducts(
        ids,
        productCategory: ProductCategory.nonSubscription,
      );
      _storeProducts = {for (final p in products) p.identifier: p};
    } catch (e) {
      debugPrint('⛔ RevenueCat getProducts: $e');
    }
  }

  /// Beli [productId] untuk [outletId], lalu klaim ke API.
  Future<(PurchaseOutcome, String)> buy({
    required String outletId,
    required String productId,
  }) async {
    final product = _storeProducts[productId];
    if (product == null) {
      return (PurchaseOutcome.failed, 'Produk belum tersedia di store');
    }
    _isPurchasing = true;
    notifyListeners();
    try {
      if (!await _ensureRevenueCat()) {
        return (PurchaseOutcome.failed, 'Pembayaran store belum dikonfigurasi');
      }
      final result = await Purchases.purchase(
        PurchaseParams.storeProduct(product),
      );
      final txId = result.storeTransaction.transactionIdentifier;
      return await claim(
        outletId: outletId,
        productId: productId,
        transactionId: txId,
      );
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        return (PurchaseOutcome.cancelled, 'Pembelian dibatalkan');
      }
      return (PurchaseOutcome.failed, e.message ?? 'Pembelian gagal');
    } catch (e) {
      return (PurchaseOutcome.failed, 'Pembelian gagal: $e');
    } finally {
      _isPurchasing = false;
      notifyListeners();
    }
  }

  /// Klaim transaksi ke API. Aman diulang (idempoten di server).
  Future<(PurchaseOutcome, String)> claim({
    required String outletId,
    required String productId,
    required String transactionId,
  }) async {
    final res = await ApiClient.post(
      '/subscriptions/claim',
      token: AuthStorage.token,
      body: {
        'outlet_id': outletId,
        'product_id': productId,
        'transaction_id': transactionId,
      },
    );
    final data = jsonDecode(res.body);
    if (res.statusCode == 200 && data['status'] == true) {
      final payload = Map<String, dynamic>.from(data['data'] ?? {});
      _access = OutletAccess.fromJson(
        Map<String, dynamic>.from(payload['access'] ?? {}),
      );
      await _loadHistory(outletId);
      notifyListeners();
      return (PurchaseOutcome.success, 'Langganan outlet aktif');
    }
    return (
      PurchaseOutcome.failed,
      data['message']?.toString() ??
          'Pembayaran berhasil tetapi aktivasi gagal. Coba lagi dari halaman Membership.',
    );
  }

  /// Klaim ulang pembelian store yang belum tercatat di server (mis. app
  /// tertutup sebelum klaim selesai) ke [outletId]. Mengembalikan jumlah
  /// transaksi yang berhasil diaktifkan.
  Future<int> restoreUnclaimed(String outletId) async {
    if (!await _ensureRevenueCat()) return 0;
    final known = _plans
        .expand((p) => p.products)
        .map((p) => p.productId)
        .toSet();
    final info = await Purchases.getCustomerInfo();
    var restored = 0;
    for (final tx in info.nonSubscriptionTransactions) {
      if (!known.contains(tx.productIdentifier)) continue;
      final res = await ApiClient.post(
        '/subscriptions/claim',
        token: AuthStorage.token,
        body: {
          'outlet_id': outletId,
          'product_id': tx.productIdentifier,
          'transaction_id': tx.transactionIdentifier,
        },
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 &&
          data['status'] == true &&
          data['data']?['already_claimed'] != true) {
        restored++;
      }
    }
    if (restored > 0) await load(outletId: outletId);
    return restored;
  }

  String? _watchedOutletId;

  /// Dipanggil saat outlet aktif berganti (login, switch outlet, logout).
  void onOutletChanged(String? outletId) {
    if (outletId == _watchedOutletId) return;
    _watchedOutletId = outletId;
    if (outletId == null) {
      Future.microtask(clear);
      return;
    }
    Future.microtask(() => loadStatus(outletId: outletId));
  }

  void clear() {
    _access = null;
    _plans = [];
    _history = [];
    _storeProducts = {};
    _orders = [];
    notifyListeners();
  }
}
