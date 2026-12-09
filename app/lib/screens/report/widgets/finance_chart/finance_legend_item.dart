import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/data/models/report_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/trend_label.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_summary_chart_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_chart_series.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/business_trend_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_metric_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_profit_highlight.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_combined_chart.dart';

class FinanceLegendItem extends StatelessWidget {
  final String label;
  final Color color;
  final bool isBold;
  final bool isDashed;
  final bool isSelected;
  final VoidCallback? onTap;

  const FinanceLegendItem({
    required this.label,
    required this.color,
    this.isBold = false,
    this.isDashed = false,
    this.isSelected = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: isBold ? 0.1 : 0.07)
              : const Color(0xFFF8F9FB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? color.withValues(alpha: 0.28)
                : const Color(0xFFE7EAF0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isDashed)
              Row(
                children: List.generate(
                  3,
                  (i) => Container(
                    width: 4,
                    height: 2,
                    margin: const EdgeInsets.only(right: 2),
                    color: isSelected ? color : AppPalette.muted,
                  ),
                ),
              )
            else
              Container(
                width: isBold ? 14 : 10,
                height: isBold ? 4 : 2,
                decoration: BoxDecoration(
                  color: isSelected ? color : AppPalette.muted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isBold ? AppFont.w800 : AppFont.w600,
                color: isSelected
                    ? (isBold ? Colors.black87 : const Color(0xFF686F7D))
                    : AppPalette.muted,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(
                isSelected ? Icons.check_circle : Icons.add_circle_outline,
                size: 13,
                color: isSelected ? color : AppPalette.muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
