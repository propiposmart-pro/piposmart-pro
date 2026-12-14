import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Hasil filter: urutan (indeks di [loyaltySortOptions]) dan jenis kelamin
/// (`null` = semua, `L`, atau `P`).
class LoyaltyFilter {
  final int sortIndex;
  final String? gender;
  const LoyaltyFilter(this.sortIndex, this.gender);
}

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

/// Bottom sheet filter Loyalitas: urutan dan jenis kelamin.
class LoyaltyFilterSheet extends StatefulWidget {
  final int sortIndex;
  final String? gender;

  const LoyaltyFilterSheet({
    super.key,
    required this.sortIndex,
    required this.gender,
  });

  @override
  State<LoyaltyFilterSheet> createState() => _LoyaltyFilterSheetState();
}

class _LoyaltyFilterSheetState extends State<LoyaltyFilterSheet> {
  late int _sort = widget.sortIndex;
  late String? _gender = widget.gender;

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
                    onPressed: () => setState(() {
                      _sort = 0;
                      _gender = null;
                    }),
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
                  onPressed: () =>
                      Navigator.pop(context, LoyaltyFilter(_sort, _gender)),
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
