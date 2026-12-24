import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      final outletId = _watchedOutletId;
      loadStatus(outletId: outletId);
      if (outletId != null) {
        loadOrders(outletId);
        if (_walletLoaded) loadWallet(outletId);
      }
    });
  }

  StreamSubscription<AppEvent>? _eventSub;

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  static const _iosKey = String.fromEnvironment('REVENUECAT_IOS_API_KEY');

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

  /// Durasi minimal (bulan, tanpa bonus) yang boleh dibeli outlet ini,
  /// mengikuti pembelian berbayar terakhir. 0 = bebas.
  int _minDurationMonths = 0;
  int get minDurationMonths => _minDurationMonths;
  bool get isLoading => _isLoading;
  bool get isPurchasing => _isPurchasing;
  String? get error => _error;

  /// Null bila status belum dimuat (pemanggil boleh fallback ke logika lama).
  List<String>? get features =>
      _access?.isExpired == true ? const [] : _access?.features;

  StoreProduct? storeProduct(String productId) => _storeProducts[productId];

  /// Pembelian lewat store hanya di iOS (wajib In-App Purchase). Android
  /// memakai Duitku dan transfer manual saja, jadi RevenueCat tidak dipakai
  /// di sana dan harga Android cukup diatur di admin-web.
  static String? get _platformKey {
    if (kIsWeb || !(Platform.isIOS || Platform.isMacOS)) return null;
    final key = _iosKey;
    return key.isEmpty || key.contains('PLACEHOLDER') ? null : key;
  }

  bool get storeAvailable => _platformKey != null;

  // ---------------------------------------------------------------------
  // Pembayaran langsung (Duitku & transfer manual).
  // Hanya di Android: aturan App Store 3.1.1 mewajibkan IAP di iOS.
  // ---------------------------------------------------------------------

  PaymentOptions _paymentOptions = const PaymentOptions();
  List<PaymentOrder> _orders = [];

  PaymentOptions get paymentOptions => _paymentOptions;
  List<PaymentOrder> get orders => _orders;

  /// Order membership yang masih terbuka (order top up tampil di halaman Saldo).
  List<PaymentOrder> get openOrders =>
      _orders.where((o) => o.isOpen && !o.isTopup).toList();
  List<PaymentOrder> get openTopupOrders =>
      _orders.where((o) => o.isOpen && o.isTopup).toList();

  static bool get directPaymentPlatform => !kIsWeb && Platform.isAndroid;

  bool get duitkuAvailable =>
      directPaymentPlatform && _paymentOptions.duitkuEnabled;
  bool get manualAvailable =>
      directPaymentPlatform && _paymentOptions.manualEnabled;
  bool get directAvailable => duitkuAvailable || manualAvailable;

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

  /// Pratinjau hari tambahan dari sisa paket lama bila membeli [productId].
  /// Null kalau gagal dimuat (checkout tetap jalan tanpa pratinjau).
  Future<UpgradeQuote?> upgradeQuote(String outletId, String productId) async {
    try {
      final res = await ApiClient.get(
        '/subscriptions/upgrade-quote?outlet_id=$outletId&product_id=$productId',
        token: AuthStorage.token,
      );
      final data = jsonDecode(res.body);
      if (res.statusCode != 200 || data['status'] != true) return null;
      return UpgradeQuote.fromJson(
        Map<String, dynamic>.from(data['data'] ?? {}),
      );
    } catch (_) {
      return null;
    }
  }

  /// Biaya upgrade sisa masa aktif ke [toPlan]. Null kalau tidak tersedia.
  Future<RemainderQuote?> remainderQuote(String outletId, String toPlan) async {
    try {
      final res = await ApiClient.get(
        '/subscriptions/upgrade-remainder?outlet_id=$outletId&to_plan=$toPlan',
        token: AuthStorage.token,
      );
      final data = jsonDecode(res.body);
      if (res.statusCode != 200 || data['status'] != true) return null;
      final q = RemainderQuote.fromJson(
        Map<String, dynamic>.from(data['data'] ?? {}),
      );
      return q.available ? q : null;
    } catch (_) {
      return null;
    }
  }

  /// Buat order `DUITKU` atau `MANUAL`. Mengembalikan order atau pesan error.
  Future<(PaymentOrder?, String)> createOrder({
    required String outletId,
    required String productId,
    required String method,
    String kind = 'MEMBERSHIP',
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
          'kind': kind,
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

  /// Ambil status terbaru order (server juga menyinkronkan Duitku).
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
        if (outletId != null) loadWallet(outletId),
      ]);
      await _loadStoreProducts();
      if (await retryPendingClaims() > 0) {
        await _loadHistory(outletId);
      }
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
    await _loadMinDuration(q);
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

  Future<void> _loadMinDuration(String query) async {
    try {
      final res = await ApiClient.get(
        '/subscriptions/min-duration$query',
        token: AuthStorage.token,
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['status'] == true) {
        final d = data['data'];
        _minDurationMonths = d is Map
            ? (d['min_duration_months'] as num?)?.toInt() ?? 0
            : 0;
      }
    } catch (_) {
      // Gagal dimuat: tampilkan semua durasi, server tetap menegakkan aturan.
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
    _PendingClaim? intent;
    try {
      if (!await _ensureRevenueCat()) {
        return (PurchaseOutcome.failed, 'Pembayaran store belum dikonfigurasi');
      }
      // Catat niat beli dulu: bila app tertutup sebelum klaim, pembelian
      // tetap bisa dipulihkan ke outlet yang benar.
      intent = _PendingClaim(
        outletId: outletId,
        productId: productId,
        startedAt: DateTime.now(),
      );
      await _savePending(intent);
      final result = await Purchases.purchase(
        PurchaseParams.storeProduct(product),
      );
      final txId = result.storeTransaction.transactionIdentifier;
      await _savePending(intent.withTx(txId));
      final outcome = await claim(
        outletId: outletId,
        productId: productId,
        transactionId: txId,
      );
      if (outcome.$1 == PurchaseOutcome.success) {
        await _removePending(intent);
        return outcome;
      }
      return (
        PurchaseOutcome.failed,
        '${outcome.$2} Pembayaran tersimpan dan akan dicoba aktifkan otomatis.',
      );
    } on PlatformException catch (e) {
      if (intent != null) await _removePending(intent);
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

  // ---------------------------------------------------------------------
  // Pemulihan pembelian store yang belum terklaim.
  // ---------------------------------------------------------------------

  static const _pendingKey = 'membership_pending_claims';
  static const _pendingMaxAge = Duration(days: 30);

  Future<List<_PendingClaim>> _readPending() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final now = DateTime.now();
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((e) => _PendingClaim.fromJson(Map<String, dynamic>.from(e)))
          .where((p) => now.difference(p.startedAt) < _pendingMaxAge)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writePending(List<_PendingClaim> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingKey,
      jsonEncode(list.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> _savePending(_PendingClaim claim) async {
    final list = await _readPending();
    list.removeWhere((p) => p.key == claim.key);
    list.add(claim);
    await _writePending(list);
  }

  Future<void> _removePending(_PendingClaim claim) async {
    final list = await _readPending();
    list.removeWhere((p) => p.key == claim.key);
    await _writePending(list);
  }

  /// Kirim satu klaim; true bila outlet kini memegang transaksi itu
  /// (baru diaktifkan, atau sudah pernah diklaim ke outlet yang sama).
  Future<(bool ok, bool fresh)> _postClaim(
    String outletId,
    String productId,
    String txId,
  ) async {
    final topup = isTopupProduct(productId);
    final res = await ApiClient.post(
      topup ? '/subscriptions/wallet/claim-iap' : '/subscriptions/claim',
      token: AuthStorage.token,
      body: {
        'outlet_id': outletId,
        'product_id': productId,
        'transaction_id': txId,
      },
    );
    final data = jsonDecode(res.body);
    final ok = res.statusCode == 200 && data['status'] == true;
    if (ok && topup && data['data']?['wallet'] is Map) {
      _wallet = WalletSummary.fromJson(
        Map<String, dynamic>.from(data['data']['wallet']),
      );
    }
    return (ok, ok && data['data']?['already_claimed'] != true);
  }

  /// Ulangi klaim yang tertunda di perangkat ini ke outlet asalnya. Dipanggil
  /// otomatis saat halaman membership dimuat. Mengembalikan jumlah yang aktif.
  Future<int> retryPendingClaims() async {
    final pending = await _readPending();
    if (pending.isEmpty || !await _ensureRevenueCat()) return 0;
    List<StoreTransaction>? storeTxs;
    var restored = 0;
    for (final p in pending) {
      try {
        final candidates = <String>[];
        if (p.transactionId == null &&
            DateTime.now().difference(p.startedAt) > const Duration(days: 1)) {
          // Niat beli tanpa transaksi yang sudah lama: anggap batal.
          await _removePending(p);
          continue;
        }
        if (p.transactionId != null) {
          candidates.add(p.transactionId!);
        } else {
          // App tertutup sebelum transaksi tercatat: cari pembelian produk
          // yang sama sejak niat beli dibuat.
          storeTxs ??=
              (await Purchases.getCustomerInfo()).nonSubscriptionTransactions;
          final since = p.startedAt.subtract(const Duration(minutes: 5));
          for (final tx in storeTxs) {
            final at = DateTime.tryParse(tx.purchaseDate);
            if (tx.productIdentifier == p.productId &&
                (at == null || at.isAfter(since))) {
              candidates.add(tx.transactionIdentifier);
            }
          }
        }
        for (final txId in candidates) {
          final (ok, fresh) = await _postClaim(p.outletId, p.productId, txId);
          if (ok) {
            if (fresh) restored++;
            await _removePending(p);
            break;
          }
        }
      } catch (e) {
        debugPrint('⛔ retry claim ${p.productId}: $e');
      }
    }
    if (restored > 0) await loadStatus(outletId: _watchedOutletId);
    return restored;
  }

  /// Pulihkan manual: klaim semua pembelian store akun ini yang belum
  /// tercatat ke [outletId]. Pembelian yang sedang menunggu klaim untuk
  /// outlet lain di perangkat ini dilewati agar tidak salah outlet.
  Future<int> restoreUnclaimed(String outletId) async {
    if (!await _ensureRevenueCat()) return 0;
    var restored = await retryPendingClaims();
    final reserved = (await _readPending())
        .where((p) => p.outletId != outletId && p.transactionId != null)
        .map((p) => p.transactionId)
        .toSet();
    final known = {
      ..._plans.expand((p) => p.products).map((p) => p.productId),
      ..._wallet.packages.map((p) => p.iosProductId),
    };
    final info = await Purchases.getCustomerInfo();
    for (final tx in info.nonSubscriptionTransactions) {
      if (!known.contains(tx.productIdentifier) ||
          reserved.contains(tx.transactionIdentifier)) {
        continue;
      }
      try {
        final (_, fresh) = await _postClaim(
          outletId,
          tx.productIdentifier,
          tx.transactionIdentifier,
        );
        if (fresh) restored++;
      } catch (e) {
        debugPrint('⛔ restore ${tx.transactionIdentifier}: $e');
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
    _minDurationMonths = 0;
    _storeProducts = {};
    _orders = [];
    _wallet = const WalletSummary();
    _walletLoaded = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Saldo owner: top up sekali, dipakai aktivasi di semua outlet milik owner.
  // Top up: Duitku / transfer (Android) atau App Store consumable (iOS).
  // ---------------------------------------------------------------------

  WalletSummary _wallet = const WalletSummary();
  bool _walletLoaded = false;
  Map<String, StoreProduct> _topupStoreProducts = {};

  WalletSummary get wallet => _wallet;
  int get walletBalance => _wallet.balance;

  /// Saldo bisa dipakai bila server mengirim dompet (owner / pegawai berizin).
  bool get walletAvailable => _walletLoaded;

  /// Top up iOS lewat App Store (consumable); Android lewat Duitku/transfer.
  bool get topupViaStore => storeAvailable;
  bool get topupAvailable => topupViaStore || directAvailable;

  StoreProduct? topupStoreProduct(TopupPackage p) =>
      _topupStoreProducts[p.iosProductId];

  bool isTopupProduct(String productId) =>
      _wallet.packages.any((p) => p.iosProductId == productId) ||
      productId.contains('.topup_');

  Future<void> loadWallet(String outletId) async {
    try {
      final res = await ApiClient.get(
        '/subscriptions/wallet?outlet_id=$outletId',
        token: AuthStorage.token,
      );
      final data = jsonDecode(res.body);
      if (res.statusCode != 200 || data['status'] != true) {
        // Hanya sembunyikan saldo bila memang tidak berhak; gangguan sesaat
        // (jaringan, token belum siap, server restart) tidak menghapus kartu.
        if (res.statusCode == 403) {
          _walletLoaded = false;
          notifyListeners();
        }
        return;
      }
      final payload = Map<String, dynamic>.from(data['data'] ?? {});
      _wallet = WalletSummary.fromJson(
        Map<String, dynamic>.from(payload['wallet'] ?? {}),
      );
      if (payload['payment_options'] is Map) {
        _paymentOptions = PaymentOptions.fromJson(
          Map<String, dynamic>.from(payload['payment_options']),
        );
      }
      _walletLoaded = true;
      await _loadTopupStoreProducts();
      notifyListeners();
    } catch (e) {
      debugPrint('⛔ wallet: $e');
    }
  }

  Future<void> _loadTopupStoreProducts() async {
    if (!await _ensureRevenueCat()) return;
    final ids = _wallet.packages
        .map((p) => p.iosProductId)
        .where((id) => id.isNotEmpty)
        .toList();
    if (ids.isEmpty) return;
    try {
      final products = await Purchases.getProducts(
        ids,
        productCategory: ProductCategory.nonSubscription,
      );
      _topupStoreProducts = {for (final p in products) p.identifier: p};
    } catch (e) {
      debugPrint('⛔ RevenueCat topup products: $e');
    }
  }

  /// Beli membership [productId] untuk [outletId] memakai saldo owner.
  Future<(bool, String)> payWithWallet({
    required String outletId,
    required String productId,
    String kind = 'MEMBERSHIP',
  }) async {
    _isPurchasing = true;
    notifyListeners();
    try {
      final res = await ApiClient.post(
        '/subscriptions/wallet/pay',
        token: AuthStorage.token,
        body: {'outlet_id': outletId, 'product_id': productId, 'kind': kind},
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['status'] == true) {
        final payload = Map<String, dynamic>.from(data['data'] ?? {});
        final result = Map<String, dynamic>.from(payload['result'] ?? {});
        if (result['access'] is Map) {
          _access = OutletAccess.fromJson(
            Map<String, dynamic>.from(result['access']),
          );
        }
        await Future.wait([_loadHistory(outletId), loadWallet(outletId)]);
        return (true, 'Membership aktif, saldo terpotong');
      }
      return (
        false,
        data['message']?.toString() ?? 'Gagal membayar dengan saldo',
      );
    } catch (e) {
      return (false, 'Gagal membayar dengan saldo: $e');
    } finally {
      _isPurchasing = false;
      notifyListeners();
    }
  }

  /// iOS: beli paket top up lewat App Store lalu catat ke saldo.
  Future<(PurchaseOutcome, String)> buyTopupFromStore({
    required String outletId,
    required TopupPackage package,
  }) async {
    final product = _topupStoreProducts[package.iosProductId];
    if (product == null) {
      return (
        PurchaseOutcome.failed,
        'Paket top up belum tersedia di App Store',
      );
    }
    _isPurchasing = true;
    notifyListeners();
    _PendingClaim? intent;
    try {
      if (!await _ensureRevenueCat()) {
        return (PurchaseOutcome.failed, 'Pembayaran store belum dikonfigurasi');
      }
      intent = _PendingClaim(
        outletId: outletId,
        productId: package.iosProductId,
        startedAt: DateTime.now(),
      );
      await _savePending(intent);
      final result = await Purchases.purchase(
        PurchaseParams.storeProduct(product),
      );
      final txId = result.storeTransaction.transactionIdentifier;
      await _savePending(intent.withTx(txId));
      final (ok, _) = await _postClaim(outletId, package.iosProductId, txId);
      if (ok) {
        await _removePending(intent);
        await loadWallet(outletId);
        return (PurchaseOutcome.success, 'Saldo bertambah');
      }
      return (
        PurchaseOutcome.failed,
        'Pembayaran tersimpan, saldo akan ditambahkan otomatis saat halaman dibuka lagi.',
      );
    } on PlatformException catch (e) {
      if (intent != null) await _removePending(intent);
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        return (PurchaseOutcome.cancelled, 'Top up dibatalkan');
      }
      return (PurchaseOutcome.failed, e.message ?? 'Top up gagal');
    } catch (e) {
      return (PurchaseOutcome.failed, 'Top up gagal: $e');
    } finally {
      _isPurchasing = false;
      notifyListeners();
    }
  }
}

/// Pembelian store yang belum berhasil diklaim, disimpan di perangkat.
class _PendingClaim {
  final String outletId;
  final String productId;
  final String? transactionId;
  final DateTime startedAt;

  const _PendingClaim({
    required this.outletId,
    required this.productId,
    required this.startedAt,
    this.transactionId,
  });

  String get key => '$outletId|$productId|${startedAt.millisecondsSinceEpoch}';

  _PendingClaim withTx(String txId) => _PendingClaim(
    outletId: outletId,
    productId: productId,
    startedAt: startedAt,
    transactionId: txId,
  );

  Map<String, dynamic> toJson() => {
    'outlet_id': outletId,
    'product_id': productId,
    'transaction_id': transactionId,
    'started_at': startedAt.toIso8601String(),
  };

  factory _PendingClaim.fromJson(Map<String, dynamic> json) => _PendingClaim(
    outletId: json['outlet_id']?.toString() ?? '',
    productId: json['product_id']?.toString() ?? '',
    transactionId: json['transaction_id']?.toString(),
    startedAt:
        DateTime.tryParse(json['started_at']?.toString() ?? '') ??
        DateTime.now(),
  );
}
