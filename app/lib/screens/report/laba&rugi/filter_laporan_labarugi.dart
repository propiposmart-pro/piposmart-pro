import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LaporanRugiFilter {
  final String? kategori;
  final String filterBerdasarkan;
  final int? bulan;
  final int? tahun;
  final DateTime? startDate;
  final DateTime? endDate;

  const LaporanRugiFilter({
    this.kategori,
    this.filterBerdasarkan = 'Bulanan',
    this.bulan,
    this.tahun,
    this.startDate,
    this.endDate,
  });

  static const Object _sentinel = Object();

  LaporanRugiFilter copyWith({
    Object? kategori = _sentinel,
    String? filterBerdasarkan,
    int? bulan,
    int? tahun,
    Object? startDate = _sentinel,
    Object? endDate = _sentinel,
  }) {
    return LaporanRugiFilter(
      kategori: kategori == _sentinel ? this.kategori : kategori as String?,
      filterBerdasarkan: filterBerdasarkan ?? this.filterBerdasarkan,
      bulan: bulan ?? this.bulan,
      tahun: tahun ?? this.tahun,
      startDate: startDate == _sentinel
          ? this.startDate
          : startDate as DateTime?,
      endDate: endDate == _sentinel ? this.endDate : endDate as DateTime?,
    );
  }

  bool get hasActiveFilter =>
      kategori != null ||
      filterBerdasarkan != 'Bulanan' ||
      startDate != null ||
      endDate != null;
}

/// Halaman filter Laporan Laba & Rugi (layar penuh, gaya sama dengan laporan lain).
class LabaRugiFilterSheet extends StatefulWidget {
  final LaporanRugiFilter initialFilter;

  const LabaRugiFilterSheet({super.key, required this.initialFilter});

  @override
  State<LabaRugiFilterSheet> createState() => _LabaRugiFilterSheetState();
}

class _LabaRugiFilterSheetState extends State<LabaRugiFilterSheet> {
  static const Color _border = Color(0xFFE8EBF2);
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy', 'id_ID');
  static const List<String> _modes = [
    'Hari Ini',
    'Minggu Ini',
    'Bulanan',
    'Tahunan',
    'Custom',
  ];
  static const List<String> _bulanShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  late String _mode = widget.initialFilter.filterBerdasarkan;
  late int _bulan = widget.initialFilter.bulan ?? DateTime.now().month;
  late int _tahun = widget.initialFilter.tahun ?? DateTime.now().year;
  late DateTime _start =
      widget.initialFilter.startDate ??
      DateTime.now().subtract(const Duration(days: 6));
  late DateTime _end = widget.initialFilter.endDate ?? DateTime.now();

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _reset() => setState(() {
    _mode = 'Hari Ini';
    _bulan = DateTime.now().month;
    _tahun = DateTime.now().year;
    _start = _today;
    _end = _today;
  });

  Future<void> _pickDate(bool isStart) async {
    final r = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(
        DateTime.now().year - 2,
        DateTime.now().month,
        DateTime.now().day,
      ),
      lastDate: _today,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppPalette.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (r == null) return;
    setState(() {
      if (isStart) {
        _start = r;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = r;
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  void _apply() {
    DateTime? start;
    DateTime? end;
    if (_mode == 'Bulanan') {
      start = DateTime(_tahun, _bulan, 1);
      end = DateTime(_tahun, _bulan + 1, 0);
    } else if (_mode == 'Tahunan') {
      start = DateTime(_tahun, 1, 1);
      end = DateTime(_tahun, 12, 31);
    } else if (_mode == 'Hari Ini') {
      start = _today;
      end = _today;
    } else if (_mode == 'Minggu Ini') {
      start = _today.subtract(const Duration(days: 6));
      end = _today;
    } else {
      start = _start;
      end = _end;
    }
    Navigator.pop(
      context,
      LaporanRugiFilter(
        filterBerdasarkan: _mode,
        bulan: _mode == 'Bulanan' ? _bulan : null,
        tahun: (_mode == 'Bulanan' || _mode == 'Tahunan') ? _tahun : null,
        startDate: start,
        endDate: end,
      ),
    );
  }

  Widget _card(String title, IconData icon, Widget child) => Container(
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
              child: Icon(icon, size: 16, color: AppPalette.primary),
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

  Widget _pill(String label, bool selected, VoidCallback onTap, {double? w}) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: w,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppPalette.primarySoft : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppPalette.primary : _border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: AppPalette.primary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: AppFont.w700,
                  color: selected
                      ? AppPalette.primary
                      : const Color(0xFF4B5563),
                ),
              ),
            ],
          ),
        ),
      );

  /// Susun pill dalam grid dengan lebar sama rata, tanpa teks terpotong.
  Widget _pillGrid(List<Widget> items, {required int columns}) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final cells = <Widget>[];
      for (var j = i; j < i + columns; j++) {
        if (j > i) cells.add(const SizedBox(width: 8));
        cells.add(
          Expanded(
            child: j < items.length ? items[j] : const SizedBox.shrink(),
          ),
        );
      }
      if (i > 0) rows.add(const SizedBox(height: 8));
      rows.add(Row(children: cells));
    }
    return Column(children: rows);
  }

  Widget _dateBox(String label, DateTime d, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _dateFmt.format(d),
                      style: const TextStyle(
                        fontWeight: AppFont.w700,
                        fontSize: 13,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 15,
                    color: AppPalette.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _yearStepper() => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      IconButton(
        onPressed: _tahun <= DateTime.now().year - 2
            ? null
            : () => setState(() => _tahun--),
        icon: const Icon(Icons.chevron_left_rounded),
        color: AppPalette.primary,
      ),
      Expanded(
        child: Center(
          child: Text(
            '$_tahun',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
      ),
      IconButton(
        onPressed: _tahun <= DateTime.now().year - 2
            ? null
            : () => setState(() => _tahun++),
        icon: const Icon(Icons.chevron_right_rounded),
        color: AppPalette.primary,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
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
          'Filter Laba & Rugi',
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
              style: TextStyle(
                color: AppPalette.primary,
                fontWeight: AppFont.w800,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          children: [
            _card(
              'Periode',
              Icons.date_range_rounded,
              _pillGrid([
                for (final m in _modes)
                  _pill(m, _mode == m, () => setState(() => _mode = m)),
              ], columns: 2),
            ),
            if (_mode == 'Bulanan')
              _card(
                'Bulan & Tahun',
                Icons.calendar_view_month_rounded,
                Column(
                  children: [
                    _yearStepper(),
                    const SizedBox(height: 8),
                    _pillGrid([
                      for (var i = 0; i < 12; i++)
                        _pill(
                          _bulanShort[i],
                          _bulan == i + 1,
                          () => setState(() => _bulan = i + 1),
                        ),
                    ], columns: 4),
                  ],
                ),
              ),
            if (_mode == 'Tahunan')
              _card('Tahun', Icons.calendar_today_rounded, _yearStepper()),
            if (_mode == 'Custom')
              _card(
                'Rentang Tanggal',
                Icons.calendar_month_rounded,
                Row(
                  children: [
                    Expanded(
                      child: _dateBox(
                        'Tanggal Mulai',
                        _start,
                        () => _pickDate(true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dateBox(
                        'Tanggal Akhir',
                        _end,
                        () => _pickDate(false),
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
                  side: const BorderSide(color: _border),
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
                onPressed: _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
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
}
