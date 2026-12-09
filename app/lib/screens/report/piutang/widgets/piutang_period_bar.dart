import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'piutang_common.dart';

class PiutangPeriodBar extends StatelessWidget {
  final String periodLabel;

  const PiutangPeriodBar({super.key, this.periodLabel = 'Semua Periode'});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: piutangShadow,
    ),
    child: Row(
      children: [
        const Icon(
          Icons.calendar_month_rounded,
          size: 18,
          color: AppPalette.primary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Periode : ',
                  style: TextStyle(color: AppPalette.muted),
                ),
                TextSpan(
                  text: periodLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 12.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}
