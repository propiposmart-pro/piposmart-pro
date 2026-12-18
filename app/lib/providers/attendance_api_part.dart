part of 'attendance_provider.dart';

extension AttendanceApi on AttendanceProvider {
  void resetForOutlet() {
    _records = [];
    _leaveRequests = [];
    _overtimeRequests = [];
    _holidays = [];
    _employeeNames = const {};
    _hasMoreRecords = true;
    _hasMoreLeaveRequests = true;
    _attendanceError = null;
    _loadConfigError = null;
    notifyListeners();
  }

  String? holidayLabelFor(DateTime date) {
    final weekday =
        date.weekday % 7; // Dart: Senin=1..Minggu=7 -> 0=Minggu..6=Sabtu
    final ymd =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    String? weekly;
    for (final h in _holidays) {
      if ((h['date']?.toString() ?? '').startsWith(ymd)) {
        return h['label']?.toString();
      }
      if (h['date'] == null && h['weekday'] == weekday) {
        weekly = h['label']?.toString();
      }
    }
    return weekly;
  }

  Future<void> loadLeaveState() async {
    // Migrasi: hapus cache izin lama yang tidak lagi dipakai.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('attendance_leave_until');
  }

  Future<Map<String, dynamic>> checkIn() =>
      _submitAttendance('/attendance/check-in');

  Future<Map<String, dynamic>> checkOut() =>
      _submitAttendance('/attendance/check-out');

  Future<Map<String, dynamic>> requestLeave({
    required DateTime date,
    required String reason,
    String leaveType = 'IZIN',
    int durationDays = 1,
  }) async {
    final response = await ApiClient.post(
      '/attendance/leave-requests',
      token: AuthStorage.token,
      body: {
        'work_date':
            '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
        'leave_type': leaveType,
        'reason': reason,
        'duration_days': durationDays,
      },
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success =
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['status'] == true;
    if (success) {
      await loadLeaveRequests(paginated: true);
    }
    return {
      'success': success,
      'message': body['message'] ?? 'Pengajuan izin gagal',
    };
  }

  Future<Map<String, dynamic>> requestOvertime({
    required DateTime workDate,
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  }) async {
    final response = await ApiClient.post(
      '/attendance/overtime-requests',
      token: AuthStorage.token,
      body: {
        'work_date': DateFormat('yyyy-MM-dd').format(workDate),
        'start_at': startAt.toUtc().toIso8601String(),
        'end_at': endAt.toUtc().toIso8601String(),
        'reason': reason,
      },
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success =
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['status'] == true;
    if (success) await loadOvertimeRequests();
    return {
      'success': success,
      'message': body['message'] ?? 'Pengajuan lembur gagal',
    };
  }

  Future<List<Map<String, dynamic>>> loadOvertimeRequests({
    String? status,
  }) async {
    final query = status == null ? '' : '?status=$status';
    final response = await ApiClient.get(
      '/attendance/overtime-requests$query',
      token: AuthStorage.token,
    );
    if (response.statusCode != 200) return [];
    final raw = (jsonDecode(response.body) as Map<String, dynamic>)['data'];
    final data = raw is Map ? raw['requests'] : raw;
    if (data is! List) return [];
    final rows = data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (status == 'PENDING' || status == null) {
      _overtimeRequests = rows;
      notifyListeners();
    }
    return rows;
  }

  Future<Map<String, dynamic>> decideOvertime({
    required String id,
    required String status,
    int? approvedMinutes,
  }) async {
    final response = await ApiClient.patch(
      '/attendance/overtime-requests/$id',
      token: AuthStorage.token,
      body: {
        'status': status,
        if (approvedMinutes != null) 'approved_minutes': approvedMinutes,
      },
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success = response.statusCode >= 200 && response.statusCode < 300;
    if (success) {
      await loadOvertimeRequests(status: 'PENDING');
    }
    return {
      'success': success,
      'message': body['message'] ?? 'Keputusan lembur gagal',
    };
  }

  Future<void> loadRecords({
    DateTime? date,
    DateTime? month,
    bool paginated = false,
    bool append = false,
  }) async {
    final token = AuthStorage.token;
    if (token == null || token.isEmpty) return;
    final query = <String>[];
    if (date != null) {
      query.add('date=${DateFormat('yyyy-MM-dd').format(date)}');
    }
    if (month != null) {
      query.add('month=${DateFormat('yyyy-MM').format(month)}');
    }
    if (paginated) {
      if (month == null) {
        query.add('month=${DateFormat('yyyy-MM').format(DateTime.now())}');
      }
      query.add('limit=$AttendanceProvider._historyPageSize');
      query.add('offset=${append ? _records.length : 0}');
    }
    final path =
        '/attendance/records${query.isEmpty ? '' : '?${query.join('&')}'}';
    final response = await ApiClient.getWithCache(
      path,
      token: token,
      timeout: AttendanceProvider._requestTimeout,
    );
    if (response.statusCode != 200) return;
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final rawData = body['data'];
    final data = rawData is Map ? rawData['records'] : rawData;
    if (data is List) {
      final items = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      _records = append ? [..._records, ...items] : items;
      _hasMoreRecords = paginated && rawData is Map
          ? rawData['has_more'] == true
          : false;
      notifyListeners();
    }
  }

  Future<void> loadLeaveRequests({
    DateTime? month,
    bool paginated = false,
    bool append = false,
  }) async {
    final token = AuthStorage.token;
    if (token == null || token.isEmpty) return;
    final currentMonth = DateFormat('yyyy-MM').format(month ?? DateTime.now());
    final query = paginated
        ? '?month=$currentMonth&limit=$AttendanceProvider._historyPageSize&offset=${append ? _leaveRequests.length : 0}'
        : month == null
        ? ''
        : '?month=$currentMonth';
    final response = await ApiClient.getWithCache(
      '/attendance/leave-requests$query',
      token: token,
      timeout: AttendanceProvider._requestTimeout,
    );
    if (response.statusCode != 200) return;
    final rawData = (jsonDecode(response.body) as Map<String, dynamic>)['data'];
    final data = rawData is Map ? rawData['requests'] : rawData;
    if (data is List) {
      final items = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      _leaveRequests = append ? [..._leaveRequests, ...items] : items;
      _hasMoreLeaveRequests = paginated && rawData is Map
          ? rawData['has_more'] == true
          : false;
      notifyListeners();
    }
  }

  Future<void> loadMoreEmployeeAttendanceHistory() async {
    if (_loadingMoreHistory || !hasMoreHistory) return;
    _loadingMoreHistory = true;
    notifyListeners();
    try {
      await Future.wait([
        if (_hasMoreRecords) loadRecords(paginated: true, append: true),
        if (_hasMoreLeaveRequests)
          loadLeaveRequests(paginated: true, append: true),
      ]);
    } finally {
      _loadingMoreHistory = false;
      notifyListeners();
    }
  }

  Future<void> loadHolidays() async {
    final token = AuthStorage.token;
    if (token == null || token.isEmpty) return;
    final response = await ApiClient.getWithCache(
      '/attendance/holidays',
      token: token,
      timeout: AttendanceProvider._requestTimeout,
    );
    if (response.statusCode != 200) return;
    final data = (jsonDecode(response.body) as Map<String, dynamic>)['data'];
    if (data is List) {
      _holidays = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> addHoliday({
    String? date,
    int? weekday,
    String? label,
  }) async {
    final resolvedLabel = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : (weekday != null &&
                  weekday >= 0 &&
                  weekday < AttendanceProvider.weekdayNames.length
              ? 'Libur ${AttendanceProvider.weekdayNames[weekday]}'
              : 'Hari Libur');
    final response = await ApiClient.post(
      '/attendance/holidays',
      token: AuthStorage.token,
      body: {'date': date, 'weekday': weekday, 'label': resolvedLabel},
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success =
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['status'] == true;
    if (success) await loadHolidays();
    return {
      'success': success,
      'message': body['message'] ?? 'Gagal menambah hari libur',
    };
  }

  Future<Map<String, dynamic>> deleteHoliday(String id) async {
    final response = await ApiClient.delete(
      '/attendance/holidays/$id',
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success =
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['status'] == true;
    if (success) await loadHolidays();
    return {
      'success': success,
      'message': body['message'] ?? 'Gagal menghapus hari libur',
    };
  }

  Future<Map<String, dynamic>> _submitAttendance(String endpoint) async {
    _isSubmittingAttendance = true;
    _attendanceError = null;
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('GPS belum aktif di perangkat');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Izin lokasi diblokir. Aktifkan dari pengaturan aplikasi',
        );
      }
      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi diperlukan untuk melakukan absensi');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final response = await ApiClient.post(
        endpoint,
        token: AuthStorage.token,
        body: {'latitude': position.latitude, 'longitude': position.longitude},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          body['status'] != true) {
        throw Exception(body['message']?.toString() ?? 'Absensi gagal');
      }
      _lastAttendance = Map<String, dynamic>.from(body['data'] ?? {});
      await loadRecords(paginated: true);
      return {
        'success': true,
        'message': body['message'],
        'data': _lastAttendance,
      };
    } catch (e) {
      _attendanceError = e.toString().replaceFirst('Exception: ', '');
      // Refresh even when the server says the check-in already exists.
      await loadRecords();
      return {'success': false, 'message': _attendanceError};
    } finally {
      _isSubmittingAttendance = false;
      notifyListeners();
    }
  }

  bool isShiftNameTaken(
    List<AttendanceShift> shifts,
    String name, {
    String? except,
  }) => shifts.any((s) => s.name == name && s.name != except);

  /// Ganti nama shift [oldName] menjadi [newName] beserta jam & auto-approve.
  List<AttendanceShift> renameShift(
    List<AttendanceShift> shifts,
    String oldName,
    String newName, {
    required bool autoApproveLeave,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
  }) => shifts
      .map(
        (shift) => shift.name == oldName
            ? AttendanceShift(
                name: newName,
                autoApproveLeave: autoApproveLeave,
                startTime: startTime,
                endTime: endTime,
                employeeIds: shift.employeeIds,
              )
            : shift,
      )
      .toList();

  /// Ubah status persetujuan izin otomatis untuk shift [shiftName].
  List<AttendanceShift> setShiftAutoApprove(
    List<AttendanceShift> shifts,
    String shiftName,
    bool autoApproveLeave,
  ) => shifts
      .map(
        (shift) => shift.name == shiftName
            ? AttendanceShift(
                name: shift.name,
                autoApproveLeave: autoApproveLeave,
                startTime: shift.startTime,
                endTime: shift.endTime,
                employeeIds: shift.employeeIds,
              )
            : shift,
      )
      .toList();

  Future<Map<String, dynamic>> toggleShiftAutoApprove({
    required String shiftName,
    required bool autoApproveLeave,
  }) async {
    try {
      final updatedShifts = setShiftAutoApprove(
        _configuration.shifts,
        shiftName,
        autoApproveLeave,
      );
      final updated = await save(
        AttendanceConfiguration(
          isConfigured: true,
          startTime: _configuration.startTime,
          endTime: _configuration.endTime,
          autoApproveLeave: _configuration.autoApproveLeave,
          shifts: updatedShifts,
        ),
      );
      return {
        'success': true,
        'message': 'Persetujuan izin otomatis diperbarui',
        'data': updated,
      };
    } catch (error) {
      return {
        'success': false,
        'message': error.toString().replaceFirst('Exception: ', ''),
      };
    }
  }

  Future<AttendanceConfiguration> load() async {
    final token = AuthStorage.token;
    if (token == null || token.isEmpty) {
      return _configuration;
    }
    final response = await ApiClient.get(
      '/attendance/configuration',
      token: token,
    );
    if (response.statusCode != 200) {
      throw Exception('Gagal memuat konfigurasi absensi');
    }
    final data =
        ((jsonDecode(response.body) as Map<String, dynamic>)['data'] as Map?)
            ?.cast<String, dynamic>() ??
        const {};
    _configuration = AttendanceConfiguration.fromApi(data);
    notifyListeners();
    return _configuration;
  }

  Future<AttendanceConfiguration> save(AttendanceConfiguration value) async {
    final token = AuthStorage.token;
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login tidak tersedia');
    }
    if (value.isConfigured && value.shifts.isEmpty) {
      throw Exception('Minimal satu shift harus dipilih');
    }
    final uniqueShifts = <String, AttendanceShift>{
      for (final shift in value.shifts) shift.name: shift,
    }.values.toList();
    final normalized = uniqueShifts.isEmpty
        ? value
        : AttendanceConfiguration(
            isConfigured: value.isConfigured,
            startTime: _earliestStart(uniqueShifts),
            endTime: _latestEnd(uniqueShifts),
            autoApproveLeave: value.autoApproveLeave,
            lateToleranceMinutes: value.lateToleranceMinutes,
            shifts: uniqueShifts,
          );
    final response = await ApiClient.put(
      '/attendance/configuration',
      token: token,
      body: normalized.toApi(),
    );
    if (response.statusCode != 200) {
      throw Exception('Gagal menyimpan konfigurasi absensi');
    }
    _configuration = normalized;
    notifyListeners();
    return normalized;
  }

  TimeOfDay _earliestStart(List<AttendanceShift> shifts) => shifts
      .map((shift) => shift.startTime)
      .reduce((a, b) => _minutes(a) < _minutes(b) ? a : b);

  TimeOfDay _latestEnd(List<AttendanceShift> shifts) => shifts
      .map((shift) => shift.endTime)
      .reduce((a, b) => _minutes(a) > _minutes(b) ? a : b);

  Future<AttendanceConfiguration> deleteShift(String shiftName) async {
    final remainingShifts = removeShift(_configuration.shifts, shiftName);
    final updated = AttendanceConfiguration(
      isConfigured: remainingShifts.isNotEmpty,
      startTime: _configuration.startTime,
      endTime: _configuration.endTime,
      autoApproveLeave: _configuration.autoApproveLeave,
      shifts: remainingShifts,
    );
    return save(updated);
  }

  Future<void> loadEmployeeAttendanceData() async {
    await loadLeaveState();
    await Future.wait([
      loadRecords(paginated: true),
      loadLeaveRequests(paginated: true),
      loadHolidays(),
      loadOvertimeRequests(),
    ]);
  }

  Future<Position?> refreshLocation() async {
    _loadingLocation = true;
    _locationError = null;
    debugPrint('📍 Location: mulai membaca lokasi perangkat');
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _locationError = 'Aktifkan GPS/lokasi perangkat Anda.';
        return null;
      }
      var permission = await Geolocator.checkPermission();
      debugPrint('📍 Location: service=true permission=$permission');
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _locationError = 'Izinkan akses lokasi untuk aplikasi ini.';
        return null;
      }
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 0,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (_) {
        debugPrint(
          '📍 Location: current position timeout/error, mencoba lokasi terakhir',
        );
        position = await Geolocator.getLastKnownPosition();
      }
      if (position == null) {
        _locationError =
            'Lokasi belum tersedia. Tunggu beberapa detik lalu coba lagi.';
        return null;
      }
      _currentPosition = position;
      debugPrint(
        '📍 Location: berhasil lat=${position.latitude}, lng=${position.longitude}, accuracy=${position.accuracy}m',
      );
      return position;
    } catch (error) {
      debugPrint('📍 Location: gagal membaca lokasi: $error');
      _locationError = 'Lokasi belum dapat dibaca. Coba aktifkan GPS kembali.';
      return null;
    } finally {
      _loadingLocation = false;
      notifyListeners();
    }
  }

  double? calculateDistance(double? outletLat, double? outletLng) {
    if (outletLat == null || outletLng == null || _currentPosition == null) {
      return null;
    }
    return Geolocator.distanceBetween(
      outletLat,
      outletLng,
      _currentPosition!.latitude,
      _currentPosition!.longitude,
    );
  }

  bool isWithinRadius(
    double? outletLat,
    double? outletLng,
    double radiusMeters,
  ) {
    final dist = calculateDistance(outletLat, outletLng);
    return dist != null && dist <= radiusMeters;
  }

  Future<Map<String, dynamic>> submitAttendance({required bool isCheckOut}) {
    if (isSubmittingAttendance) {
      return Future.value({
        'success': false,
        'message': 'Sedang memproses absensi',
      });
    }
    return isCheckOut ? checkOut() : checkIn();
  }

  Future<Map<String, dynamic>> submitLeaveRequest({
    required String leaveType,
    required String duration,
    required String reason,
  }) {
    final durationDays = int.tryParse(duration) ?? 1;
    return requestLeave(
      date: DateTime.now(),
      leaveType: leaveType,
      durationDays: durationDays,
      reason: '$duration: $reason',
    );
  }

  Future<void> loadConfigurationData(PegawaiProvider employeeProvider) async {
    _isLoadingConfig = true;
    _loadConfigError = null;
    notifyListeners();

    try {
      await load();
      try {
        if (employeeProvider.employees.isEmpty) {
          await employeeProvider.fetchEmployees();
        }
        _employeeNames = {
          for (final employee in employeeProvider.employees)
            employee.id: employee.nama,
        };
      } catch (_) {
        // Schedule data remains usable even if employee names cannot load.
      }
    } catch (_) {
      _configuration = AttendanceConfiguration.defaults();
      _loadConfigError =
          'Backend absensi belum tersedia. Hubungi administrator untuk memperbarui server.';
    } finally {
      _isLoadingConfig = false;
      notifyListeners();
    }
  }

  Future<void> loadOwnerDashboard(PegawaiProvider employeeProvider) async {
    _isLoadingConfig = true;
    _loadConfigError = null;
    notifyListeners();
    try {
      if (employeeProvider.employees.isEmpty) {
        await employeeProvider.fetchEmployees();
      }
      await Future.wait([
        load(),
        loadRecords(),
        loadLeaveRequests(),
        loadHolidays(),
        loadOvertimeRequests(status: 'PENDING'),
      ]);
      _employeeNames = {
        for (final e in employeeProvider.employees) e.id: e.nama,
      };
    } catch (_) {
      _loadConfigError =
          'Backend absensi belum tersedia. Hubungi administrator untuk memperbarui server.';
    } finally {
      _isLoadingConfig = false;
      notifyListeners();
    }
  }

  Future<void> loadOwnerAttendanceMonth(DateTime month) async {
    await Future.wait([
      loadRecords(month: month),
      loadLeaveRequests(month: month),
    ]);
  }

  Future<void> loadOwnerAttendanceRange(DateTimeRange range) async {
    _isLoadingConfig = true;
    _loadConfigError = null;
    notifyListeners();
    final startMonth = DateTime(range.start.year, range.start.month);
    final endMonth = DateTime(range.end.year, range.end.month);
    try {
      await load();
      await loadHolidays();
      await loadOwnerAttendanceMonth(startMonth);
      if (startMonth.year != endMonth.year ||
          startMonth.month != endMonth.month) {
        final firstRecords = List<Map<String, dynamic>>.from(_records);
        final firstLeaves = List<Map<String, dynamic>>.from(_leaveRequests);
        await loadOwnerAttendanceMonth(endMonth);
        final recordKeys = <String>{
          for (final record in _records)
            '${record['employee_id']}:${record['work_date']}:${record['id']}',
        };
        _records = [
          ..._records,
          ...firstRecords.where(
            (record) => recordKeys.add(
              '${record['employee_id']}:${record['work_date']}:${record['id']}',
            ),
          ),
        ];
        final leaveKeys = <String>{
          for (final leave in _leaveRequests)
            '${leave['employee_id']}:${leave['work_date']}:${leave['id']}',
        };
        _leaveRequests = [
          ..._leaveRequests,
          ...firstLeaves.where(
            (leave) => leaveKeys.add(
              '${leave['employee_id']}:${leave['work_date']}:${leave['id']}',
            ),
          ),
        ];
      }
    } catch (error) {
      _loadConfigError = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoadingConfig = false;
      notifyListeners();
    }
  }

  String shiftNameForEmployee(String employeeId) {
    for (final s in _configuration.shifts) {
      if (s.employeeIds.contains(employeeId)) return s.name;
    }
    return '';
  }

  String todayStatusFor(String employeeId) {
    for (final r in _leaveRequests) {
      if (_isTodayField(r['work_date']) &&
          r['employee_id']?.toString() == employeeId &&
          _leaveApproved(r['status'])) {
        return 'IZIN';
      }
    }
    for (final r in _records) {
      if (!_isTodayField(r['work_date'])) continue;
      if (r['employee_id']?.toString() != employeeId) continue;
      final st = (r['status']?.toString() ?? 'HADIR').toUpperCase();
      if (r['check_in_at'] != null) {
        return st == 'TERLAMBAT' ? 'TERLAMBAT' : 'HADIR';
      }
      if (st == 'ALFA') return 'ALFA';
    }

    // Setelah jam selesai shift, pegawai yang tidak memiliki record absen
    // harus dihitung sebagai ALFA (bukan terus-menerus BELUM_ABSEN).
    // Status ini dihitung di client karena ALFA bukan record yang dibuat saat
    // check-in; backend hanya menyimpan record ketika pegawai benar-benar absen.
    final now = DateTime.now();
    if (_configuration.isConfigured && holidayLabelFor(now) == null) {
      final shiftName = shiftNameForEmployee(employeeId);
      if (shiftName.isEmpty) return 'BELUM_ABSEN';
      AttendanceShift? shift;
      for (final item in _configuration.shifts) {
        if (item.name == shiftName) {
          shift = item;
          break;
        }
      }
      final end = shift?.endTime ?? _configuration.endTime;
      final endAt = DateTime(
        now.year,
        now.month,
        now.day,
        end.hour,
        end.minute,
      );
      if (now.isAfter(endAt)) return 'ALFA';
    }
    return 'BELUM_ABSEN';
  }

  int ownerCountByStatus(PegawaiProvider ep, String status) =>
      ownerTodayRoster(ep).where((r) => r['status'] == status).length;

  ({int hadir, int izin, int alfa}) attendanceSummaryFor(
    String employeeId, {
    int? year,
    int? month,
    DateTime? from,
    DateTime? to,
  }) {
    var hadir = 0;
    var alfa = 0;
    for (final r in recordsForEmployee(employeeId)) {
      final date = DateTime.tryParse(r['work_date']?.toString() ?? '');
      if (date == null ||
          (from != null &&
              date.isBefore(DateTime(from.year, from.month, from.day))) ||
          (to != null && date.isAfter(DateTime(to.year, to.month, to.day))) ||
          (year != null && date.year != year) ||
          (month != null && date.month != month)) {
        continue;
      }
      final st = (r['status']?.toString() ?? 'HADIR').toUpperCase();
      if (st == 'ALFA') {
        alfa++;
      } else if (r['check_in_at'] != null) {
        hadir++;
      }
    }
    final izin = _leaveRequests
        .where(
          (r) =>
              r['employee_id']?.toString() == employeeId &&
              _leaveApproved(r['status']) &&
              (from == null ||
                  (DateTime.tryParse(r['work_date']?.toString() ?? '')?.isAfter(
                        DateTime(
                          from.year,
                          from.month,
                          from.day,
                        ).subtract(const Duration(days: 1)),
                      ) ??
                      false)) &&
              (to == null ||
                  (DateTime.tryParse(
                        r['work_date']?.toString() ?? '',
                      )?.isBefore(
                        DateTime(
                          to.year,
                          to.month,
                          to.day,
                        ).add(const Duration(days: 1)),
                      ) ??
                      false)) &&
              (year == null ||
                  DateTime.tryParse(r['work_date']?.toString() ?? '')?.year ==
                      year) &&
              (month == null ||
                  DateTime.tryParse(r['work_date']?.toString() ?? '')?.month ==
                      month),
        )
        .length;
    return (hadir: hadir, izin: izin, alfa: alfa);
  }

  Future<Map<String, dynamic>> setLeaveStatus(
    String id,
    String status, {
    String? reason,
  }) async {
    final response = await ApiClient.patch(
      '/attendance/leave-requests/$id',
      token: AuthStorage.token,
      body: {
        'status': status,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final success =
        response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['status'] == true;
    if (success) await loadLeaveRequests();
    return {
      'success': success,
      'message':
          body['message'] ??
          'Gagal memperbarui pengajuan izin (server belum siap)',
    };
  }

  Set<String> getAssignedEmployeeIdsForShift(String shiftName) {
    try {
      final shift = _configuration.shifts.firstWhere(
        (item) => item.name == shiftName,
      );
      return shift.employeeIds.toSet();
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, dynamic>> assignEmployeesToShift({
    required String shiftName,
    required List<String> employeeIds,
    required PegawaiProvider employeeProvider,
  }) async {
    try {
      final updatedShifts = assignEmployees(
        _configuration.shifts,
        shiftName,
        employeeIds,
      );
      final updated = await save(
        AttendanceConfiguration(
          isConfigured: true,
          startTime: _configuration.startTime,
          endTime: _configuration.endTime,
          autoApproveLeave: _configuration.autoApproveLeave,
          shifts: updatedShifts,
        ),
      );
      _employeeNames = {
        for (final employee in employeeProvider.employees)
          employee.id: employee.nama,
      };
      notifyListeners();
      return {
        'success': true,
        'message': 'Karyawan berhasil diatur',
        'data': updated,
      };
    } catch (error) {
      return {
        'success': false,
        'message': error.toString().replaceFirst('Exception: ', ''),
      };
    }
  }

  Future<Map<String, dynamic>> deleteShiftAndSave(String shiftName) async {
    try {
      final updated = await deleteShift(shiftName);
      return {
        'success': true,
        'message': 'Shift $shiftName berhasil dihapus',
        'data': updated,
      };
    } catch (_) {
      return {'success': false, 'message': 'Gagal menghapus shift $shiftName'};
    }
  }
}
