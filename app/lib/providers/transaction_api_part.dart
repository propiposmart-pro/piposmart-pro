part of '../providers/transaction_provider.dart';

const List<Duration> _paymentRetryDelays = [
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 4),
];

extension TransactionApi on TransactionProvider {
  Future<Map<String, dynamic>> createTransaction({
    bool forcePending = false,
  }) async {
    final validationError = _validateBeforeSubmit();
    if (validationError != null) return _error(validationError);

    final kasirName = await _storage.read(key: 'user_name') ?? '-';
    final snapshot = _buildSnapshot(kasirName: kasirName);

    _setLoading(true);
    try {
      final token = AuthStorage.token;
      final response = await ApiClient.post(
        ApiEndpoints.transactions,
        body: _buildCreatePayload(forcePending: forcePending),
        token: token,
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final createdTotal = grandTotal;
        // Uang yang langsung diterima saat nota dibuat (DP atau tunai) juga
        // langsung masuk pendapatan; pemakaian deposit tidak dihitung.
        final isDepositMethod =
            _selectedPaymentMethod?.id.startsWith('DEPOSIT_') ?? false;
        final receivedNow = _dpAmount > 0
            ? _dpAmount
            : (_isCashPayment
                  ? (_cashReceived < totalToPay ? _cashReceived : totalToPay)
                  : 0.0);
        _handleCreateSuccess(data, snapshot);
        appEventBus.add(SalesOptimistic(createdTotal));
        if (!isDepositMethod && receivedNow > 0) {
          appEventBus.add(IncomeOptimistic(receivedNow.toDouble()));
        }
        notifyOrderStatusChanged();
        return {
          'success': true,
          'data': data['data'],
          'transaction': data['data']['transaction'],
          'nota_config': data['data']['nota_config'],
          'message': data['message'] ?? 'Transaksi berhasil dibuat',
          'snapshot': _lastTransactionSnapshot,
        };
      }
      return _error(data['message'] ?? 'Gagal membuat transaksi');
    } catch (e) {
      return _error('Error: ${e.toString()}');
    } finally {
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>> updateTransaction(
    String transactionId, {
    bool isLunas = false,
  }) async {
    _setLoading(true);
    try {
      final token = AuthStorage.token;
      final payload = {
        'parfum_id': _selectedParfumId,
        'rak_id': _selectedRakId ?? '',
        'diskon_id': _selectedDiskon?.id,
        'catatan': _notes,
        'rounding_mode': _roundingMode.name,
        'details': _cartItems
            .map(
              (item) => {'product_id': item.productId ?? '', 'qty': item.qty},
            )
            .toList(),
        'items': optionalItemsPayload,
        ..._jemputAntarPayload,
      };

      final response = await ApiClient.put(
        '${ApiEndpoints.transactions}/update?id=$transactionId',
        body: payload,
        token: token,
      );
      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await fetchTransactionById(transactionId, silent: true);
        notifyOrderStatusChanged();
        return _success(data['message'] ?? 'Nota berhasil diperbarui');
      }
      return _error(data['message'] ?? 'Gagal memperbarui transaksi');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Mengubah tanggal transaksi (laporan ikut berubah). Izin: update_tanggal.
  Future<Map<String, dynamic>> updateTransactionDate(
    String transactionId,
    DateTime tanggal,
  ) async {
    _setLoading(true);
    try {
      final token = AuthStorage.token;
      final ymd =
          '${tanggal.year.toString().padLeft(4, '0')}-'
          '${tanggal.month.toString().padLeft(2, '0')}-'
          '${tanggal.day.toString().padLeft(2, '0')}';
      final response = await ApiClient.patch(
        '${ApiEndpoints.transactions}/tanggal',
        body: {'id': transactionId, 'tanggal': ymd},
        token: token,
      );
      if (response.statusCode == 200) {
        await fetchTransactionById(transactionId, silent: true);
        notifyOrderStatusChanged();
        return _success('Tanggal transaksi diperbarui');
      }
      final data = jsonDecode(response.body);
      return _error(data['message'] ?? 'Gagal mengubah tanggal transaksi');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Hapus Pesanan: pesanan disembunyikan, jejak (siapa, kapan, alasan) tetap
  /// tersimpan, dan pengembalian dana dicatat seperti Batal.
  Future<Map<String, dynamic>> hapusPesanan(
    String transactionId,
    String alasan,
  ) async {
    _setLoading(true);
    try {
      final response = await ApiClient.post(
        '${ApiEndpoints.transactions}/hapus',
        body: {'id': transactionId, 'alasan': alasan},
        token: AuthStorage.token,
      );
      if (response.statusCode == 200) {
        notifyOrderStatusChanged();
        return _success('Pesanan dihapus');
      }
      final data = jsonDecode(response.body);
      return _error(data['message'] ?? 'Gagal menghapus pesanan');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>> updateTransactionStatus(
    String transactionId,
    String status, {
    String alasan = '',
  }) async {
    _setLoading(true);
    try {
      final token = AuthStorage.token;
      final body = <String, dynamic>{
        'ids': [transactionId],
        'status': status,
        if (status == 'Batal' && alasan.isNotEmpty) 'alasan': alasan,
      };

      final response = await ApiClient.patch(
        '/status/update',
        body: body,
        token: token,
      );

      if (response.statusCode == 200) {
        // Detail hanya membutuhkan transaksi yang sedang dibuka. Daftar dan
        // dashboard disegarkan melalui OrderStatusChanged.
        await fetchTransactionById(transactionId, silent: true);
        notifyOrderStatusChanged();
        return _success('Status berhasil diperbarui');
      }
      final data = jsonDecode(response.body);
      return _error(data['message'] ?? 'Gagal update status pesanan');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  String _paymentKeyFor(String transactionId) {
    return _paymentIdempotencyKeys.putIfAbsent(transactionId, () {
      final rnd = Random.secure();
      final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
      return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    });
  }

  /// Kirim pembayaran dengan retry maksimal 3 kali (jeda 1s, 2s, 4s).
  /// Retry hanya untuk error jaringan/timeout dan 5xx; 4xx langsung dikembalikan.
  Future<http.Response> _postPaymentWithRetry({
    required String url,
    required Map<String, dynamic> body,
    required String? token,
    required String idempotencyKey,
  }) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await ApiClient.post(
          url,
          body: body,
          token: token,
          headers: {'Idempotency-Key': idempotencyKey},
        );
        if (response.statusCode < 500) return response;
        if (attempt >= _paymentRetryDelays.length) return response;
      } catch (_) {
        if (attempt >= _paymentRetryDelays.length) rethrow;
      }
      await Future<void>.delayed(_paymentRetryDelays[attempt]);
    }
  }

  Future<Map<String, dynamic>> processPayment(
    String transactionId,
    double amount,
    String methodId,
  ) async {
    if (_paymentInFlight) {
      return _error('Pembayaran sedang diproses');
    }
    _paymentInFlight = true;
    _setLoading(true);

    try {
      final token = AuthStorage.token;

      final response = await _postPaymentWithRetry(
        url: '${ApiEndpoints.transactions}/payment?id=$transactionId',
        body: {'amount': amount, 'method_id': methodId, ..._jemputAntarPayload},
        token: token,
        idempotencyKey: _paymentKeyFor(transactionId),
      );

      if (response.statusCode == 200) {
        _paymentIdempotencyKeys.remove(transactionId);
        if (!methodId.startsWith('DEPOSIT_')) {
          appEventBus.add(IncomeOptimistic(amount));
        }
        await fetchTransactionById(transactionId, silent: true);
        notifyOrderStatusChanged(immediate: true);
        return _success('Pembayaran Berhasil');
      }

      final data = jsonDecode(response.body);
      return _error(data['message'] ?? 'Gagal memproses pembayaran');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _paymentInFlight = false;
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>> processLunas() async {
    if (_selectedPaymentMethod == null) {
      return _error('Pilih metode pembayaran terlebih dahulu');
    }

    final transactionId = transactionIdFromDetail;
    if (transactionId == null) return _error('ID transaksi tidak ditemukan');

    if (_paymentInFlight) {
      return _error('Pembayaran sedang diproses');
    }
    _paymentInFlight = true;
    _setLoading(true);
    try {
      final token = AuthStorage.token;

      final double amountToPay = totalToPay;

      if (amountToPay <= 0) {
        return _error('Nominal pelunasan tidak boleh nol');
      }

      final response = await _postPaymentWithRetry(
        url: '${ApiEndpoints.transactions}/payment?id=$transactionId',
        body: {
          'amount': amountToPay,
          'method_id': _selectedPaymentMethod!.id,
          ..._jemputAntarPayload,
        },
        token: token,
        idempotencyKey: _paymentKeyFor(transactionId),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        _paymentIdempotencyKeys.remove(transactionId);
        if (!_selectedPaymentMethod!.id.startsWith('DEPOSIT_')) {
          appEventBus.add(IncomeOptimistic(amountToPay));
        }
        await fetchTransactionById(transactionId);
        notifyOrderStatusChanged(immediate: true);
        _pendingOrder = null;
        return _success(data['message'] ?? 'Pelunasan berhasil');
      }
      return _error(data['message'] ?? 'Gagal memproses pelunasan');
    } catch (e) {
      return _error(e.toString());
    } finally {
      _paymentInFlight = false;
      _setLoading(false);
    }
  }

  Future<void> fetchAllTransactions() async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final token = AuthStorage.token;
      final response = await ApiClient.get(
        ApiEndpoints.transactions,
        token: token,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && _isSuccess(data)) {
        _allTransactions = (data['data'] as List)
            .map((e) => TransactionModel.fromJson(e))
            .toList();
      } else {
        _errorMessage = data['message'] ?? 'Gagal mengambil daftar transaksi';
      }
    } catch (e) {
      _errorMessage = 'Terjadi kesalahan sistem';
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchPerformanceTransactions() async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final response = await ApiClient.get(
        ApiEndpoints.performanceTransactions,
        token: AuthStorage.token,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && _isSuccess(data)) {
        _allTransactions = (data['data'] as List)
            .map((e) => TransactionModel.fromJson(e))
            .toList();
      } else {
        _errorMessage = data['message'] ?? 'Gagal mengambil data performa';
      }
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan sistem';
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchDiscounts() async {
    _setLoading(true);
    try {
      final token = AuthStorage.token;
      final response = await ApiClient.get(ApiEndpoints.diskon, token: token);
      final data = jsonDecode(response.body);
      _availableDiscounts = (response.statusCode == 200 && _isSuccess(data))
          ? (data['data'] as List).map((e) => Diskon.fromJson(e)).toList()
          : [];
    } catch (_) {
      _availableDiscounts = [];
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchTransactionById(String id, {bool silent = false}) async {
    _errorMessage = null;
    if (!silent) {
      _currentDetail = null;
      _setLoading(true);
    }
    try {
      final token = AuthStorage.token;
      if (_masterItems.isEmpty) await fetchMasterItems();

      final response = await ApiClient.get(
        '${ApiEndpoints.transactions}/detail?id=$id',
        token: token,
      );
      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && _isSuccess(data)) {
        _currentDetail = TransactionModel.fromJson(
          _remapApiFields(data['data']),
        );
        if (silent) notifyListeners();
      } else {
        _errorMessage = data['message'] ?? 'Detail pesanan tidak ditemukan';
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Gagal memuat detail pesanan';
      debugPrint('fetchTransactionById error: $e');
      notifyListeners();
    } finally {
      if (!silent) _setLoading(false);
    }
  }

  /// Upload / hapus foto cucian (jenis: sebelum | sesudah). Mengembalikan
  /// pesan error, atau null bila berhasil; detail dimuat ulang diam-diam.
  Future<String?> uploadLaundryPhoto(String id, String jenis, File file) async {
    try {
      // Target ukuran foto cucian ±100 KB: coba kombinasi lebar dan kualitas
      // dari yang paling tajam ke paling kecil, berhenti saat sudah cukup kecil.
      File compressed = file;
      for (final step in const [
        (maxWidth: 1024, quality: 70),
        (maxWidth: 1024, quality: 60),
        (maxWidth: 1024, quality: 50),
        (maxWidth: 900, quality: 50),
        (maxWidth: 800, quality: 50),
        (maxWidth: 800, quality: 40),
        (maxWidth: 640, quality: 40),
      ]) {
        compressed = await UploadImageHelper.compressImage(
          file,
          maxWidth: step.maxWidth,
          quality: step.quality,
          prefix: 'foto_$jenis',
        );
        if (await compressed.length() <= 100 * 1024) break;
      }
      final request = http.MultipartRequest(
        'POST',
        ApiClient.buildUri('${ApiEndpoints.transactions}/photo'),
      );
      final token = AuthStorage.token;
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.fields['id'] = id;
      request.fields['jenis'] = jenis;
      request.files.add(
        await http.MultipartFile.fromPath('foto', compressed.path),
      );
      final response = await http.Response.fromStream(await request.send());
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && _isSuccess(data)) {
        await fetchTransactionById(id, silent: true);
        return null;
      }
      return data['message']?.toString() ?? 'Gagal mengunggah foto';
    } catch (e) {
      debugPrint('uploadLaundryPhoto error: $e');
      return 'Gagal mengunggah foto';
    }
  }

  Future<String?> deleteLaundryPhoto(String id, String jenis) async {
    try {
      final response = await ApiClient.delete(
        '${ApiEndpoints.transactions}/photo?id=${Uri.encodeQueryComponent(id)}&jenis=$jenis',
        token: AuthStorage.token,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && _isSuccess(data)) {
        await fetchTransactionById(id, silent: true);
        return null;
      }
      return data['message']?.toString() ?? 'Gagal menghapus foto';
    } catch (e) {
      return 'Gagal menghapus foto';
    }
  }

  Future<void> fetchMasterItems() async {
    try {
      final token = AuthStorage.token;
      final response = await ApiClient.get(ApiEndpoints.items, token: token);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (_isSuccess(data)) {
          final rawItems = data['data'] is List
              ? data['data'] as List
              : data['data'] is Map && data['data']['items'] is List
              ? data['data']['items'] as List
              : const [];
          _masterItems = rawItems
              .whereType<Map>()
              .map(
                (item) =>
                    item.map((key, value) => MapEntry(key.toString(), value)),
              )
              .toList();
        }
      }
    } catch (e) {
      debugPrint('fetchMasterItems error: $e');
    }
  }

  Future<List<TransactionModel>> fetchActiveQueue() async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final token = AuthStorage.token;
      final response = await ApiClient.get(
        '${ApiEndpoints.transactions}/queue',
        token: token,
      );
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && _isSuccess(data)) {
        return (data['data'] as List)
            .map((e) => TransactionModel.fromJson(e))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Map<String, dynamic> _success(String message) => {
    'success': true,
    'message': message,
  };

  Map<String, dynamic> _error(String message) {
    _errorMessage = message;
    notifyListeners();
    return {'success': false, 'message': message};
  }

  DateTime _calculateReadyTime(int duration, String durationUnit) {
    final now = DateTime.now();
    if (durationUnit == 'Hari') return now.add(Duration(days: duration));
    if (durationUnit == 'Jam') return now.add(Duration(hours: duration));
    return now;
  }

  String? validateOrderData() {
    if (_selectedCustomer == null) return 'Pelanggan harus dipilih';
    if (_cartItems.isEmpty) return 'Keranjang kosong';

    if (_jemputAntar.jemputEnabled) {
      if (_jemputAntar.jemputAlamat.trim().isEmpty) {
        return 'Alamat penjemputan harus diisi';
      }
    }
    if (_jemputAntar.antarEnabled) {
      if (_jemputAntar.antarAlamat.trim().isEmpty) {
        return 'Alamat pengantaran harus diisi';
      }
    }

    return null;
  }

  String? _validateBeforeSubmit() {
    final orderError = validateOrderData();
    if (orderError != null) return orderError;

    if (_isPaid) {
      if (_selectedPaymentMethod == null) {
        return 'Transaksi Lunas wajib memilih metode pembayaran';
      }
      if (_isCashPayment && _cashReceived < totalToPay) {
        return 'Uang yang diterima kurang dari total pembayaran';
      }
      if (_selectedSisaPaymentMethod != null &&
          _selectedSisaPaymentMethod!.category.toLowerCase() == 'cash' &&
          _cashReceivedSisa < _sisaAmount) {
        return 'Uang yang diterima untuk sisa kurang dari sisa tagihan';
      }
    } else if (_payWithDP && _dpAmount > 0) {
      if (_selectedPaymentMethod == null) {
        return 'Pembayaran DP wajib memilih metode pembayaran';
      }
      if (_isCashPayment && _cashReceived < _dpAmount) {
        return 'Uang yang diterima kurang dari nominal DP';
      }
    }

    return null;
  }

  Map<String, dynamic> _buildCreatePayload({bool forcePending = false}) {
    final payload = <String, dynamic>{
      'pelanggan_id': _selectedCustomer!.id,
      'parfum_id': _selectedParfumId,
      'rak_id': _selectedRakId,
      'diskon_id': _selectedDiskon?.id,
      // Dynamic QR payments are finalized by Nobu callback, not at order creation.
      'status_pembayaran': forcePending || !_isPaid ? 'Belum Lunas' : 'Lunas',
      'dp_amount': _dpAmount > 0 ? _dpAmount : 0,
      'rounding_mode': _roundingMode.name,
      'catatan': _notes,
      'details': _cartItems
          .map((item) => {'product_id': item.productId ?? '', 'qty': item.qty})
          .toList(),
      'items': optionalItemsPayload,
      ..._jemputAntarPayload,
    };

    if (_selectedPaymentMethod != null) {
      payload['metode_pembayaran_id'] = _selectedPaymentMethod!.id;
    }
    if (_selectedSisaPaymentMethod != null) {
      payload['metode_pembayaran_sisa_id'] = _selectedSisaPaymentMethod!.id;
    }

    return payload;
  }

  void _handleCreateSuccess(
    Map<String, dynamic> data,
    Map<String, dynamic> snapshot,
  ) {
    if (data['data']?['nota_config'] != null) {
      _notaConfig = data['data']['nota_config'];
    }
    final trxData = data['data']?['transaction'] as Map<String, dynamic>?;
    if (trxData != null) {
      snapshot['tr_code'] = trxData['id'] ?? '';
      snapshot['tr_id'] = trxData['tr_id'] ?? trxData['id'] ?? '';
    }
    _lastTransactionSnapshot = snapshot;

    // Jangan mengosongkan draft di sini. Setelah API berhasil, alur masih
    // memproses foto/nota dan menampilkan halaman sukses. Mengosongkan cart
    // terlalu dini membuat halaman Pembayaran sempat berubah menjadi
    // "0 layanan" dan Rp 0 sebelum navigasi ke Pesanan Berhasil selesai.
    // Pesanan baru akan memanggil startNewOrder(), yang mereset draft dengan
    // aman setelah alur sukses selesai.
  }

  Map<String, dynamic> _buildSnapshot({String? kasirName}) {
    final estSelesai = estimateCompletion;
    final double sisaBayar = grandTotal - _dpAmount;

    return {
      'customer': _selectedCustomer,
      'customer_id': _selectedCustomer?.id ?? '000',
      'customer_name': _selectedCustomer?.name ?? '-',
      'kasir_name': kasirName ?? '-',
      'parfum': _selectedParfum,
      'parfum_id': _selectedParfumId,
      'parfum_nama': _selectedParfum?.nama ?? '-',
      'diskon': _selectedDiskon,
      'payment_method': _selectedPaymentMethod,
      'metode_pembayaran_nama': getPaymentMethodNama(),
      'payment_display': getPaymentDisplayText(),
      'payment_detail': getPaymentDetailText(),
      'cart_items': List<CartItem>.from(_cartItems),
      'optional_items': optionalItemsPayload,
      'optional_items_by_service': optionalItemsByServicePayload,
      'order_detail': getOrderDetailString(),
      'details': _cartItems
          .map(
            (item) => {
              'nama_layanan': item.serviceName,
              'nama_kategori': item.categoryName,
              'dtr_nama_layanan': item.serviceName,
              'dtr_qty': item.qty,
              'qty': item.qty,
              'dtr_satuan': item.unit,
              'satuan': item.unit,
              'dtr_subtotal': item.subtotal,
              'subtotal': item.subtotal,
              'duration': item.duration,
              'duration_unit': item.durationUnit,
              'group_key': item.groupKey,
              'ready_at': (item.readyAt ?? estSelesai).toIso8601String(),
            },
          )
          .toList(),
      'subtotal': itemsSubtotal,
      'tr_subtotal': itemsSubtotal,
      'subtotal_kotor': subtotalRaw,
      'tr_total_kotor': subtotalRaw,
      'discount_amount': discountAmount,
      'tr_diskon': discountAmount,
      'rounding_amount': roundingAmount,
      'tr_rounding': roundingAmount,
      'grand_total': grandTotal,
      'tr_total': grandTotal,
      'total_to_pay': totalToPay,
      'dp_amount': _dpAmount,
      'tr_dp': _dpAmount,
      'sisa_bayar': sisaBayar,
      'tr_sisa': sisaBayar,
      'cash_received': _cashReceived,
      'tr_cash': _cashReceived,
      'change_amount': changeAmount,
      'notes': _notes,
      'payment_status': paymentStatusText,
      'tr_status_pembayaran': paymentStatusText,
      'estimated_date': estSelesai,
      'created_at': DateTime.now(),
      'tr_code': '',
      'tr_id': '',
      'rak_nama': _selectedRakNama ?? '',
      'jemput_alamat': _jemputAntar.jemputEnabled
          ? _jemputAntar.jemputAlamat
          : '',
      'jemput_biaya': _jemputAntar.jemputBiaya,
      'antar_alamat': _jemputAntar.antarEnabled ? _jemputAntar.antarAlamat : '',
      'antar_biaya': _jemputAntar.antarBiaya,
      'total_biaya_jemput_antar': _jemputAntar.totalBiaya,
    };
  }

  String _lookupMasterItemName(String itemId) {
    if (itemId.isEmpty) return itemId;
    final normalizedItemId = itemId.trim().toLowerCase();
    final master = _masterItems.firstWhere(
      (m) =>
          m['ID']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['id']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['item_id']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['ItemID']?.toString().trim().toLowerCase() == normalizedItemId,
      orElse: () => {},
    );
    if (master.isEmpty) return itemId;
    return master['Nama']?.toString() ??
        master['nama']?.toString() ??
        master['name']?.toString() ??
        master['item_name']?.toString() ??
        itemId;
  }

  String? _lookupMasterItemIcon(String itemId) {
    if (itemId.isEmpty) return null;
    final normalizedItemId = itemId.trim().toLowerCase();
    final master = _masterItems.firstWhere(
      (m) =>
          m['ID']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['id']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['item_id']?.toString().trim().toLowerCase() == normalizedItemId ||
          m['ItemID']?.toString().trim().toLowerCase() == normalizedItemId,
      orElse: () => {},
    );
    if (master.isEmpty) return null;

    final icon =
        master['icon']?.toString() ??
        master['Icon']?.toString() ??
        master['iconPath']?.toString() ??
        master['jp_gambar']?.toString() ??
        master['gambar']?.toString();

    if (icon == null || icon.isEmpty) return null;
    return icon;
  }

  Map<String, dynamic> _remapApiFields(Map<String, dynamic> raw) {
    ({int value, String unit})? estimateDurationFromDates(
      Map<String, dynamic> map,
    ) {
      final readyAtRaw = map['ready_at'] ?? map['dtr_ready_at'];
      final createdAtRaw = map['created_at'] ?? map['dtr_created'];
      final readyAt = readyAtRaw != null
          ? DateTime.tryParse(readyAtRaw.toString())?.toLocal()
          : null;
      final createdAt = createdAtRaw != null
          ? DateTime.tryParse(createdAtRaw.toString())?.toLocal()
          : null;

      if (readyAt == null || createdAt == null) return null;
      final diff = readyAt.difference(createdAt);
      if (diff.inMinutes <= 0) return null;
      if (diff.inMinutes < 24 * 60) {
        return (
          value: (diff.inMinutes / 60).ceil().clamp(1, 999).toInt(),
          unit: 'Jam',
        );
      }
      return (
        value: (diff.inMinutes / (24 * 60)).ceil().clamp(1, 999).toInt(),
        unit: 'Hari',
      );
    }

    final normalizedDetails = (raw['details'] as List? ?? []).map((e) {
      final map = e as Map<String, dynamic>;
      final meta = map['product_metadata'] as Map<String, dynamic>? ?? {};
      debugPrint('=== RAW DETAIL MAP ===');
      debugPrint(map.toString());
      debugPrint('=== META ===');
      debugPrint(meta.toString());
      final productId =
          (map['product_id'] ?? map['dtr_produk'] ?? map['jp_id'] ?? '')
              .toString();
      final masterIcon = _lookupMasterItemIcon(productId);
      final estimatedDuration = estimateDurationFromDates(map);
      final duration =
          meta['durasi'] ??
          map['duration'] ??
          map['durasi'] ??
          estimatedDuration?.value;
      return {
        ...map,
        ...meta,
        'service_name':
            meta['nama'] ?? map['service_name'] ?? map['nama_layanan'] ?? '-',
        'price': meta['harga'] ?? map['price'] ?? map['harga'] ?? 0,
        'qty': map['qty'] ?? map['dtr_qty'] ?? 1,
        'unit': meta['satuan'] ?? map['unit'] ?? map['satuan'] ?? 'Pcs',
        'duration': duration,
        'duration_unit':
            meta['durasi_satuan'] ??
            map['duration_unit'] ??
            map['durasi_satuan'] ??
            estimatedDuration?.unit ??
            (duration != null ? 'Hari' : null),
        'icon_path':
            meta['icon'] ??
            map['icon_path'] ??
            masterIcon ??
            'assets/icons/ic_baju.webp',
        'product_metadata': meta,
      };
    }).toList();

    Map<String, dynamic>? paymentMethodMapped;
    DateTime? paidAt;

    final paymentHistory = raw['payment_history'] as List?;
    if (paymentHistory != null && paymentHistory.isNotEmpty) {
      final lastPayment = paymentHistory.last as Map<String, dynamic>;
      paidAt = DateTime.tryParse(
        (lastPayment['tanggal_dp'] ??
                lastPayment['created_at'] ??
                lastPayment['paid_at'] ??
                '')
            .toString(),
      )?.toLocal();

      final metode =
          lastPayment['metode_pembayaran'] as Map<String, dynamic>? ??
          lastPayment['payment_method'] as Map<String, dynamic>?;

      paymentMethodMapped = metode != null
          ? {
              'id': metode['ID'] ?? metode['id'] ?? '',
              'name': metode['Nama'] ?? metode['name'] ?? 'Cash',
              'category': metode['Kategori'] ?? metode['category'] ?? 'Cash',
              'bank_name': metode['NamaBank'] ?? metode['bank_name'],
              'ewallet_provider':
                  metode['EwalletProvider'] ?? metode['ewallet_provider'],
              'account_number': metode['NomorAkun'] ?? metode['account_number'],
              'account_holder':
                  metode['NamaPemilik'] ?? metode['account_holder'],
              'phone_number': metode['NomorHP'] ?? metode['phone_number'],
            }
          : {
              'id': lastPayment['metode_pembayaran_id'] ?? '',
              'name': lastPayment['nama_metode'] ?? 'Cash',
              'category': lastPayment['kategori'] ?? 'Cash',
              'bank_name': lastPayment['nama_bank'],
              'ewallet_provider': lastPayment['nama_ewallet'],
              'account_number': lastPayment['nomor_rekening'],
              'account_holder': lastPayment['nama_pemilik'],
              'phone_number': lastPayment['nomor_hp'],
            };
    }

    final optionalItems = (raw['items'] as List? ?? []).map((e) {
      final itemId =
          (e['item_id'] ??
                  e['ItemID'] ??
                  e['itemId'] ??
                  e['id_item'] ??
                  e['dtr_item'] ??
                  '')
              .toString()
              .trim();
      final namaFromApi =
          (e['item_name'] ??
                  e['nama_item'] ??
                  e['NamaItem'] ??
                  e['ItemName'] ??
                  e['Nama'] ??
                  e['nama'] ??
                  e['name'] ??
                  '')
              .toString()
              .trim();
      final namaFromMaster = _lookupMasterItemName(itemId);
      final resolvedName =
          (namaFromMaster != itemId && namaFromMaster.isNotEmpty)
          ? namaFromMaster
          : namaFromApi.isNotEmpty
          ? namaFromApi
          : itemId;
      return {
        'item_id': itemId,
        'name': resolvedName,
        'qty': e['qty'] ?? 1,
        'keterangan': e['keterangan']?.toString() ?? '',
        'service_name': e['service_name']?.toString() ?? '',
      };
    }).toList();

    return {
      ...raw,
      'id': raw['tr_id']?.toString() ?? raw['id']?.toString(),
      'invoice_number': raw['tr_id']?.toString() ?? raw['id']?.toString(),
      'kasir_name':
          raw['kasir_name']?.toString() ??
          raw['tr_userupdate']?.toString() ??
          raw['updated_by']?.toString() ??
          raw['created_by']?.toString(),
      'order_status': raw['order_status'] ?? raw['status_order'],
      'payment_status': raw['payment_status'] ?? raw['status_pembayaran'],
      'total_price':
          raw['total_akhir'] ?? raw['total_price'] ?? raw['total_kotor'] ?? 0,
      'potongan_diskon': raw['potongan_diskon'] ?? 0,
      'rounding_amount': raw['rounding_amount'] ?? raw['tr_rounding'] ?? 0,
      'total_kotor': raw['total_kotor'] ?? 0,
      'notes': raw['notes'] ?? raw['catatan'] ?? '',
      'customer': raw['customer'] ?? raw['pelanggan'],
      'details': normalizedDetails,
      'payment_method': paymentMethodMapped,
      'paid_at': paidAt?.toIso8601String(),
      'dp_amount': raw['dp_amount'] ?? raw['tr_dp'] ?? 0,
      'sisa_bayar': raw['sisa_bayar'] ?? raw['tr_sisa'],
      'payment_history_full': paymentHistory,
      'optional_items': optionalItems,
      'rak_nama':
          (raw['rak'] as Map?)?['nama']?.toString() ??
          raw['rak_nama']?.toString() ??
          '',
      'jemput_alamat': raw['jemput_alamat'],
      'jemput_biaya': (raw['jemput_biaya'] as num?)?.toDouble() ?? 0.0,
      'antar_alamat': raw['antar_alamat'],
      'antar_biaya': (raw['antar_biaya'] as num?)?.toDouble() ?? 0.0,
    };
  }
}
