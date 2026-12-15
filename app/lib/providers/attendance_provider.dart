import 'dart:convert';

import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/data/models/pegawai_model.dart';
import 'package:piposmart_pro/providers/pegawai_provider.dart';
import 'package:piposmart_pro/screens/operational/employee/attendance/attendance_configuration.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'attendance_api_part.dart';

class AttendanceProvider extends ChangeNotifier {
  static const _requestTimeout = Duration(seconds: 5);
  AttendanceConfiguration _configuration = AttendanceConfiguration.defaults();
  AttendanceConfiguration get configuration => _configuration;

  bool _isSubmittingAttendance = false;
  Map<String, dynamic>? _lastAttendance;
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _leaveRequests = [];
  List<Map<String, dynamic>> _overtimeRequests = [];
  bool _hasMoreRecords = true;
  bool _hasMoreLeaveRequests = true;
  bool _loadingMoreHistory = false;
  static const int _historyPageSize = 12;
  List<Map<String, dynamic>> _holidays = [];
  String? _attendanceError;
  Position? _currentPosition;
  bool _loadingLocation = false;
  String? _locationError;
  bool _isLoadingConfig = true;
  String? _loadConfigError;
  Map<String, String> _employeeNames = const {};

  bool get isSubmittingAttendance => _isSubmittingAttendance;
  Map<String, dynamic>? get lastAttendance => _lastAttendance;
  String? get attendanceError => _attendanceError;
  List<Map<String, dynamic>> get records => List.unmodifiable(_records);
  List<Map<String, dynamic>> get leaveRequests =>
      List.unmodifiable(_leaveRequests);
  List<Map<String, dynamic>> get overtimeRequests =>
      List.unmodifiable(_overtimeRequests);
  bool get loadingMoreHistory => _loadingMoreHistory;
  bool get hasMoreHistory => _hasMoreRecords || _hasMoreLeaveRequests;
  List<Map<String, dynamic>> get holidays => List.unmodifiable(_holidays);
  Position? get currentPosition => _currentPosition;
  bool get loadingLocation => _loadingLocation;
  String? get locationError => _locationError;
  bool get isLoadingConfig => _isLoadingConfig;
  String? get loadConfigError => _loadConfigError;
  Map<String, String> get employeeNames => _employeeNames;

  /// Membersihkan data outlet sebelumnya sebelum mengambil data outlet baru.
  /// Tanpa reset ini, dashboard masih dapat menghitung records/izin dari outlet
  /// lama selama request outlet baru belum selesai.

  bool _isInCurrentMonth(Map<String, dynamic> record) {
    final date = DateTime.tryParse(record['work_date']?.toString() ?? '');
    final now = DateTime.now();
    return date != null && date.year == now.year && date.month == now.month;
  }

  int get hadirCount => _records.where((record) {
    final status = (record['status']?.toString() ?? 'HADIR').toUpperCase();
    return _isInCurrentMonth(record) &&
        (status == 'HADIR' ||
            status == 'TERLAMBAT' ||
            status == 'LUPA_ABSEN_PULANG');
  }).length;
  int get izinCount {
    final approvedLeaveDates = _leaveRequests.where((request) {
      final status = (request['status']?.toString() ?? '').toUpperCase();
      return _isInCurrentMonth(request) &&
          (status == 'APPROVED' || status == 'DISETUJUI' || status == 'APROVE');
    }).length;
    final recordedLeaveDates = _records.where((record) {
      return _isInCurrentMonth(record) &&
          (record['status']?.toString() ?? '').toUpperCase() == 'IZIN';
    }).length;
    return approvedLeaveDates + recordedLeaveDates;
  }

  int get alfaCount => _records
      .where(
        (record) =>
            _isInCurrentMonth(record) &&
            (record['status']?.toString() ?? '').toUpperCase() == 'ALFA',
      )
      .length;

  bool get hasCheckedIn => todayRecord?['check_in_at'] != null;
  bool get hasCheckedOut => todayRecord?['check_out_at'] != null;
  bool get canRequestOvertime {
    if (overtimeRequests.any((item) {
      final status = item['status']?.toString().toUpperCase();
      return status == 'PENDING' || status == 'APPROVED';
    }))
      return false;
    final record = todayRecord;
    if (record == null || record['check_in_at'] == null) return false;
    if (record['auto_checkout'] == true) return true;
    final shiftName = record['shift_name']?.toString();
    final shift = _configuration.shifts.where((s) => s.name == shiftName);
    final end = shift.isNotEmpty ? shift.first.endTime : _configuration.endTime;
    final now = DateTime.now();
    final endAt = DateTime(now.year, now.month, now.day, end.hour, end.minute);
    return now.isAfter(endAt);
  }

  bool get hasPendingOvertime => overtimeRequests.any(
    (item) => item['status']?.toString().toUpperCase() == 'PENDING',
  );

  String get actionLabel {
    if (hasActiveLeave) return 'Sedang Izin';
    if (hasCheckedOut) return 'Absensi Selesai';
    if (hasCheckedIn && !isShiftEndReached) return 'Menunggu Jam Pulang';
    if (hasCheckedIn) return 'Absen Pulang';
    return 'Hadir';
  }

  IconData get actionIcon {
    if (hasActiveLeave) return Icons.event_busy_rounded;
    if (hasCheckedOut) return Icons.check_circle_rounded;
    if (hasCheckedIn && !isShiftEndReached) return Icons.lock_clock_rounded;
    if (hasCheckedIn) return Icons.logout_rounded;
    return Icons.login_rounded;
  }

  bool get isShiftEndReached {
    final record = todayRecord;
    if (record == null || record['check_in_at'] == null) return false;
    final shiftName = record['shift_name']?.toString();
    final shift = _configuration.shifts.where((s) => s.name == shiftName);
    final end = shift.isNotEmpty ? shift.first.endTime : _configuration.endTime;
    final now = DateTime.now();
    final endAt = DateTime(now.year, now.month, now.day, end.hour, end.minute);
    return !now.isBefore(endAt);
  }

  bool get isCheckOutAction =>
      hasCheckedIn && !hasCheckedOut && !hasActiveLeave && isShiftEndReached;

  bool get isActionAvailable =>
      !hasActiveLeave && !hasCheckedOut && (!hasCheckedIn || isShiftEndReached);

  /// Label libur untuk [date] jika outlet libur pada hari itu, selain itu null.

  Map<String, dynamic>? get todayRecord {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    for (final record in _records) {
      if ((record['work_date']?.toString() ?? '').startsWith(today)) {
        return record;
      }
    }
    return null;
  }

  /// Izin aktif = ada pengajuan izin berstatus disetujui untuk tanggal hari ini.
  /// Diambil dari data server (leaveRequests), bukan cache lokal.
  bool get hasActiveLeave {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    for (final request in _leaveRequests) {
      if (!(request['work_date']?.toString() ?? '').startsWith(today)) continue;
      final status = (request['status']?.toString() ?? '').toUpperCase();
      if (status == 'APPROVED' || status == 'DISETUJUI' || status == 'APROVE') {
        return true;
      }
    }
    return false;
  }

  /// True bila sudah ada pengajuan izin untuk hari ini yang belum ditolak
  /// (masih PENDING atau sudah disetujui). Dipakai untuk mencegah pengajuan
  /// izin ganda di hari yang sama selagi menunggu keputusan owner.
  bool get hasPendingLeaveToday {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    for (final request in _leaveRequests) {
      if (!(request['work_date']?.toString() ?? '').startsWith(today)) continue;
      final status = (request['status']?.toString() ?? '').toUpperCase();
      if (status == 'REJECTED' || status == 'DITOLAK' || status == 'TOLAK') {
        continue;
      }
      return true;
    }
    return false;
  }

  /// Nama hari (index 0 = Minggu) untuk UI absensi & hari libur.
  static const List<String> weekdayNames = [
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];
  static const List<String> weekdayShort = [
    'Min',
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
  ];

  /// Format tanggal ISO "yyyy-MM-dd" untuk payload API.
  static String isoDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  /// Label tanggal untuk kartu record absensi (mis. "Sen, 04 Sep 2026").
  static String formatAttendanceDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return parsed == null
        ? 'Tanggal absensi'
        : DateFormat('EEE, dd MMM yyyy', 'id_ID').format(parsed);
  }

  /// Jam absensi "HH:mm" dari timestamp server (null → "--:--").
  static String formatAttendanceTime(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed == null
        ? '--:--'
        : DateFormat('HH:mm').format(parsed.toLocal());
  }

  /// Pecahan label tanggal libur untuk kartu di layar hari libur.
  static ({String text, String day, String month}) holidayDateParts(
    String raw,
  ) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return (text: raw, day: '--', month: '');
    }
    return (
      text: DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(parsed),
      day: DateFormat('dd').format(parsed),
      month: DateFormat('MMM', 'id_ID').format(parsed).toUpperCase(),
    );
  }

  List<AttendanceShift> addShift(
    List<AttendanceShift> shifts,
    String shiftName, {
    bool autoApproveLeave = false,
    TimeOfDay startTime = const TimeOfDay(hour: 6, minute: 0),
    TimeOfDay endTime = const TimeOfDay(hour: 17, minute: 0),
  }) {
    if (shifts.any((shift) => shift.name == shiftName)) {
      return shifts;
    }
    return [
      ...shifts,
      AttendanceShift(
        name: shiftName,
        autoApproveLeave: autoApproveLeave,
        startTime: startTime,
        endTime: endTime,
      ),
    ];
  }

  List<AttendanceShift> removeShift(
    List<AttendanceShift> shifts,
    String shiftName,
  ) => shifts.where((shift) => shift.name != shiftName).toList();

  /// Pilihan nama shift standar untuk form pengaturan absensi.
  static const List<String> shiftOptions = ['Shift Pagi', 'Shift Malam'];

  /// True bila [name] sudah dipakai shift lain (selain [except]).

  List<AttendanceShift> assignEmployees(
    List<AttendanceShift> shifts,
    String shiftName,
    List<String> employeeIds,
  ) => shifts
      .map(
        (shift) => AttendanceShift(
          name: shift.name,
          autoApproveLeave: shift.autoApproveLeave,
          startTime: shift.startTime,
          endTime: shift.endTime,
          employeeIds: shift.name == shiftName
              ? employeeIds
              : shift.employeeIds,
        ),
      )
      .toList();

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  static String formatTimeOfDay(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}.'
      '${time.minute.toString().padLeft(2, '0')}';

  bool _isTodayField(dynamic workDate) =>
      (workDate?.toString() ?? '').startsWith(isoDate(DateTime.now()));

  bool _leaveApproved(dynamic status) {
    final st = (status?.toString() ?? '').toUpperCase();
    return st == 'APPROVED' || st == 'DISETUJUI' || st == 'APROVE';
  }

  /// Nama shift yang memuat [employeeId] (kosong bila belum ditugaskan).

  /// Status kehadiran hari ini: BELUM_ABSEN | HADIR | TERLAMBAT | ALFA | IZIN.

  Map<String, dynamic>? todayRecordFor(String employeeId) {
    Map<String, dynamic>? fallback;
    for (final r in _records) {
      if (_isTodayField(r['work_date']) &&
          r['employee_id']?.toString() == employeeId) {
        fallback ??= r;
        if (r['check_in_at'] != null) return r;
      }
    }
    return fallback;
  }

  /// Daftar karyawan aktif + status absensi hari ini untuk kartu
  /// "Kehadiran Hari Ini". Diurutkan: masalah dulu (alfa, belum absen).
  List<Map<String, dynamic>> ownerTodayRoster(
    PegawaiProvider employeeProvider,
  ) {
    const rank = {
      'ALFA': 0,
      'BELUM_ABSEN': 1,
      'TERLAMBAT': 2,
      'IZIN': 3,
      'HADIR': 4,
    };
    final rows = employeeProvider.employees
        .where(PegawaiProvider.isActiveEmployee)
        .map(
          (e) => {
            'id': e.id,
            'name': e.nama,
            'shift_name': shiftNameForEmployee(e.id),
            'status': todayStatusFor(e.id),
            'record': todayRecordFor(e.id),
            'overtime': _overtimeRequests.firstWhere(
              (o) => o['employee_id']?.toString() == e.id,
              orElse: () => <String, dynamic>{},
            ),
          },
        )
        .toList();
    rows.sort((a, b) {
      final byRank = (rank[a['status']] ?? 9).compareTo(rank[b['status']] ?? 9);
      return byRank != 0
          ? byRank
          : (a['name'] as String).toLowerCase().compareTo(
              (b['name'] as String).toLowerCase(),
            );
    });
    return rows;
  }

  List<Map<String, dynamic>> ownerRosterForMonth(
    PegawaiProvider employeeProvider,
    DateTime month, {
    DateTimeRange? range,
  }) {
    bool inSelectedPeriod(dynamic value) {
      final date = DateTime.tryParse(value?.toString() ?? '');
      if (date == null) return false;
      final day = DateTime(date.year, date.month, date.day);
      if (range != null) {
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final end = DateTime(range.end.year, range.end.month, range.end.day);
        return !day.isBefore(start) && !day.isAfter(end);
      }
      return date.year == month.year && date.month == month.month;
    }

    final rows = employeeProvider.employees
        .where(PegawaiProvider.isActiveEmployee)
        .map((employee) {
          final records = _records.where((record) {
            return record['employee_id']?.toString() == employee.id &&
                inSelectedPeriod(record['work_date']);
          }).toList();
          final leaves = _leaveRequests.where((leave) {
            return leave['employee_id']?.toString() == employee.id &&
                inSelectedPeriod(leave['work_date']) &&
                _leaveApproved(leave['status']);
          }).toList();
          // Dalam rekap bulanan satu karyawan dapat memiliki beberapa record
          // (HADIR dan ALFA). Pilih record kehadiran aktual terlebih dahulu,
          // bukan record ALFA yang kebetulan berada di posisi pertama.
          records.sort((a, b) {
            int priority(Map<String, dynamic> record) {
              final status = (record['status']?.toString() ?? 'HADIR')
                  .toUpperCase();
              if (record['check_in_at'] != null && status == 'TERLAMBAT')
                return 0;
              if (record['check_in_at'] != null) return 1;
              if (status == 'IZIN') return 2;
              if (status == 'ALFA') return 3;
              return 4;
            }

            final byStatus = priority(a).compareTo(priority(b));
            if (byStatus != 0) return byStatus;
            return (b['work_date']?.toString() ?? '').compareTo(
              a['work_date']?.toString() ?? '',
            );
          });
          records.removeWhere((item) {
            final status = (item['status']?.toString() ?? '').toUpperCase();
            final date = DateTime.tryParse(item['work_date']?.toString() ?? '');
            return status == 'ALFA' &&
                date != null &&
                holidayLabelFor(date) != null;
          });
          final record = records.isEmpty ? null : records.first;
          String status = 'BELUM_ABSEN';
          if (record != null) {
            status = (record['status']?.toString() ?? 'HADIR').toUpperCase();
          } else if (leaves.isNotEmpty) {
            status = 'IZIN';
          }
          return <String, dynamic>{
            'id': employee.id,
            'name': employee.nama,
            'shift_name': shiftNameForEmployee(employee.id),
            'status': status,
            'record': record,
            'has_leave': leaves.isNotEmpty,
            'has_alfa': records.any(
              (item) =>
                  (item['status']?.toString() ?? '').toUpperCase() == 'ALFA',
            ),
          };
        })
        .toList();
    const rank = {
      'ALFA': 0,
      'BELUM_ABSEN': 1,
      'TERLAMBAT': 2,
      'IZIN': 3,
      'HADIR': 4,
    };
    rows.sort((a, b) {
      final byRank = (rank[a['status']] ?? 9).compareTo(rank[b['status']] ?? 9);
      return byRank != 0
          ? byRank
          : (a['name'] as String).compareTo(b['name'] as String);
    });
    return rows;
  }

  /// Jumlah pengajuan izin yang masih menunggu keputusan owner.
  int get pendingLeaveCount => _leaveRequests.where((r) {
    final st = (r['status']?.toString() ?? '').toUpperCase();
    return st == 'PENDING' || st == 'MENUNGGU' || st.isEmpty;
  }).length;

  /// Semua pengajuan izin, terbaru dulu.
  List<Map<String, dynamic>> get leaveRequestsSorted {
    final list = List<Map<String, dynamic>>.from(_leaveRequests);
    list.sort(
      (a, b) =>
          (b['created_at']?.toString() ?? b['work_date']?.toString() ?? '')
              .compareTo(
                a['created_at']?.toString() ?? a['work_date']?.toString() ?? '',
              ),
    );
    return list;
  }

  List<Map<String, dynamic>> recordsForEmployee(String employeeId) {
    final list = _records
        .where((r) => r['employee_id']?.toString() == employeeId)
        .toList();
    list.sort(
      (a, b) => (b['work_date']?.toString() ?? '').compareTo(
        a['work_date']?.toString() ?? '',
      ),
    );
    return list;
  }

  List<Map<String, dynamic>> leavesForEmployee(String employeeId) =>
      _leaveRequests
          .where((r) => r['employee_id']?.toString() == employeeId)
          .toList();

  /// Rekap Hadir / Izin / Alfa sepanjang data yang termuat untuk 1 karyawan.

  /// Setujui / tolak / batalkan pengajuan izin.
  /// [status]: APPROVED | REJECTED | PENDING.

  List<Pegawai> getAvailableEmployeesForShift(
    String shiftName,
    List<Pegawai> allEmployees,
  ) {
    return allEmployees.where((employee) => employee.status == 1).toList();
  }
}
