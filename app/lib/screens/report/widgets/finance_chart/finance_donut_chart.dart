import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/report_model.dart';

/// Donut komposisi Pendapatan Bersih, Pendapatan Kotor, Penjualan, dan Pengeluaran.
class FinanceDonutChart extends StatelessWidget {
  final List<ChartDataFinance> data;

  const FinanceDonutChart({super.key, required this.data});

  static const _incomeColor = Color(0xFF16A34A);
  static const _salesColor = Color(0xFF3B82F6);
  static const _profitColor = Color(0xFFF59E0B);
  static const _expenseColor = AppPalette.danger;

  @override
  Widget build(BuildContext context) {
    final income = data.fold<double>(0, (sum, d) => sum + d.income);
    final expense = data.fold<double>(0, (sum, d) => sum + d.expense);
    final sales = data.fold<double>(0, (sum, d) => sum + d.omset);
    final net = income - expense;
    final entries = <_Entry>[
      _Entry('Bersih', net.abs(), _profitColor),
      _Entry('Kotor', income, _incomeColor),
      _Entry('Penjualan', sales, _salesColor),
      _Entry('Pengeluaran', expense, _expenseColor),
    ];
    final total = entries.fold<double>(0, (sum, e) => sum + e.value.abs());
    final currency = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    return Column(
      children: [
        SizedBox(
          width: 160,
          height: 160,
          child: Stack(
            alignment: Alignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeInOutCubicEmphasized,
                builder: (context, t, _) {
                  final sections = total == 0
                      ? [
                          PieChartSectionData(
                            value: 1,
                            color: Colors.grey[200]!,
                            radius: 14,
                            showTitle: false,
                          ),
                        ]
                      : [
                          for (final e in entries)
                            PieChartSectionData(
                              value:
                                  _visibleShare(e.value.abs() / total) * t +
                                  0.0001,
                              color: e.color,
                              radius: 14,
                              showTitle: false,
                            ),
                        ];
                  return PieChart(
                    PieChartData(
                      startDegreeOffset: -90,
                      centerSpaceRadius: 58,
                      sectionsSpace: 2,
                      sections: sections,
                    ),
                  );
                },
              ),
              SizedBox(
                width: 96,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    currency.format(net),
                    style: TextStyle(
                      color: net < 0 ? AppPalette.danger : _incomeColor,
                      fontSize: 14,
                      fontWeight: AppFont.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.9,
          children: [
            for (final e in entries)
              _DonutLegend(
                color: e.color,
                label: e.label,
                amount: currency.format(e.value),
                percent: _percentText(e.value.abs(), total),
              ),
          ],
        ),
      ],
    );
  }
}

class _Entry {
  final String label;
  final double value;
  final Color color;

  const _Entry(this.label, this.value, this.color);
}

double _visibleShare(double share) => share < 0.06 ? 0.06 : share;

String _percentText(double part, double whole) {
  if (whole <= 0) return '0%';
  return '${(part / whole * 100).toStringAsFixed(1)}%';
}

class _DonutLegend extends StatelessWidget {
  final Color color;
  final String label;
  final String amount;
  final String percent;

  const _DonutLegend({
    required this.color,
    required this.label,
    required this.amount,
    required this.percent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 11,
                    fontWeight: AppFont.w700,
                  ),
                ),
                Text(
                  amount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.muted,
                    fontSize: 10,
                    fontWeight: AppFont.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            percent,
            style: const TextStyle(
              color: AppPalette.ink,
              fontSize: 11,
              fontWeight: AppFont.w800,
            ),
          ),
        ],
      ),
    );
  }
}
