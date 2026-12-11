import 'dart:typed_data';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_data.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_ring_painter.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_ring_card.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_mini_tile.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero_trend.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_row.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_section.dart';

class KeuntunganFilterSheet extends StatefulWidget {
  final KeuntunganPeriode periode;
  final DateTime start;
  final DateTime end;
  const KeuntunganFilterSheet({
    required this.periode,
    required this.start,
    required this.end,
  });

  @override
  State<KeuntunganFilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<KeuntunganFilterSheet> {
  late KeuntunganPeriode _p = widget.periode;
  late DateTime _s = widget.start;
  late DateTime _e = widget.end;

  Future<void> _pick(bool start) async {
    final r = await showDatePicker(
      context: context,
      initialDate: start ? _s : _e,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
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
      _p = KeuntunganPeriode.kustom;
      if (start) {
        _s = r;
        if (_e.isBefore(_s)) _e = _s;
      } else {
        _e = r;
        if (_s.isAfter(_e)) _s = _e;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const labels = {
      KeuntunganPeriode.harian: 'Harian',
      KeuntunganPeriode.mingguan: 'Mingguan',
      KeuntunganPeriode.bulanan: 'Bulanan',
    };
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E3EA),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Filter Laporan',
              style: TextStyle(fontSize: 17, fontWeight: AppFont.w800),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final e in labels.entries) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _p = e.key;
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        _e = today;
                        _s = switch (e.key) {
                          KeuntunganPeriode.harian => today,
                          KeuntunganPeriode.mingguan => today.subtract(
                            Duration(days: today.weekday - 1),
                          ),
                          _ => DateTime(today.year, today.month, 1),
                        };
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _p == e.key
                              ? AppPalette.primary
                              : AppPalette.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            fontWeight: AppFont.w700,
                            color: _p == e.key
                                ? Colors.white
                                : AppPalette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (e.key != KeuntunganPeriode.bulanan)
                    const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _dateBox('Tanggal Mulai', _s, () => _pick(true)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateBox('Tanggal Akhir', _e, () => _pick(false)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.primary,
                      side: const BorderSide(color: AppPalette.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      final now = DateTime.now();
                      Navigator.pop(context, (
                        KeuntunganPeriode.bulanan,
                        DateTime(now.year, now.month, 1),
                        now,
                      ));
                    },
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, (_p, _s, _e)),
                    child: const Text('Terapkan Filter'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateBox(String label, DateTime d, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppPalette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFEDEFF3)),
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
                    keuntunganDmy.format(d),
                    style: const TextStyle(
                      fontWeight: AppFont.w700,
                      fontSize: 13,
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
  }
}
