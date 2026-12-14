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
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_filter_sheet.dart';

class KeuntunganSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final List<KeuntunganRow> rows;
  const KeuntunganSection({
    required this.title,
    required this.icon,
    required this.rows,
    required this.color,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: keuntunganCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: AppFont.w800,
                        fontSize: 14.5,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F2F6)),
            InkWell(
              onTap: rows[i].onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        rows[i].label,
                        style: TextStyle(
                          fontSize: 13,
                          color: rows[i].bold
                              ? AppPalette.ink
                              : AppPalette.muted,
                          fontWeight: rows[i].bold
                              ? AppFont.w700
                              : AppFont.w500,
                        ),
                      ),
                    ),
                    Text(
                      rows[i].value,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (rows[i].onTap != null)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
