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

  // Pendapatan Bersih hijau, Pendapatan Kotor kuning (sesuai permintaan).
  static const _incomeColor = Color(0xFFF59E0B);
  static const _salesColor = Color(0xFF3B82F6);
  static const _profitColor = Color(0xFF16A34A);
  static const _expenseColor = AppPalette.danger;

  @override
  Widget build(BuildContext context) {
    final income = data.fold<double>(0, (sum, d) => sum + d.income);
    final expense = data.fold<double>(0, (sum, d) => sum + d.expense);
    final sales = data.fold<double>(0, (sum, d) => sum + d.omset);
    final net = income - expense;
    final entries = <_Entry>[
      // Nilai bersih tetap bertanda (bisa minus) agar sama dengan kartu utama.
      _Entry('Pendapatan Bersih', net, net < 0 ? _expenseColor : _profitColor),
      _Entry('Pendapatan Kotor', income, _incomeColor),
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
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 1,
          mainAxisSpacing: 8,
          crossAxisSpacing: 0,
          childAspectRatio: 6.2,
          children: [
            for (final e in entries)
              _DonutLegend(
                color: e.color,
                label: e.label,
                amount: e.value < 0
                    ? '-${currency.format(e.value.abs())}'
                    : currency.format(e.value),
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
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                percent,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              amount,
              maxLines: 1,
              style: const TextStyle(
                color: AppPalette.muted,
                fontSize: 11,
                height: 1.2,
                fontWeight: AppFont.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
