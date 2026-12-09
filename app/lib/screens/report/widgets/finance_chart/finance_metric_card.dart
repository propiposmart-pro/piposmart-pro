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
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_profit_highlight.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_combined_chart.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_legend_item.dart';

class FinanceMetricCard extends StatelessWidget {
  final String label;
  final double value;
  final double trend;
  final Color color;
  final IconData icon;
  final bool isNegativeTrendGood;

  const FinanceMetricCard({
    required this.label,
    required this.value,
    required this.trend,
    required this.color,
    required this.icon,
    this.isNegativeTrendGood = false,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = trend >= 0;
    final bool isGoodTrend = isNegativeTrendGood ? !isPositive : isPositive;
    final bool isNegativeValue = value < 0;
    final Color effectiveColor = isNegativeValue
        ? FinanceChartCard.colorExpense
        : color;

    return Container(
      constraints: const BoxConstraints(minHeight: 124),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.1),
          width: 1.5,
        ),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: effectiveColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: effectiveColor),
              ),
              if (trend != 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (isGoodTrend ? Colors.green : Colors.red).withValues(
                      alpha: 0.1,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    formatTrendLabel(trend, decimalDigits: 0),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: AppFont.w700,
                      color: isGoodTrend ? Colors.green : Colors.red,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.black.withValues(alpha: 0.4),
              fontWeight: AppFont.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            FinanceChartCard.formatCompactMoney(value),
            style: TextStyle(
              fontSize: 16,
              fontWeight: AppFont.w900,
              color: effectiveColor,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }
}
