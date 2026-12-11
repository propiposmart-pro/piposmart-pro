import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/report/laporan%20transakasi/data_transaksi/widgets/filter_transaksi_page.dart';
import 'layanan_date_tile.dart';

class LayananPeriodFilterSheet extends StatefulWidget {
  final TransaksiFilter initialFilter;

  const LayananPeriodFilterSheet({required this.initialFilter});

  @override
  State<LayananPeriodFilterSheet> createState() =>
      LayananPeriodFilterSheetState();
}

class LayananPeriodFilterSheetState extends State<LayananPeriodFilterSheet> {
  static const Color kPrimary = AppPalette.primary;

  late String _filterBerdasarkan;
  int? _bulan;
  int? _tahun;
  DateTime? _startDate;
  DateTime? _endDate;

  final List<String> _filterOptions = const [
    'Hari Ini',
    'Minggu Ini',
    'Bulanan',
    'Tahunan',
    'Custom',
  ];
  final List<String> _bulanNames = const [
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

  List<int> get _yearOptions {
    final currentYear = DateTime.now().year;
    return List.generate(3, (index) => currentYear - index);
  }

  int _safeYear(int? year) {
    final years = _yearOptions;
    return years.contains(year) ? year! : years.first;
  }

  DateTime _clampDate(DateTime date, DateTime firstDate, DateTime lastDate) {
    if (date.isBefore(firstDate)) return firstDate;
    if (date.isAfter(lastDate)) return lastDate;
    return date;
  }

  @override
  void initState() {
    super.initState();
    _filterBerdasarkan = widget.initialFilter.filterBerdasarkan;
    _bulan = widget.initialFilter.bulan ?? DateTime.now().month;
    _tahun = _safeYear(widget.initialFilter.tahun);
    _startDate = widget.initialFilter.startDate;
    _endDate = widget.initialFilter.endDate;
  }

  bool get _canApply =>
      _filterBerdasarkan != 'Custom' ||
      (_startDate != null && _endDate != null);

  void _reset() {
    setState(() {
      _filterBerdasarkan = 'Hari Ini';
      _bulan = DateTime.now().month;
      _tahun = _safeYear(null);
      _startDate = null;
      _endDate = null;
    });
  }

  void _apply() {
    Navigator.pop(
      context,
      TransaksiFilter(
        filterBerdasarkan: _filterBerdasarkan,
        bulan: _bulan,
        tahun: _tahun,
        startDate: _startDate,
        endDate: _endDate,
      ),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 2, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _clampDate(
        isStart ? (_startDate ?? now) : (_endDate ?? _startDate ?? now),
        isStart ? firstDate : (_startDate ?? firstDate),
        now,
      ),
      firstDate: isStart ? firstDate : (_startDate ?? firstDate),
      lastDate: now,
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = picked;
        }
      } else {
        _endDate = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8D7D1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pilih Periode',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: AppFont.w900,
                              color: Color(0xFF221816),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Atur rentang waktu untuk analisa layanan.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF8D807A),
                              fontWeight: AppFont.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _reset,
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: kPrimary,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildModeSelector(),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _filterBerdasarkan == 'Bulanan'
                      ? _buildBulananPicker()
                      : _filterBerdasarkan == 'Tahunan'
                      ? _buildTahunanPicker()
                      : _buildCustomPicker(),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _canApply ? _apply : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimary,
                      disabledBackgroundColor: const Color(0xFFF2D2CA),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      _filterBerdasarkan == 'Custom' && !_canApply
                          ? 'Lengkapi rentang tanggal'
                          : 'Terapkan Periode',
                      style: const TextStyle(fontWeight: AppFont.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    final activeIndex = _filterOptions
        .indexOf(_filterBerdasarkan)
        .clamp(0, _filterOptions.length - 1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final segmentWidth = (constraints.maxWidth - 8) / _filterOptions.length;

        return Container(
          height: 52,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F2EF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: activeIndex * segmentWidth,
                top: 0,
                width: segmentWidth,
                height: 44,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: _filterOptions.map((option) {
                  final isActive = _filterBerdasarkan == option;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _filterBerdasarkan = option),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: AppFont.w800,
                            color: isActive
                                ? kPrimary
                                : const Color(0xFF7F736E),
                          ),
                          child: Text(option),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBulananPicker() {
    return Row(
      children: [
        Expanded(
          child: _buildDropdown<int>(
            value: _bulan,
            hint: 'Bulan',
            items: List.generate(
              12,
              (i) =>
                  DropdownMenuItem(value: i + 1, child: Text(_bulanNames[i])),
            ),
            onChanged: (val) => setState(() => _bulan = val),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildDropdown<int>(
            value: _tahun,
            hint: 'Tahun',
            items: _yearOptions
                .map(
                  (year) => DropdownMenuItem(
                    value: year,
                    child: Text(year.toString()),
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => _tahun = val),
          ),
        ),
      ],
    );
  }

  Widget _buildTahunanPicker() {
    return _buildDropdown<int>(
      value: _tahun,
      hint: 'Tahun',
      items: _yearOptions
          .map(
            (year) =>
                DropdownMenuItem(value: year, child: Text(year.toString())),
          )
          .toList(),
      onChanged: (val) => setState(() => _tahun = val),
    );
  }

  Widget _buildCustomPicker() {
    return Row(
      children: [
        Expanded(
          child: LayananDateTile(
            label: 'Tanggal Mulai',
            value: _startDate,
            onTap: () => _pickDate(isStart: true),
            onClear: null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: LayananDateTile(
            label: 'Tanggal Selesai',
            value: _endDate,
            onTap: () => _pickDate(isStart: false),
            onClear: null,
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required T? value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFFFFBF8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFF0E3DD)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFF0E3DD)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: kPrimary),
        ),
      ),
    );
  }
}
