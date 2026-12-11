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
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_row.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_section.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_filter_sheet.dart';

class KeuntunganHeroTrend extends StatelessWidget {
  final double pct;
  const KeuntunganHeroTrend({required this.pct});

  @override
  Widget build(BuildContext context) {
    final up = pct >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 15,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '${up ? '+' : ''}${pct.toStringAsFixed(1)}%',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: AppFont.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
