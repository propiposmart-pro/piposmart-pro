import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class PendapatanFilter {
  final String? metodePembayaran;
  final String filterBerdasarkan;
  final int? bulan;
  final int? tahun;
  final DateTime? startDate;
  final DateTime? endDate;

  const PendapatanFilter({
    this.metodePembayaran,
    this.filterBerdasarkan = 'Bulanan',
    this.bulan,
    this.tahun,
    this.startDate,
    this.endDate,
  });

  static const Object _sentinel = Object();

  PendapatanFilter copyWith({
    Object? metodePembayaran = _sentinel,
    String? filterBerdasarkan,
    int? bulan,
    int? tahun,
    Object? startDate = _sentinel,
    Object? endDate = _sentinel,
  }) {
    return PendapatanFilter(
      metodePembayaran: metodePembayaran == _sentinel
          ? this.metodePembayaran
          : metodePembayaran as String?,
      filterBerdasarkan: filterBerdasarkan ?? this.filterBerdasarkan,
      bulan: bulan ?? this.bulan,
      tahun: tahun ?? this.tahun,
      startDate: startDate == _sentinel
          ? this.startDate
          : startDate as DateTime?,
      endDate: endDate == _sentinel ? this.endDate : endDate as DateTime?,
    );
  }
}

class PendapatanFilterSheet extends StatefulWidget {
  final PendapatanFilter initialFilter;

  const PendapatanFilterSheet({super.key, required this.initialFilter});

  @override
  State<PendapatanFilterSheet> createState() => _PendapatanFilterSheetState();
}

class _PendapatanFilterSheetState extends State<PendapatanFilterSheet> {
  static const Color kPrimary = AppPalette.primary;

  String? _metodePembayaran;
  late String _periodMode;
  late int _bulan;
  late int _tahun;
  DateTime? _tanggalMulai;
  DateTime? _tanggalSelesai;

  final _dateFormat = DateFormat('d MMMM yyyy', 'id_ID');
  final List<String> _namaBulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _metodePembayaran = widget.initialFilter.metodePembayaran;
    _periodMode = widget.initialFilter.filterBerdasarkan;
    _bulan = widget.initialFilter.bulan ?? DateTime.now().month;
    _tahun = widget.initialFilter.tahun ?? DateTime.now().year;
    _tanggalMulai = widget.initialFilter.startDate;
    _tanggalSelesai = widget.initialFilter.endDate;
  }

  void _reset() {
    setState(() {
      _metodePembayaran = null;
      _periodMode = 'Minggu Ini';
      _bulan = DateTime.now().month;
      _tahun = DateTime.now().year;
      _tanggalMulai = null;
      _tanggalSelesai = null;
    });
  }

  DateTimeRange get _activeRange {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    switch (_periodMode) {
      case 'Bulanan':
        final monthStart = DateTime(_tahun, _bulan, 1);
        final monthEnd = DateTime(_tahun, _bulan + 1, 0);
        return DateTimeRange(
          start: monthStart,
          end: monthEnd.isAfter(today) ? today : monthEnd,
        );
      case 'Tahunan':
        final yearStart = DateTime(_tahun, 1, 1);
        final yearEnd = DateTime(_tahun, 12, 31);
        return DateTimeRange(
          start: yearStart,
          end: yearEnd.isAfter(today) ? today : yearEnd,
        );
      case 'Custom':
        return DateTimeRange(
          start: _tanggalMulai ?? today.subtract(const Duration(days: 6)),
          end: _tanggalSelesai ?? today,
        );
      default:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
    }
  }

  void _apply() {
    DateTime? start;
    DateTime? end;

    if (_periodMode == 'Bulanan') {
      start = DateTime(_tahun, _bulan, 1);
      end = DateTime(_tahun, _bulan + 1, 0);
    } else if (_periodMode == 'Tahunan') {
      start = DateTime(_tahun, 1, 1);
      end = DateTime(_tahun, 12, 31);
    } else if (_periodMode == 'Minggu Ini') {
      start = DateTime.now().subtract(const Duration(days: 6));
      end = DateTime.now();
    } else {
      start = _tanggalMulai;
      end = _tanggalSelesai;
    }

    final result = PendapatanFilter(
      metodePembayaran: _metodePembayaran,
      filterBerdasarkan: _periodMode,
      bulan: _periodMode == 'Bulanan' ? _bulan : null,
      tahun: (_periodMode == 'Bulanan' || _periodMode == 'Tahunan')
          ? _tahun
          : null,
      startDate: start,
      endDate: end,
    );
    Navigator.pop(context, result);
  }

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1B2A4A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 16, color: kPrimary),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metodeList = context.watch<LaporanProvider>().incomeMethods;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final canApply =
        _periodMode != 'Custom' ||
        (_tanggalMulai != null && _tanggalSelesai != null);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppPalette.ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Filter Pendapatan',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _reset,
            child: const Text(
              'Reset',
              style: TextStyle(color: kPrimary, fontWeight: AppFont.w800),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _card(
              title: 'Metode Pembayaran',
              icon: Icons.account_balance_wallet_rounded,
              child: _buildMetodeSelector(metodeList),
            ),
            _card(
              title: 'Periode Laporan',
              icon: Icons.calendar_month_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPeriodToggle(),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                          return SizeTransition(
                            sizeFactor: animation,
                            axisAlignment: -1.0,
                            child: FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                          );
                        },
                    child: KeyedSubtree(
                      key: ValueKey(_periodMode),
                      child: _buildPeriodFields(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  side: const BorderSide(color: Color(0xFFE8EBF2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Kembali',
                  style: TextStyle(
                    color: AppPalette.ink,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: canApply ? _apply : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.black12,
                  minimumSize: const Size(0, 52),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Terapkan Filter',
                  style: TextStyle(fontWeight: AppFont.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetodeSelector(List<dynamic> metodeList) {
    if (metodeList.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        ),
        child: const Text(
          'Tidak ada data metode pembayaran',
          style: TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w700,
            color: Colors.black26,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _metodePembayaran != null
              ? kPrimary.withValues(alpha: 0.3)
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: DropdownButtonFormField<String>(
        value: _metodePembayaran,
        isExpanded: true,
        hint: const Text(
          'Semua Metode',
          style: TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w700,
            color: Colors.black87,
          ),
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        ),
        icon: const Padding(
          padding: EdgeInsets.only(right: 16),
          child: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: Colors.black26,
          ),
        ),
        dropdownColor: Colors.white,
        borderRadius: BorderRadius.circular(16),
        items: [
          const DropdownMenuItem(
            value: null,
            child: Text(
              'Semua Metode',
              style: TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w700,
                color: Colors.black87,
              ),
            ),
          ),
          ...metodeList.map(
            (m) => DropdownMenuItem(
              value: m.nama,
              child: Text(
                m.nama,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
        ],
        onChanged: (val) => setState(() => _metodePembayaran = val),
      ),
    );
  }

  Widget _buildPeriodToggle() {
    return Container(
      height: 54,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double segmentWidth = constraints.maxWidth / 4;
          int activeIndex = 0;
          if (_periodMode == 'Bulanan') activeIndex = 1;
          if (_periodMode == 'Tahunan') activeIndex = 2;
          if (_periodMode == 'Custom') activeIndex = 3;

          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: activeIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  _toggleLabel('Minggu Ini', activeIndex == 0),
                  _toggleLabel('Bulanan', activeIndex == 1),
                  _toggleLabel('Tahunan', activeIndex == 2),
                  _toggleLabel('Custom', activeIndex == 3),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _toggleLabel(String label, bool isActive) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _periodMode = label),
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 12,
              fontWeight: AppFont.w900,
              color: isActive ? kPrimary : const Color(0xFF999999),
            ),
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }

  Widget _buildBulananPicker() {
    final years = List.generate(3, (i) => DateTime.now().year - i);
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<int>(
            value: _bulan,
            isExpanded: true,
            decoration: _dropdownDecoration(),
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(16),
            items: List.generate(
              12,
              (i) => DropdownMenuItem(
                value: i + 1,
                child: Text(
                  _namaBulan[i],
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
            onChanged: (val) => setState(() => _bulan = val ?? _bulan),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: DropdownButtonFormField<int>(
            value: _tahun,
            isExpanded: true,
            decoration: _dropdownDecoration(),
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(16),
            items: years
                .map(
                  (y) => DropdownMenuItem(
                    value: y,
                    child: Text(
                      '$y',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _tahun = val ?? _tahun),
          ),
        ),
      ],
    );
  }

  Widget _buildTahunanPicker() {
    final years = List.generate(3, (i) => DateTime.now().year - i);
    return DropdownButtonFormField<int>(
      value: _tahun,
      isExpanded: true,
      decoration: _dropdownDecoration(),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(16),
      items: years
          .map(
            (y) => DropdownMenuItem(
              value: y,
              child: Text(
                '$y',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                  color: Colors.black87,
                ),
              ),
            ),
          )
          .toList(),
      onChanged: (val) => setState(() => _tahun = val ?? _tahun),
    );
  }

  Widget _buildPeriodFields() {
    Widget? selector;
    if (_periodMode == 'Bulanan') {
      selector = _buildBulananPicker();
    } else if (_periodMode == 'Tahunan') {
      selector = _buildTahunanPicker();
    }

    return Column(
      children: [
        if (selector != null) ...[selector, const SizedBox(height: 12)],
        _buildDateRangePicker(),
      ],
    );
  }

  Widget _buildDateRangePicker() {
    final range = _activeRange;
    return Row(
      children: [
        Expanded(
          child: _dateField(
            label: 'Tanggal Mulai',
            value: range.start,
            onTap: () async {
              setState(() => _periodMode = 'Custom');
              final picked = await _showStyledDatePicker(_tanggalMulai);
              if (picked == null) return;
              setState(() {
                _tanggalMulai = picked;
                if (_tanggalSelesai != null &&
                    _tanggalSelesai!.isBefore(picked)) {
                  _tanggalSelesai = picked;
                }
              });
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _dateField(
            label: 'Tanggal Selesai',
            value: range.end,
            onTap: () async {
              setState(() => _periodMode = 'Custom');
              final picked = await _showStyledDatePicker(
                _tanggalSelesai,
                initialDate: _tanggalMulai,
              );
              if (picked == null) return;
              setState(() {
                _tanggalSelesai = picked;
                if (_tanggalMulai != null && _tanggalMulai!.isAfter(picked)) {
                  _tanggalMulai = picked;
                }
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _dateField({
    required String label,
    required DateTime? value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value != null
                ? kPrimary.withValues(alpha: 0.3)
                : Colors.black.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_rounded, size: 18, color: kPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF9B8E88),
                    ),
                  ),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value != null
                          ? _dateFormat.format(value)
                          : 'Pilih tanggal',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w800,
                        color: value != null ? Colors.black87 : Colors.black26,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime _clampDate(DateTime date, DateTime firstDate, DateTime lastDate) {
    if (date.isBefore(firstDate)) return firstDate;
    if (date.isAfter(lastDate)) return lastDate;
    return date;
  }

  Future<DateTime?> _showStyledDatePicker(
    DateTime? initial, {
    DateTime? initialDate,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(now.year - 2, 1, 1);
    final requestedInitial = initial ?? initialDate ?? today;

    return await showDatePicker(
      context: context,
      initialDate: _clampDate(requestedInitial, firstDate, today),
      firstDate: firstDate,
      lastDate: today,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: kPrimary,
            onPrimary: Colors.white,
            onSurface: Colors.black87,
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: kPrimary),
          ),
        ),
        child: child!,
      ),
    );
  }

  InputDecoration _dropdownDecoration() {
    return InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      filled: true,
      fillColor: Colors.white,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: kPrimary, width: 1.5),
      ),
    );
  }
}
