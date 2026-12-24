import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../core/utils/money.dart';

import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/utils/unit_label.dart';
import 'package:piposmart_pro/data/models/antar_jemput_model.dart';
import 'package:piposmart_pro/data/models/metode_pembayaran_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';

import '../core/constants/api_endpoints.dart';
import '../core/utils/api_client.dart';
import '../core/utils/upload_image_helper.dart';
import '../data/models/customer_model.dart';
import '../data/models/diskon_model.dart';
import '../data/models/parfum_model.dart';
import '../data/models/transaction_model.dart';

part 'transaction_api_part.dart';

// ── Rounding mode enum ──
enum RoundingMode { none, ceil, floor, round }

class OptionalItem {
  final String id;
  final String name;
  int qty;
  String keterangan;

  OptionalItem({
    required this.id,
    required this.name,
    this.qty = 1,
    this.keterangan = '',
  });

  Map<String, dynamic> toPayload() => {
    'item_id': id,
    'qty': qty,
    'keterangan': keterangan,
  };
}

class TransactionProvider extends ChangeNotifier {
  static const double maxServiceQty = 999999.9999;
  static const int serviceQtyDecimalDigits = 4;
  static const double roundingUnit = 500.0;

  static String formatServiceQty(double qty) {
    if (qty % 1 == 0) return qty.toInt().toString();
    return qty
        .toStringAsFixed(serviceQtyDecimalDigits)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  static bool isWholeNumberUnit(String unit) {
    final normalized = unit.trim().toLowerCase();
    return normalized == 'pcs' ||
        normalized == 'pcs.' ||
        normalized == 'piece' ||
        normalized == 'item';
  }

  // Label satuan untuk ditampilkan ke user. Delegasi ke util murni
  // (lib/core/utils/unit_label.dart) yang jadi satu-satunya sumber kebenaran.
  static String displayUnit(String unit) => displayUnitLabel(unit);

  final _storage = const FlutterSecureStorage();

  Customer? _selectedCustomer;
  List<CartItem> _cartItems = [];
  Parfum? _selectedParfum;
  String? _selectedParfumId;
  String? _selectedRakId;
  String? _selectedRakNama;
  Diskon? _selectedDiskon;
  PaymentMethod? _selectedPaymentMethod;
  // Metode untuk sisa tagihan setelah deposit dipakai sebagian.
  PaymentMethod? _selectedSisaPaymentMethod;
  double _sisaAmount = 0.0;
  double _cashReceivedSisa = 0.0;
  String _notes = '';

  final Map<String, List<OptionalItem>> _optionalItemsByService = {};

  bool _isLoading = false;
  String? _errorMessage;
  TransactionModel? _currentDetail;
  List<TransactionModel> _allTransactions = [];
  String _selectedStatusFilter = 'Semua';
  Map<String, dynamic>? _pendingOrder;
  List<Diskon> _availableDiscounts = [];
  double _cashReceived = 0.0;
  double _dpAmount = 0.0;
  bool _isPaid = false;
  bool _payWithDP = false;
  Map<String, dynamic>? _notaConfig;
  Map<String, dynamic>? _lastTransactionSnapshot;
  List<Map<String, dynamic>> _masterItems = [];
  JemputAntarData _jemputAntar = const JemputAntarData();
  bool _isOrderActive = false;

  // ── Rounding ──
  RoundingMode _roundingMode = RoundingMode.none;
  RoundingMode get roundingMode => _roundingMode;

  void setRoundingMode(RoundingMode mode) {
    final previousTotalToPay = totalToPay;
    _roundingMode = mode;
    final nextTotalToPay = totalToPay;

    if (_isCashPayment &&
        (_cashReceived <= 0 ||
            _cashReceived < nextTotalToPay ||
            (_cashReceived - previousTotalToPay).abs() < 0.01)) {
      _cashReceived = nextTotalToPay;
    }
    notifyListeners();
  }

  double _round(double value) {
    const unit = roundingUnit;
    switch (_roundingMode) {
      case RoundingMode.none:
        return value;
      case RoundingMode.ceil:
        return (value / unit).ceil() * unit;
      case RoundingMode.floor:
        return (value / unit).floor() * unit;
      case RoundingMode.round:
        return (value / unit).round() * unit;
    }
  }

  bool get isOrderActive => _isOrderActive;

  bool _isEditLunas = false;

  /// True saat mengedit pesanan yang sudah lunas: hanya parfum, jumlah item,
  /// dan catatan yang boleh diubah.
  bool get isEditLunas => _isEditLunas;

  void setEditLunas(bool value) {
    _isEditLunas = value;
    notifyListeners();
  }

  void startNewOrder() {
    _isOrderActive = true;
    _isEditLunas = false;
    clearCart();
  }

  void endOrder() {
    _isOrderActive = false;
    _isEditLunas = false;
    _pendingFotoSebelum = null;
  }

  // Foto sebelum dicuci yang dipilih saat buat pesanan. Diunggah setelah
  // transaksi berhasil dibuat (butuh ID transaksi).
  File? _pendingFotoSebelum;
  File? get pendingFotoSebelum => _pendingFotoSebelum;

  void setPendingFotoSebelum(File? file) {
    _pendingFotoSebelum = file;
    notifyListeners();
  }

  Customer? get selectedCustomer => _selectedCustomer;
  List<CartItem> get cartItems => _cartItems;
  Parfum? get selectedParfum => _selectedParfum;
  String? get selectedParfumId => _selectedParfumId;
  String? get selectedRakId => _selectedRakId;
  String? get selectedRakNama => _selectedRakNama;

  void setRakId(String? id, {String? nama}) {
    _selectedRakId = id;
    _selectedRakNama = id == null ? null : nama;
    notifyListeners();
  }

  Diskon? get selectedDiskon => _selectedDiskon;
  PaymentMethod? get selectedPaymentMethod => _selectedPaymentMethod;
  PaymentMethod? get selectedSisaPaymentMethod => _selectedSisaPaymentMethod;
  double get sisaAmount => _sisaAmount;
  double get cashReceivedSisa => _cashReceivedSisa;
  double get sisaChange => max(0.0, _cashReceivedSisa - _sisaAmount);
  String get notes => _notes;

  List<OptionalItem> get optionalItems =>
      _optionalItemsByService.values.expand((list) => list).toList();

  Map<String, List<OptionalItem>> get optionalItemsByService =>
      Map.unmodifiable(_optionalItemsByService);

  List<OptionalItem> get globalOptionalItems =>
      _optionalItemsByService['__global__'] ?? [];

  String? _optionalServiceName(String key) {
    if (key == '__global__' || key == '__edit__') return null;
    final value = key.trim();
    return value.isEmpty ? null : value;
  }

  List<Map<String, dynamic>> get optionalItemsPayload {
    return _optionalItemsByService.entries.expand((entry) {
      final serviceName = _optionalServiceName(entry.key);
      return entry.value.map((item) {
        final payload = item.toPayload();
        payload['name'] = item.name;
        if (serviceName != null) payload['service_name'] = serviceName;
        return payload;
      });
    }).toList();
  }

  Map<String, List<Map<String, dynamic>>> get optionalItemsByServicePayload {
    return _optionalItemsByService.map((key, value) {
      return MapEntry(
        key,
        value.map((item) {
          final payload = item.toPayload();
          payload['name'] = item.name;
          return payload;
        }).toList(),
      );
    });
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  TransactionModel? get currentDetail => _currentDetail;
  List<TransactionModel> get allTransactions => _allTransactions;
  String get selectedStatusFilter => _selectedStatusFilter;
  Map<String, dynamic>? get pendingOrder => _pendingOrder;
  List<Diskon> get availableDiscounts => _availableDiscounts;
  double get dpAmount => _dpAmount;
  double get cashReceived => _cashReceived;
  bool get isPaidStatus => _isPaid;
  bool get isPaid => _currentDetail?.paymentStatus == 'Lunas';
  bool get payWithDP => _payWithDP;
  Map<String, dynamic>? get notaConfig => _notaConfig;
  Map<String, dynamic>? get lastTransactionSnapshot => _lastTransactionSnapshot;
  List<Map<String, dynamic>> get masterItems => _masterItems;
  JemputAntarData get jemputAntar => _jemputAntar;

  bool get isLunasMode => _pendingOrder?['is_from_detail'] == true;
  double get sisaBayarFromDetail =>
      (_pendingOrder?['sisa_bayar'] as num?)?.toDouble() ?? 0.0;
  double get grandTotalFromDetail =>
      (_pendingOrder?['grand_total'] as num?)?.toDouble() ?? 0.0;
  double get jemputBiayaDisplay => _jemputAntar.jemputBiaya;
  double get antarBiayaDisplay => _jemputAntar.antarBiaya;

  double get dpAmountFromDetail =>
      (_pendingOrder?['dp_amount'] as num?)?.toDouble() ?? 0.0;
  double get subtotalFromDetail =>
      (_pendingOrder?['total_kotor'] as num?)?.toDouble() ??
      grandTotalFromDetail;
  double get discountAmountFromDetail =>
      (_pendingOrder?['potongan_diskon'] as num?)?.toDouble() ?? 0.0;
  String? get transactionIdFromDetail =>
      _pendingOrder?['transaction_id']?.toString();
  List<Map<String, dynamic>> get paymentHistoryFromDetail =>
      (_pendingOrder?['payment_history_full'] as List?)
          ?.map((e) => e as Map<String, dynamic>)
          .toList() ??
      [];

  // ==========================================
  // LOGIKA KALKULASI
  // ==========================================

  bool get canRoundInPelunasan {
    if (!isLunasMode) return false;
    return (sisaBayarFromDetail % roundingUnit) != 0;
  }

  double get itemsSubtotal {
    if (isLunasMode) {
      final jemputBiaya =
          (_pendingOrder?['jemput_biaya'] as num?)?.toDouble() ?? 0.0;
      final antarBiaya =
          (_pendingOrder?['antar_biaya'] as num?)?.toDouble() ?? 0.0;
      return max(0.0, subtotalFromDetail - jemputBiaya - antarBiaya);
    }
    return normalizeMoney(
      _cartItems.fold(0.0, (sum, item) => sum + item.subtotal),
    );
  }

  double get subtotalRaw {
    if (isLunasMode) return subtotalFromDetail;
    return normalizeMoney(itemsSubtotal + _jemputAntar.totalBiaya);
  }

  double get discountAmount {
    if (isLunasMode) return discountAmountFromDetail;
    if (_selectedDiskon == null) return 0.0;
    final tipe = _selectedDiskon!.tipe.toLowerCase();
    if (tipe == 'persen' || tipe == 'percentage') {
      return normalizeMoney(subtotalRaw * _selectedDiskon!.nilai / 100);
    }
    return _selectedDiskon!.nilai;
  }

  double get totalBeforeRounding {
    if (isLunasMode) {
      // Gunakan _jemputAntar (yang sudah di-prefill atau diubah kasir)
      // bukan lagi dari pendingOrder statis
      final jemputBiayaBaru = _jemputAntar.jemputBiaya;
      final antarBiayaBaru = _jemputAntar.antarBiaya;
      final jemputBiayaLama =
          (_pendingOrder?['jemput_biaya'] as num?)?.toDouble() ?? 0.0;
      final antarBiayaLama =
          (_pendingOrder?['antar_biaya'] as num?)?.toDouble() ?? 0.0;

      // Selisih biaya jemput/antar jika kasir mengubah
      final selisihJemput = jemputBiayaBaru - jemputBiayaLama;
      final selisihAntar = antarBiayaBaru - antarBiayaLama;

      return normalizeMoney(sisaBayarFromDetail + selisihJemput + selisihAntar);
    }
    return normalizeMoney(max(0.0, subtotalRaw - discountAmount));
  }

  double get grandTotal {
    if (isLunasMode) {
      return _round(totalBeforeRounding);
    }
    return _round(totalBeforeRounding);
  }

  double get roundingAmount => grandTotal - totalBeforeRounding;

  double get totalToPay {
    if (isLunasMode) {
      return grandTotal;
    }

    if (!_isPaid && _payWithDP && _dpAmount > 0) {
      return _dpAmount;
    }
    return grandTotal;
  }

  double get sisaBayarEstimasi => max(0.0, grandTotal - _dpAmount);

  double get subtotal => itemsSubtotal;
  double get changeAmount => max(0.0, _cashReceived - totalToPay);
  double get discount => discountAmount;

  bool get canShowPaymentMethod => isLunasMode || _isPaid || (_payWithDP);
  bool get _isCashPayment =>
      _selectedPaymentMethod?.category.toLowerCase() == 'cash';

  List<TransactionModel> get filteredTransactions {
    if (_selectedStatusFilter == 'Semua') return _allTransactions;
    return _allTransactions
        .where((t) => t.orderStatus == _selectedStatusFilter)
        .toList();
  }

  DateTime get estimateCompletion {
    if (_cartItems.isEmpty) return DateTime.now();
    final maxHours = _cartItems.fold<int>(0, (max, item) {
      final hours = item.durationUnit == 'Hari'
          ? item.duration * 24
          : item.duration;
      return hours > max ? hours : max;
    });
    return DateTime.now().add(Duration(hours: maxHours));
  }

  String get customerId => _selectedCustomer?.id ?? '000';
  String get customerName => _selectedCustomer?.name ?? '-';
  DateTime? get estimatedDate => _cartItems.isEmpty ? null : estimateCompletion;

  String get paymentStatusText {
    if (_isPaid) return 'Lunas';
    if (_dpAmount > 0) return 'Belum Lunas | Bayar DP';
    return 'Belum Lunas';
  }

  List<CartItem> get displayCartItems {
    if (isLunasMode) {
      final items = _pendingOrder?['cart_items'];
      if (items is List<CartItem>) return items;
    }
    return _cartItems;
  }

  bool _isSuccess(Map<String, dynamic> data) =>
      data['success'] == true || data['status'] == true;

  String getOrderDetailString() {
    if (_cartItems.isEmpty) return '-';
    return _cartItems
        .map((item) {
          final qty = item.qty % 1 == 0
              ? item.qty.toInt().toString()
              : formatServiceQty(item.qty);
          final price = CurrencyFormatter.formatToRupiah(item.price);
          return '$qty ${displayUnitLabel(item.unit)} x $price | ${item.serviceName} (${item.duration} ${item.durationUnit})';
        })
        .join('\n');
  }

  /// Nama singkat metode untuk nota: nama bank, nama e-wallet, CASH, atau nama metode.
  String getPaymentMethodNama() {
    final m = _selectedPaymentMethod;
    if (m == null) return '';
    final category = m.category.toLowerCase();
    if (category == 'deposit') {
      return m.id.trim().toUpperCase() == 'DEPOSIT_KG'
          ? 'Deposit Kg'
          : 'Deposit Rupiah';
    }
    if (category == 'transfer' && (m.bankName ?? '').trim().isNotEmpty) {
      return m.bankName!.trim();
    }
    if (category == 'e-wallet' && (m.ewalletProvider ?? '').trim().isNotEmpty) {
      return m.ewalletProvider!.trim();
    }
    if (category == 'cash') return 'CASH';
    return m.name;
  }

  String getPaymentDisplayText() {
    if (_selectedPaymentMethod == null) return 'Pilih Metode Pembayaran';
    final method = _selectedPaymentMethod!;
    final category = method.category.toLowerCase();
    if (category == 'transfer' && method.bankName != null) {
      return '${method.bankName} - Transfer';
    }
    if (category == 'e-wallet' && method.ewalletProvider != null) {
      return '${method.ewalletProvider} - E-Wallet';
    }
    if (category == 'cash') return 'Tunai / Cash';
    return method.name;
  }

  String getPaymentDetailText() {
    if (_selectedPaymentMethod == null) return '';
    final method = _selectedPaymentMethod!;
    final category = method.category.toLowerCase();
    if (category == 'transfer') {
      if (method.accountNumber != null && method.accountHolder != null) {
        return '${method.accountNumber} a/n ${method.accountHolder}';
      }
      return method.accountNumber ?? '';
    }
    if (category == 'e-wallet' && method.phoneNumber != null) {
      return method.phoneNumber!;
    }
    return '';
  }

  void setCustomer(Customer customer) {
    _selectedCustomer = customer;
    notifyListeners();
  }

  void selectParfum(Parfum? parfum) {
    _selectedParfum = parfum;
    notifyListeners();
  }

  void setSelectedParfum(String? value) {
    _selectedParfumId = value;
    notifyListeners();
  }

  void syncSelectedParfumFromList(List<Parfum> parfums) {
    final currentId = _selectedParfumId?.trim();
    final currentName = _selectedParfum?.nama.trim().toLowerCase();

    if ((currentId == null || currentId.isEmpty) &&
        (currentName == null || currentName.isEmpty)) {
      return;
    }

    final matched = parfums.cast<Parfum?>().firstWhere((parfum) {
      if (parfum == null) return false;
      final idMatches =
          currentId != null && currentId.isNotEmpty && parfum.id == currentId;
      final nameMatches =
          currentName != null &&
          currentName.isNotEmpty &&
          parfum.nama.trim().toLowerCase() == currentName;
      return idMatches || nameMatches;
    }, orElse: () => null);

    if (matched == null) return;
    if (_selectedParfumId == matched.id && _selectedParfum?.id == matched.id) {
      return;
    }

    _selectedParfum = matched;
    _selectedParfumId = matched.id;
    notifyListeners();
  }

  void selectDiskon(Diskon? diskon) {
    _selectedDiskon = diskon;
    notifyListeners();
  }

  void setNotes(String val) {
    _notes = val;
    notifyListeners();
  }

  void setStatusFilter(String status) {
    _selectedStatusFilter = status;
    notifyListeners();
  }

  void setPaymentMethod(PaymentMethod method) {
    _selectedPaymentMethod = method;
    if (method.category.toLowerCase() != 'deposit') {
      _selectedSisaPaymentMethod = null;
      _sisaAmount = 0.0;
      _cashReceivedSisa = 0.0;
    }
    if (method.category.toLowerCase() != 'cash') _cashReceived = 0.0;
    notifyListeners();
  }

  void setSisaPaymentMethod(PaymentMethod method, {double amount = 0.0}) {
    _selectedSisaPaymentMethod = method;
    _sisaAmount = amount;
    _cashReceivedSisa = 0.0;
    notifyListeners();
  }

  void setCashReceivedSisa(double amount) {
    _cashReceivedSisa = amount;
    notifyListeners();
  }

  void clearPaymentMethod() {
    _selectedPaymentMethod = null;
    _selectedSisaPaymentMethod = null;
    _sisaAmount = 0.0;
    _cashReceivedSisa = 0.0;
    notifyListeners();
  }

  void setCashReceived(double amount) {
    _cashReceived = amount;
    notifyListeners();
  }

  void setDpAmount(double amount) {
    _dpAmount = amount;
    notifyListeners();
  }

  void setPayWithDP(bool value) {
    _payWithDP = value;
    _dpAmount = value ? _dpAmount : 0.0;
    _selectedPaymentMethod = null;
    _selectedSisaPaymentMethod = null;
    _sisaAmount = 0.0;
    _cashReceivedSisa = 0.0;
    notifyListeners();
  }

  void resetPaymentDraft({bool clearDiscount = true}) {
    _pendingOrder = null;
    _selectedPaymentMethod = null;
    _selectedSisaPaymentMethod = null;
    _sisaAmount = 0.0;
    _cashReceivedSisa = 0.0;
    _cashReceived = 0.0;
    _dpAmount = 0.0;
    _isPaid = false;
    _payWithDP = false;
    _roundingMode = RoundingMode.none;
    if (clearDiscount) _selectedDiskon = null;
    notifyListeners();
  }

  void setJemputAntar(JemputAntarData data) {
    _jemputAntar = data;
    notifyListeners();
  }

  void prefillJemputAntarFromPendingOrder() {
    if (!isLunasMode) return;

    final jemputAlamat = _pendingOrder?['jemput_alamat']?.toString() ?? '';
    final antarAlamat = _pendingOrder?['antar_alamat']?.toString() ?? '';
    final jemputBiaya =
        (_pendingOrder?['jemput_biaya'] as num?)?.toDouble() ?? 0.0;
    final antarBiaya =
        (_pendingOrder?['antar_biaya'] as num?)?.toDouble() ?? 0.0;

    _jemputAntar = JemputAntarData(
      jemputEnabled: jemputBiaya > 0 || jemputAlamat.isNotEmpty,
      jemputAlamat: jemputAlamat,
      jemputBiaya: jemputBiaya,
      antarEnabled: antarBiaya > 0 || antarAlamat.isNotEmpty,
      antarAlamat: antarAlamat,
      antarBiaya: antarBiaya,
    );
    notifyListeners();
  }

  Map<String, dynamic> get _jemputAntarPayload => {
    'jemput_alamat': _jemputAntar.jemputEnabled
        ? _jemputAntar.jemputAlamat.trim()
        : '',
    'jemput_biaya': _jemputAntar.jemputEnabled ? _jemputAntar.jemputBiaya : 0,
    'antar_alamat': _jemputAntar.antarEnabled
        ? _jemputAntar.antarAlamat.trim()
        : '',
    'antar_biaya': _jemputAntar.antarEnabled ? _jemputAntar.antarBiaya : 0,
  };

  String addServiceToCart({
    required String categoryName,
    required String serviceName,
    required double price,
    required double qty,
    required int duration,
    required String durationUnit,
    required String unit,
    required String iconPath,
    double? minimalOrder,
    String? productId,
    bool mergeDuplicate = true,
  }) {
    if (isWholeNumberUnit(unit) && qty % 1 != 0) {
      throw ArgumentError('Satuan $unit hanya menerima bilangan bulat');
    }
    final maxQty = isWholeNumberUnit(unit)
        ? maxServiceQty.floorToDouble()
        : maxServiceQty;
    if (qty > maxQty) {
      throw ArgumentError(
        'Maksimal jumlah layanan adalah ${formatServiceQty(maxQty)} $unit',
      );
    }
    if (minimalOrder != null && qty < minimalOrder) {
      throw ArgumentError(
        'Minimal order untuk $serviceName adalah ${minimalOrder.toStringAsFixed(minimalOrder % 1 == 0 ? 0 : 1)} $unit',
      );
    }

    final readyAt = _calculateReadyTime(duration, durationUnit);
    final groupKey = _resolveServiceGroupKey(
      serviceName,
      productId: productId,
      mergeDuplicate: mergeDuplicate,
    );
    final index = mergeDuplicate
        ? _cartItems.indexWhere(
            (item) =>
                item.categoryName == categoryName &&
                item.serviceName == serviceName &&
                item.productId == productId,
          )
        : -1;
    if (mergeDuplicate && index != -1) {
      _cartItems[index].qty += qty;
    } else {
      _cartItems.add(
        CartItem(
          categoryName: categoryName,
          serviceName: serviceName,
          price: price,
          qty: qty,
          duration: duration,
          durationUnit: durationUnit,
          unit: unit,
          iconPath: iconPath,
          readyAt: readyAt,
          productId: productId,
          groupKey: groupKey,
        ),
      );
    }
    notifyListeners();
    return groupKey;
  }

  String _resolveServiceGroupKey(
    String serviceName, {
    String? productId,
    required bool mergeDuplicate,
  }) {
    if (mergeDuplicate) return serviceName;

    final existingKeys = _cartItems
        .where(
          (item) =>
              item.serviceName == serviceName &&
              (productId == null || item.productId == productId),
        )
        .map((item) => item.groupKey ?? item.serviceName)
        .toSet();

    var index = 1;
    while (true) {
      final candidate = index == 1 ? serviceName : '$serviceName $index';
      if (!existingKeys.contains(candidate)) return candidate;
      index++;
    }
  }

  void removeCartItem(int index) {
    final removedService = _cartItems[index].serviceName;
    _cartItems.removeAt(index);
    if (_cartItems.isEmpty) {
      _optionalItemsByService.clear();
    } else {
      _optionalItemsByService.remove(removedService);
    }
    notifyListeners();
  }

  void updateCartItemQuantity(int index, double qty) {
    if (index < 0 || index >= _cartItems.length) return;

    final item = _cartItems[index];
    if (isWholeNumberUnit(item.unit) && qty % 1 != 0) {
      throw ArgumentError('Satuan ${item.unit} hanya menerima bilangan bulat');
    }

    final maxQty = isWholeNumberUnit(item.unit)
        ? maxServiceQty.floorToDouble()
        : maxServiceQty;
    if (qty > maxQty) {
      throw ArgumentError(
        'Maksimal jumlah layanan adalah ${formatServiceQty(maxQty)} ${displayUnitLabel(item.unit)}',
      );
    }

    if (qty <= 0) {
      removeCartItem(index);
      return;
    }

    _cartItems[index].qty = qty;
    notifyListeners();
  }

  void clearCart() {
    // Pesanan pelunasan lama (is_from_detail) tidak boleh terbawa ke pesanan
    // baru: potongan dan total lama akan ikut terhitung.
    _pendingOrder = null;
    _selectedCustomer = null;
    _cartItems = [];
    _selectedParfum = null;
    _selectedParfumId = null;
    _selectedRakId = null;
    _selectedRakNama = null;
    _roundingMode = RoundingMode.none;
    _selectedDiskon = null;
    _selectedPaymentMethod = null;
    _selectedSisaPaymentMethod = null;
    _sisaAmount = 0.0;
    _cashReceivedSisa = 0.0;
    _notes = '';
    _optionalItemsByService.clear();
    _cashReceived = 0.0;
    _dpAmount = 0.0;
    _isPaid = false;
    _payWithDP = false;
    _notaConfig = null;
    _jemputAntar = const JemputAntarData();
    _errorMessage = null;
    notifyListeners();
  }

  void clearAfterSuccess() {
    clearCart();
    _pendingOrder = null;
    notifyListeners();
  }

  void loadCartFromEdit(TransactionModel trx) {
    _cartItems = trx.items
        .map(
          (item) => CartItem(
            categoryName: item.categoryName,
            serviceName: item.serviceName,
            price: item.price,
            qty: item.qty,
            duration: item.duration,
            durationUnit: item.durationUnit,
            unit: item.unit,
            iconPath: item.iconPath,
            productId: item.productId,
            groupKey: item.groupKey,
            readyAt: _calculateReadyTime(item.duration, item.durationUnit),
          ),
        )
        .toList();

    _optionalItemsByService.clear();
    for (final item in trx.optionalItems) {
      final serviceName = item['service_name']?.toString().trim();
      final key = serviceName != null && serviceName.isNotEmpty
          ? serviceName
          : '__edit__';
      _optionalItemsByService[key] ??= [];
      _optionalItemsByService[key]!.add(
        OptionalItem(
          id: item['item_id']?.toString() ?? '',
          name: item['name']?.toString() ?? '',
          qty: (item['qty'] as num?)?.toInt() ?? 1,
          keterangan: item['keterangan']?.toString() ?? '',
        ),
      );
    }

    _selectedParfumId = trx.parfum?.id;
    _selectedRakId = trx.rakId;

    _jemputAntar = JemputAntarData(
      jemputEnabled: trx.jemputAlamat?.isNotEmpty ?? false,
      jemputAlamat: trx.jemputAlamat ?? '',
      jemputBiaya: trx.jemputBiaya,
      antarEnabled: trx.antarAlamat?.isNotEmpty ?? false,
      antarAlamat: trx.antarAlamat ?? '',
      antarBiaya: trx.antarBiaya,
    );

    notifyListeners();
  }

  /// "Ulangi order terakhir": ambil detail transaksi lama lalu salin item-nya ke
  /// order baru. `_currentDetail` sengaja dipulihkan agar order ini tetap
  /// dianggap order BARU (bukan mode edit transaksi lama).
  Future<bool> repeatLastOrder(String transactionId) async {
    if (transactionId.trim().isEmpty) return false;
    final preserved = _currentDetail;
    await fetchTransactionById(transactionId, silent: true);
    final fetched = _currentDetail;
    _currentDetail = preserved;
    if (fetched == null) return false;
    loadCartFromEdit(fetched);
    return true;
  }

  void addOptionalItem(String id, String nama, {int qty = 1}) {
    _optionalItemsByService['__global__'] ??= [];
    final exists = _optionalItemsByService['__global__']!.any(
      (e) => e.id == id,
    );
    if (!exists) {
      _optionalItemsByService['__global__']!.add(
        OptionalItem(id: id, name: nama, qty: qty),
      );
      notifyListeners();
    }
  }

  List<OptionalItem> getOptionalItemsForService(String serviceName) {
    return _optionalItemsByService[serviceName] ?? [];
  }

  void clearOptionalItemsForService(String serviceName) {
    _optionalItemsByService.remove(serviceName);
    notifyListeners();
  }

  void clearGlobalOptionalItems() {
    _optionalItemsByService.remove('__global__');
    notifyListeners();
  }

  /// Mengganti pilihan item global tanpa mereset jumlah/keterangan item yang
  /// sebelumnya sudah dipilih. Item yang baru dipilih mulai dari jumlah 1.
  void replaceGlobalOptionalItemSelection(
    List<Map<String, dynamic>> selectedItems,
  ) {
    final existingById = {
      for (final item in globalOptionalItems) item.id: item,
    };
    setOptionalItemsForService(
      '__global__',
      selectedItems.map((item) {
        final id = item['id']?.toString() ?? '';
        final existing = existingById[id];
        return {
          'id': id,
          'name': item['name']?.toString() ?? existing?.name ?? '',
          'qty': existing?.qty ?? 1,
          'keterangan': existing?.keterangan ?? '',
        };
      }).toList(),
    );
  }

  void setOptionalItemsForService(
    String serviceName,
    List<Map<String, dynamic>> items,
  ) {
    if (items.isEmpty) {
      _optionalItemsByService.remove(serviceName);
    } else {
      _optionalItemsByService[serviceName] = items
          .map(
            (item) => OptionalItem(
              id: item['id']?.toString() ?? item['item_id']?.toString() ?? '',
              name: item['name']?.toString() ?? '',
              qty: (item['qty'] as num?)?.toInt() ?? 1,
              keterangan: item['keterangan']?.toString() ?? '',
            ),
          )
          .where((item) => item.id.isNotEmpty)
          .toList();
    }
    notifyListeners();
  }

  void addOptionalItemForService(
    String serviceName,
    String id,
    String nama, {
    int qty = 1,
  }) {
    _optionalItemsByService[serviceName] ??= [];
    final exists = _optionalItemsByService[serviceName]!.any((e) => e.id == id);
    if (!exists) {
      _optionalItemsByService[serviceName]!.add(
        OptionalItem(id: id, name: nama, qty: qty),
      );
      notifyListeners();
    }
  }

  List<List<OptionalItem>> _optionalTargetLists(String? serviceName) {
    if (serviceName != null) {
      final list = _optionalItemsByService[serviceName];
      return list == null ? [] : [list];
    }
    return _optionalItemsByService.values.toList();
  }

  void removeOptionalItem(String id, {String? serviceName}) {
    for (final list in _optionalTargetLists(serviceName)) {
      list.removeWhere((e) => e.id == id);
    }
    notifyListeners();
  }

  void clearOptionalItems() {
    _optionalItemsByService.clear();
    notifyListeners();
  }

  void setOptionalItems(List<Map<String, String>> items) {
    _optionalItemsByService.clear();
    _optionalItemsByService['__global__'] = items
        .map(
          (item) =>
              OptionalItem(id: item['id'] ?? '', name: item['name'] ?? ''),
        )
        .toList();
    notifyListeners();
  }

  void updateOptionalItemQuantity(
    String id,
    int quantity, {
    String? serviceName,
  }) {
    for (final list in _optionalTargetLists(serviceName)) {
      final index = list.indexWhere((e) => e.id == id);
      if (index != -1 && quantity > 0) {
        list[index].qty = quantity;
        notifyListeners();
        return;
      }
    }
  }

  void incrementOptionalItemQuantity(String id, {String? serviceName}) {
    for (final list in _optionalTargetLists(serviceName)) {
      final index = list.indexWhere((e) => e.id == id);
      if (index != -1) {
        list[index].qty++;
        notifyListeners();
        return;
      }
    }
  }

  void decrementOptionalItemQuantity(String id, {String? serviceName}) {
    for (final list in _optionalTargetLists(serviceName)) {
      final index = list.indexWhere((e) => e.id == id);
      if (index != -1 && list[index].qty > 1) {
        list[index].qty--;
        notifyListeners();
        return;
      }
    }
  }

  void setOptionalItemKeterangan(String id, String keterangan) {
    for (final list in _optionalItemsByService.values) {
      final index = list.indexWhere((e) => e.id == id);
      if (index != -1) {
        list[index].keterangan = keterangan;
        notifyListeners();
        return;
      }
    }
  }

  bool isOptionalItemAdded(String id) => optionalItems.any((e) => e.id == id);

  int getOptionalItemQty(String id) {
    for (final list in _optionalItemsByService.values) {
      final index = list.indexWhere((e) => e.id == id);
      if (index != -1) return list[index].qty;
    }
    return 0;
  }

  int getTotalOptionalItemsCount() =>
      optionalItems.fold(0, (sum, item) => sum + item.qty);

  void setPendingOrderFromDetail(TransactionModel trx) {
    final dp = trx.dpAmount;
    final sisa = trx.sisaBayar ?? (trx.totalPrice - dp);

    _pendingOrder = {
      'transaction_id': trx.id,
      'cart_items': trx.items,
      'customer': trx.customer,
      'customer_id': trx.customer?.id ?? '',
      'grand_total': trx.totalPrice,
      'total_kotor': trx.totalKotor,
      'potongan_diskon': trx.potonganDiskon,
      'rounding_amount': trx.roundingAmount,
      'dp_amount': dp,
      'sisa_bayar': sisa,
      'notes': trx.notes,
      'is_paid': false,
      'is_from_detail': true,
      'payment_history_full': trx.paymentHistoryFull,
      'jemput_biaya': trx.jemputBiaya,
      'antar_biaya': trx.antarBiaya,
      // FIX: simpan juga alamat agar bisa di-prefill ke widget
      'jemput_alamat': trx.jemputAlamat ?? '',
      'antar_alamat': trx.antarAlamat ?? '',
      'items_payload': trx.items
          .map(
            (e) => {
              'service_name': e.displayName,
              'price': e.price,
              'qty': e.qty,
              'unit': e.unit,
              'icon_path': e.iconPath,
              'duration': e.duration,
              'duration_unit': e.durationUnit,
              'group_key': e.groupKey,
            },
          )
          .toList(),
    };

    // Samakan pelanggan aktif dengan pemilik nota. Tanpa ini, _selectedCustomer
    // bisa tertinggal dari pelanggan sebelumnya sehingga saldo deposit yang
    // di-fetch/ditampilkan di layar pelunasan milik pelanggan yang salah.
    _selectedCustomer = trx.customer;

    _selectedPaymentMethod = null;
    _selectedSisaPaymentMethod = null;
    _sisaAmount = 0.0;
    _cashReceivedSisa = 0.0;
    _cashReceived = 0.0;
    _dpAmount = dp;
    _isPaid = false;
    _payWithDP = false;
    notifyListeners();
  }

  void setPendingOrder({double dpAmount = 0.0, bool isPaid = true}) {
    if (_selectedCustomer == null) return;

    _dpAmount = dpAmount;
    _isPaid = isPaid;
    _pendingOrder = {
      'customer_id': _selectedCustomer!.id,
      'customer': _selectedCustomer,
      'parfum_id': _selectedParfumId ?? '',
      'discount_id': _selectedDiskon?.id,
      'diskon': _selectedDiskon,
      'payment_method_id': _selectedPaymentMethod?.id,
      'payment_method': _selectedPaymentMethod,
      'metode_pembayaran_nama': getPaymentMethodNama(),
      'subtotal': subtotalRaw,
      'discount_amount': discountAmount,
      'rounding_amount': roundingAmount,
      'grand_total': grandTotal,
      'notes': _notes,
      'dp_amount': dpAmount,
      'is_paid': isPaid,
      'cash_received': _cashReceived,
      'change_amount': changeAmount,
      'optional_items': optionalItemsPayload,
      'optional_items_by_service': optionalItemsByServicePayload,
      'rak_nama': _selectedRakNama ?? '',
      'cart_items': List.from(_cartItems),
      'items_payload': _cartItems
          .map(
            (e) => {
              'service_name': e.displayName,
              'price': e.price,
              'qty': e.qty,
              'unit': e.unit,
              'icon_path': e.iconPath,
              'duration': e.duration,
              'duration_unit': e.durationUnit,
            },
          )
          .toList(),
      'jemput_antar': {
        'jemput_enabled': _jemputAntar.jemputEnabled,
        'jemput_alamat': _jemputAntar.jemputAlamat,
        'jemput_biaya': _jemputAntar.jemputBiaya,
        'antar_enabled': _jemputAntar.antarEnabled,
        'antar_alamat': _jemputAntar.antarAlamat,
        'antar_biaya': _jemputAntar.antarBiaya,
      },
    };
    notifyListeners();
  }

  // Pembayaran yang sedang berjalan: mencegah klik ganda mengirim dua request.
  // Kunci idempotensi per transaksi; dipakai ulang sampai pembayaran berhasil.
  bool _paymentInFlight = false;
  final Map<String, String> _paymentIdempotencyKeys = {};
}
