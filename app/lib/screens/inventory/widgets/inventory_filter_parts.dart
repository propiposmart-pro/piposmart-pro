import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Rentang tanggal filter inventory (null = tanpa batas).
class InventoryDateRange {
  const InventoryDateRange({this.start, this.end, this.quick});
  final DateTime? start;
  final DateTime? end;

  /// 'today' | 'week' | 'month' bila dipilih lewat Pilihan Cepat.
  final String? quick;

  bool get isEmpty => start == null && end == null;

  static InventoryDateRange fromQuick(String quick) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = switch (quick) {
      'week' => today.subtract(Duration(days: today.weekday - 1)),
      'month' => DateTime(now.year, now.month),
      _ => today,
    };
    return InventoryDateRange(start: start, end: today, quick: quick);
  }

  bool contains(DateTime? value) {
    if (value == null) return isEmpty;
    final day = DateTime(value.year, value.month, value.day);
    if (start != null && day.isBefore(start!)) return false;
    if (end != null && day.isAfter(end!)) return false;
    return true;
  }
}

Widget inventoryFilterLabel(String text) => Padding(
  padding: const EdgeInsets.only(top: 14, bottom: 8),
  child: Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: AppFont.w700,
      color: Color(0xFF1F2933),
    ),
  ),
);

/// Pilihan Cepat + Pilih Rentang Tanggal.
class InventoryDateRangeFields extends StatelessWidget {
  const InventoryDateRangeFields({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final InventoryDateRange value;
  final ValueChanged<InventoryDateRange> onChanged;

  static const _quick = [
    ('today', 'Hari ini'),
    ('week', 'Minggu ini'),
    ('month', 'Bulan ini'),
  ];

  Future<void> _pick(BuildContext context, bool isStart) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      builder: inventoryPickerTheme,
      initialDate: (isStart ? value.start : value.end) ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked == null) return;
    var start = isStart ? picked : value.start;
    var end = isStart ? value.end : picked;
    if (start != null && end != null && end.isBefore(start)) {
      final tmp = start;
      start = end;
      end = tmp;
    }
    onChanged(InventoryDateRange(start: start, end: end));
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy');
    Widget dateBox(String label, DateTime? date, bool isStart) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: AppPalette.muted),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _pick(context, isStart),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD5DAE0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    size: 17,
                    color: AppPalette.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    date == null ? 'dd/mm/yyyy' : fmt.format(date),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: date == null
                          ? const Color(0xFFADB5BD)
                          : const Color(0xFF1F2933),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        inventoryFilterLabel('Pilihan Cepat'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in _quick)
              _QuickChip(
                label: q.$2,
                selected: value.quick == q.$1,
                onTap: () => onChanged(
                  value.quick == q.$1
                      ? const InventoryDateRange()
                      : InventoryDateRange.fromQuick(q.$1),
                ),
              ),
          ],
        ),
        inventoryFilterLabel('Pilih Rentang Tanggal'),
        Row(
          children: [
            dateBox('Tanggal Mulai', value.start, true),
            const SizedBox(width: 10),
            dateBox('Tanggal Akhir', value.end, false),
          ],
        ),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: Container(
      width: 96,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFE3E6) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? AppPalette.primary : const Color(0xFFD5DAE0),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? AppFont.w700 : AppFont.w500,
          color: selected ? AppPalette.primary : const Color(0xFF1F2933),
        ),
      ),
    ),
  );
}

/// Tombol bawah filter: Reset (atau Batal bila belum ada filter) + Terapkan.
Widget inventoryFilterActions({
  required bool hasFilter,
  required VoidCallback onReset,
  required VoidCallback onApply,
}) => Padding(
  padding: const EdgeInsets.only(top: 18),
  child: Row(
    children: [
      Expanded(
        child: OutlinedButton(
          onPressed: onReset,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            foregroundColor: const Color(0xFF1F2933),
            side: const BorderSide(color: Color(0xFFD5DAE0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(hasFilter ? 'Reset' : 'Batal'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: FilledButton(
          onPressed: onApply,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            backgroundColor: AppPalette.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text(
            'Terapkan Filter',
            style: TextStyle(fontWeight: AppFont.w700),
          ),
        ),
      ),
    ],
  ),
);

/// Tema date/time picker inventory: header merah, isi putih (sesuai desain).
Widget inventoryPickerTheme(BuildContext context, Widget? child) {
  final base = Theme.of(context);
  return Theme(
    data: base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: const Color(0xFFB80000),
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: const Color(0xFF1F2933),
      ),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: const Color(0xFFB80000),
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        todayBorder: const BorderSide(color: Color(0xFFB80000)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: const Color(0xFFB80000)),
      ),
      timePickerTheme: const TimePickerThemeData(
        backgroundColor: Colors.white,
        dialBackgroundColor: Color(0xFFEDEDED),
        dayPeriodColor: Color(0xFFFFE3E6),
        dialHandColor: Color(0xFFB80000),
        hourMinuteColor: Color(0xFFB80000),
        hourMinuteTextColor: Colors.white,
      ),
    ),
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}
