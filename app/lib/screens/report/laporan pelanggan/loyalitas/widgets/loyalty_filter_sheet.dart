import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Hasil filter: periode, urutan (indeks di [loyaltySortOptions]) dan jenis
/// kelamin (`null` = semua, `L`, atau `P`).
class LoyaltyFilter {
  final int rangeIndex;
  final DateTime startDate;
  final DateTime endDate;
  final int sortIndex;
  final String? gender;
  const LoyaltyFilter({
    required this.rangeIndex,
    required this.startDate,
    required this.endDate,
    required this.sortIndex,
    required this.gender,
  });
}

/// Indeks periode kustom (rentang tanggal dipilih manual).
const int loyaltyCustomRangeIndex = 3;

const List<String> loyaltyRangeOptions = [
  'Minggu Ini',
  'Bulan Ini',
  'Tahun Ini',
  'Kustom',
];

const List<String> loyaltySortOptions = [
  'Nominal Tertinggi',
  'Nominal Terendah',
  'Transaksi Tertinggi',
  'Transaksi Terendah',
];

const List<(String?, String)> _genderOptions = [
  (null, 'Semua'),
  ('L', 'Laki-laki'),
  ('P', 'Perempuan'),
];

/// Hitung rentang tanggal untuk preset (0 = minggu ini, 1 = bulan ini,
/// 2 = tahun ini).
(DateTime, DateTime) loyaltyPresetRange(int index) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (index) {
    case 0:
      return (today.subtract(const Duration(days: 6)), today);
    case 2:
      return (DateTime(now.year, 1, 1), DateTime(now.year, 12, 31));
    default:
      return (
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 0),
      );
  }
}

/// Bottom sheet filter Loyalitas: periode, urutan dan jenis kelamin.
class LoyaltyFilterSheet extends StatefulWidget {
  final int rangeIndex;
  final DateTime startDate;
  final DateTime endDate;
  final int sortIndex;
  final String? gender;

  const LoyaltyFilterSheet({
    super.key,
    required this.rangeIndex,
    required this.startDate,
    required this.endDate,
    required this.sortIndex,
    required this.gender,
  });

  @override
  State<LoyaltyFilterSheet> createState() => _LoyaltyFilterSheetState();
}

class _LoyaltyFilterSheetState extends State<LoyaltyFilterSheet> {
  late int _range = widget.rangeIndex;
  late DateTime _start = widget.startDate;
  late DateTime _end = widget.endDate;
  late int _sort = widget.sortIndex;
  late String? _gender = widget.gender;

  void _selectPreset(int index) {
    final (start, end) = loyaltyPresetRange(index);
    setState(() {
      _range = index;
      _start = start;
      _end = end;
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _range = loyaltyCustomRangeIndex;
      _start = picked.start;
      _end = picked.end;
    });
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppPalette.primary : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppPalette.primary : const Color(0xFFE8EBF2),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: AppFont.w700,
            color: selected ? Colors.white : AppPalette.ink,
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: AppFont.w700,
      color: AppPalette.muted,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM yyyy', 'id_ID');
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF6F7FB),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Loyalitas',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _selectPreset(1);
                      setState(() {
                        _sort = 0;
                        _gender = null;
                      });
                    },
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
              const SizedBox(height: 14),
              _sectionTitle('Periode'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < loyaltyRangeOptions.length - 1; i++)
                    _chip(
                      label: loyaltyRangeOptions[i],
                      selected: _range == i,
                      onTap: () => _selectPreset(i),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _pickCustomRange,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _range == loyaltyCustomRangeIndex
                          ? AppPalette.primary
                          : const Color(0xFFE8EBF2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.date_range_rounded,
                        size: 18,
                        color: _range == loyaltyCustomRangeIndex
                            ? AppPalette.primary
                            : AppPalette.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${fmt.format(_start)} – ${fmt.format(_end)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w600,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      const Text(
                        'Ubah',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w800,
                          color: AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _sectionTitle('Urutkan berdasarkan'),
              const SizedBox(height: 8),
              // Grid 2 kolom: opsi tersusun rapi (baris 1: Nominal, baris 2: Transaksi).
              for (var row = 0; row < loyaltySortOptions.length; row += 2) ...[
                if (row > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    for (
                      var i = row;
                      i < row + 2 && i < loyaltySortOptions.length;
                      i++
                    ) ...[
                      if (i > row) const SizedBox(width: 8),
                      Expanded(
                        child: _chip(
                          label: loyaltySortOptions[i],
                          selected: _sort == i,
                          onTap: () => setState(() => _sort = i),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 18),
              _sectionTitle('Jenis kelamin'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in _genderOptions)
                    _chip(
                      label: g.$2,
                      selected: _gender == g.$1,
                      onTap: () => setState(() => _gender = g.$1),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(
                    context,
                    LoyaltyFilter(
                      rangeIndex: _range,
                      startDate: _start,
                      endDate: _end,
                      sortIndex: _sort,
                      gender: _gender,
                    ),
                  ),
                  child: const Text(
                    'Terapkan',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
