import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/trend_label.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_summary_chart_card.dart';

class FinanceProfitHighlight extends StatelessWidget {
  final double value;
  final double trend;

  const FinanceProfitHighlight({required this.value, required this.trend});

  @override
  Widget build(BuildContext context) {
    final isNegative = value < 0;
    final color = isNegative
        ? FinanceChartCard.colorExpense
        : FinanceChartCard.colorProfit;
    final trendIsGood = trend >= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.12),
            color.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.auto_graph_rounded, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Laba Bersih',
                  style: TextStyle(
                    color: AppPalette.muted,
                    fontSize: 11,
                    fontWeight: AppFont.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  FinanceChartCard.formatCompactMoney(value),
                  style: TextStyle(
                    color: color,
                    fontSize: 23,
                    fontWeight: AppFont.w900,
                    letterSpacing: -0.7,
                  ),
                ),
              ],
            ),
          ),
          if (trend != 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: (trendIsGood ? Colors.green : Colors.red).withValues(
                  alpha: 0.1,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                formatTrendLabel(trend, decimalDigits: 0),
                style: TextStyle(
                  color: trendIsGood ? Colors.green : Colors.red,
                  fontSize: 10,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
