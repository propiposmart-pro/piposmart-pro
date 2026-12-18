part of 'payroll_provider.dart';

extension PayrollApi on PayrollProvider {
  DateTime _parseDateTime(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text == '-') {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.tryParse(text) ??
        DateTime.tryParse('${text}T00:00:00') ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> fetchAll({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      // Tampilkan payroll aktif terlebih dahulu. Data pendukung dimuat
      // setelahnya agar halaman tidak menunggu seluruh endpoint selesai.
      await fetchDashboard(silent: true);
      await Future.wait([
        fetchPendingEmployees(silent: true),
        fetchConfigs(silent: true),
        fetchHistory(silent: true),
      ]);
    } finally {
      if (!silent) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> fetchDashboard({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.getWithCache(
        '/payroll/active',
        token: token,
        timeout: PayrollProvider._requestTimeout,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        _summary = Map<String, dynamic>.from(body['data'] ?? {});
        _activeItems = List<Map<String, dynamic>>.from(
          (_summary?['items'] ?? const []).map(
            (e) => Map<String, dynamic>.from(e),
          ),
        );
        final apiUpcoming = List<Map<String, dynamic>>.from(
          (_summary?['akan_datang'] ?? const []).map(
            (e) => Map<String, dynamic>.from(e),
          ),
        );
        // Backend juga mengirim draft payroll berikutnya di `items`. Jangan
        // biarkan item unpaid yang tanggalnya belum tiba hilang hanya karena
        // pegawai tersebut sudah memiliki payroll paid pada periode ini.
        final today = DateTime.now();
        final todayOnly = DateTime(today.year, today.month, today.day);
        String upcomingKey(Map<String, dynamic> item) {
          final employee = item['pegawai_id']?.toString() ?? '';
          final due = item['due_date']?.toString().split('T').first ?? '';
          return '$employee|$due';
        }

        final existingUpcomingKeys = <String>{};
        final validApiUpcoming = apiUpcoming.where((item) {
          final raw = item['due_date']?.toString();
          final due = raw == null ? null : DateTime.tryParse(raw);
          if (due != null &&
              !DateTime(due.year, due.month, due.day).isAfter(todayOnly)) {
            return false;
          }
          existingUpcomingKeys.add(upcomingKey(item));
          return true;
        }).toList();
        final futureItems = _activeItems.where((item) {
          if (_isDeletedPayrollItem(item) || _isPaidPayrollItem(item)) {
            return false;
          }
          final raw = item['due_date']?.toString();
          final due = raw == null ? null : DateTime.tryParse(raw);
          if (due == null) return false;
          return DateTime(due.year, due.month, due.day).isAfter(todayOnly);
        });
        _upcomingItems = [
          ...validApiUpcoming,
          ...futureItems.where(
            (item) => !existingUpcomingKeys.contains(upcomingKey(item)),
          ),
        ];
        _errorMessage = null;
        // Beri tahu listener walau dipanggil silent, supaya card di list
        // (mis. setelah kembali dari layar detail) langsung ikut update
        // tanpa menunggu timer refresh 30 detik.
        notifyListeners();
      } else {
        _errorMessage = body['message']?.toString() ?? 'Gagal memuat payroll';
        // Surface error meski dipanggil silent (mis. via fetchAll) supaya UI
        // bisa menampilkannya, bukan diam dengan data lama.
        if (silent) notifyListeners();
      }
    } catch (e) {
      _errorMessage = 'Gagal memuat payroll';
      if (silent) notifyListeners();
    } finally {
      if (!silent) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> fetchPendingEmployees({bool silent = false}) async {
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.getWithCache(
        '/payroll/pending-employees',
        token: token,
        timeout: PayrollProvider._requestTimeout,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        _pendingEmployees = List<Map<String, dynamic>>.from(
          (body['data'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
        );
        notifyListeners();
      }
    } catch (_) {
      _errorMessage = 'Gagal memuat data payroll';
      notifyListeners();
    }
  }

  Future<void> fetchConfigs({bool silent = false}) async {
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.getWithCache(
        '/payroll/configs',
        token: token,
        timeout: PayrollProvider._requestTimeout,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        _configs = List<Map<String, dynamic>>.from(
          (body['data'] ?? const []).map((e) => Map<String, dynamic>.from(e)),
        );
        notifyListeners();
      }
    } catch (_) {
      _errorMessage = 'Gagal memuat data payroll';
      notifyListeners();
    }
  }

  Future<void> fetchHistory({bool silent = false}) async {
    try {
      final token = AuthStorage.token;
      const page = 1;
      const limit = 20;
      final res = await ApiClient.getWithCache(
        '/payroll/history?page=$page&limit=$limit',
        token: token,
        timeout: PayrollProvider._requestTimeout,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        final raw = body['data'];
        final items = raw is Map ? raw['items'] : raw;
        _historyItems = List<Map<String, dynamic>>.from(
          (items ?? const []).map((e) => Map<String, dynamic>.from(e)),
        );
        notifyListeners();
      }
    } catch (_) {
      _errorMessage = 'Gagal memuat data payroll';
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> saveSalaryConfig({
    required String pegawaiId,
    required Map<String, dynamic> payload,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.post(
        '/payroll/configs/$pegawaiId',
        body: payload,
        token: token,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        await fetchAll(silent: true);
        return {
          'success': true,
          'message': body['message'] ?? 'Tersimpan',
          'data': body['data'],
        };
      }
      return {
        'success': false,
        'message': body['message'] ?? 'Gagal menyimpan konfigurasi gaji',
      };
    } catch (_) {
      return {'success': false, 'message': 'Terjadi kesalahan sistem'};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> fetchItemDetail(String itemId) async {
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.get('/payroll/items/$itemId', token: token);
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        return {
          'success': true,
          'data': Map<String, dynamic>.from(body['data'] ?? {}),
        };
      }
      return {
        'success': false,
        'message': body['message']?.toString() ?? 'Gagal memuat detail payroll',
      };
    } catch (_) {
      return {'success': false, 'message': 'Terjadi kesalahan sistem'};
    }
  }

  Future<Map<String, dynamic>> updateItemComponents({
    required String itemId,
    required Map<String, dynamic> payload,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.put(
        '/payroll/items/$itemId',
        body: payload,
        token: token,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        await fetchAll(silent: true);
        return {
          'success': true,
          'message': body['message'] ?? 'Tersimpan',
          'data': body['data'] is Map
              ? Map<String, dynamic>.from(body['data'])
              : <String, dynamic>{},
        };
      }
      return {
        'success': false,
        'message': body['message'] ?? 'Gagal menyimpan komponen payroll',
      };
    } catch (_) {
      return {'success': false, 'message': 'Terjadi kesalahan sistem'};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> deleteItem(String itemId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = AuthStorage.token;
      final res = await ApiClient.delete(
        '/payroll/items/$itemId',
        token: token,
      );
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        await fetchAll(silent: true);
        return {'success': true, 'message': body['message'] ?? 'Berhasil'};
      }
      return {
        'success': false,
        'message': body['message'] ?? 'Gagal menghapus item payroll',
      };
    } catch (_) {
      return {'success': false, 'message': 'Terjadi kesalahan sistem'};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> markPaid({
    required String itemId,
    required String paymentMethod,
    String? buktiPath,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final token = AuthStorage.token;
      // Multipart: kirim metode + (opsional) file struk sebagai bukti, yang
      // otomatis dilampirkan ke record pengeluaran di backend.
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiClient.baseUrl}/payroll/items/$itemId/paid'),
      );
      request.headers.addAll({'Authorization': 'Bearer $token'});
      request.fields['payment_method'] = paymentMethod;
      if (buktiPath != null && buktiPath.isNotEmpty) {
        request.files.add(
          await http.MultipartFile.fromPath('bukti', buktiPath),
        );
      }
      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      final body = jsonDecode(res.body);
      if (res.statusCode == 200 && body['status'] == true) {
        await fetchAll(silent: true);
        return {
          'success': true,
          'message': body['message'] ?? 'Berhasil',
          'data': body['data'] is Map
              ? Map<String, dynamic>.from(body['data'])
              : <String, dynamic>{},
        };
      }
      return {
        'success': false,
        'message': body['message'] ?? 'Gagal memproses pembayaran',
      };
    } catch (_) {
      return {'success': false, 'message': 'Terjadi kesalahan sistem'};
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> markBulkPaid({
    required List<String> itemIds,
    required String paymentMethod,
  }) async {
    final token = AuthStorage.token;
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiClient.baseUrl}/payroll/items/bulk-paid'),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['item_ids'] = jsonEncode(itemIds);
    request.fields['payment_method'] = paymentMethod;
    final response = await http.Response.fromStream(await request.send());
    final body = jsonDecode(response.body);
    if (response.statusCode == 200 && body['status'] == true) {
      await fetchAll(silent: true);
      return {'success': true, 'data': body['data'] ?? {}};
    }
    return {
      'success': false,
      'message': body['message'] ?? 'Gagal membayar payroll',
    };
  }

  Future<bool> isWelcomeSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PayrollProvider.welcomeSeenKey) ?? false;
  }

  Future<void> markWelcomeSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PayrollProvider.welcomeSeenKey, true);
  }

  Future<Map<String, dynamic>> addItemComponent({
    required String itemId,
    required Map<String, dynamic> detail,
    required String type,
    required String rawName,
    required num amount,
  }) async {
    if (amount <= 0) {
      return {'success': false, 'message': 'Nominal harus lebih dari 0'};
    }
    // Pertahankan potongan alfa yang sudah diterapkan. Komponen tersebut
    // tidak boleh hilang ketika bonus/potongan manual baru ditambahkan.
    final current =
        (detail['components'] as List?)?.cast<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[];
    final next = current.where((component) {
      return component['type']?.toString().toLowerCase() != 'base';
    }).toList();
    next.add({
      'type': type,
      'name': rawName.trim().isEmpty
          ? (type == 'deduction' ? 'Potongan' : 'Bonus')
          : rawName.trim(),
      'amount': amount,
    });
    return updateItemComponents(
      itemId: itemId,
      payload: _componentPayload(detail, next),
    );
  }

  Future<Map<String, dynamic>> removeItemComponent({
    required String itemId,
    required Map<String, dynamic> detail,
    required Map<String, dynamic> component,
  }) async {
    final current =
        (detail['components'] as List?)?.cast<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[];
    final next = <Map<String, dynamic>>[];
    var removed = false;
    for (final item in current) {
      if (!removed && PayrollProvider.isSameComponent(item, component)) {
        removed = true;
        continue;
      }
      next.add(item);
    }
    return updateItemComponents(
      itemId: itemId,
      payload: _componentPayload(detail, next),
    );
  }

  Future<Map<String, dynamic>> saveConfigInputs({
    required String pegawaiId,
    required String salaryType,
    required num amount,
    required String scheduleType,
    required int payDay,
    required int payEveryDays,
    required String payDayName,
  }) async {
    if (amount <= 0) {
      return {'success': false, 'message': 'Nominal gaji harus lebih dari 0'};
    }
    return saveSalaryConfig(
      pegawaiId: pegawaiId,
      payload: {
        'salary_type': salaryType.toLowerCase(),
        'is_active': true,
        'amount': amount,
        'schedule_type': scheduleType,
        'pay_day': payDay,
        'pay_every_days': payEveryDays,
        'pay_day_name': payDayName,
      },
    );
  }
}
