import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/data/models/report_model.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_summary_chart_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_chart_series.dart';

class CombinedChart extends StatefulWidget {
  final List<ChartDataFinance> data;
  final Set<FinanceChartSeries> selectedSeries;

  const CombinedChart({
    super.key,
    required this.data,
    this.selectedSeries = const {
      FinanceChartSeries.profit,
      FinanceChartSeries.income,
      FinanceChartSeries.sales,
      FinanceChartSeries.expense,
    },
  });

  @override
  State<CombinedChart> createState() => _CombinedChartState();
}

class _CombinedChartState extends State<CombinedChart> {
  /// Titik yang sedang menampilkan nominal (tap sekali, tetap tampil).
  int? _tipIndex;

  double _niceInterval(double range) {
    if (range <= 0) return 1;
    final rough = range / 4;
    final magnitude = math
        .pow(10, (math.log(rough) / math.ln10).floor())
        .toDouble();
    final normalized = rough / magnitude;
    final step = normalized <= 1
        ? 1
        : normalized <= 2
        ? 2
        : normalized <= 5
        ? 5
        : 10;
    return step * magnitude;
  }

  List<int> _buildVisibleLabelIndexes() {
    if (widget.data.isEmpty) return const [];
    if (widget.data.length <= 5) {
      return List<int>.generate(widget.data.length, (index) => index);
    }

    final rawIndexes = <int>[
      0,
      (widget.data.length * 0.25).round(),
      (widget.data.length * 0.5).round(),
      (widget.data.length * 0.75).round(),
      widget.data.length - 1,
    ];

    final visibleIndexes = <int>[];
    for (final rawIndex in rawIndexes) {
      final safeIndex = rawIndex.clamp(0, widget.data.length - 1);
      if (!visibleIndexes.contains(safeIndex)) {
        visibleIndexes.add(safeIndex);
      }
    }
    return visibleIndexes;
  }

  @override
  Widget build(BuildContext context) {
    double minY = 0;
    double maxY = 0;
    for (var d in widget.data) {
      final values = <FinanceChartSeries, double>{
        FinanceChartSeries.profit: d.income - d.expense,
        FinanceChartSeries.income: d.income,
        FinanceChartSeries.sales: d.omset,
        FinanceChartSeries.expense: d.expense,
      };
      for (final series in widget.selectedSeries) {
        final value = values[series]!;
        if (value > maxY) maxY = value;
        if (value < minY) minY = value;
      }
    }

    final rawMinY = minY;
    final rawMaxY = maxY == 0 ? 100 : maxY;
    final yInterval = _niceInterval(rawMaxY - rawMinY);
    maxY = (rawMaxY / yInterval).ceil() * yInterval;
    if (maxY == rawMaxY) maxY += yInterval;
    minY = rawMinY < 0 ? (rawMinY / yInterval).floor() * yInterval : 0;
    final periodProfit = widget.data.fold<double>(
      0,
      (total, item) => total + item.income - item.expense,
    );
    // Gaya grafik saham: garis biru di kanvas gelap, merah bila rugi.
    final profitLineColor = periodProfit < 0
        ? FinanceChartCard.colorExpense
        : const Color(0xFF3B82F6);
    final visibleLabelIndexes = _buildVisibleLabelIndexes();
    final activeSeries = FinanceChartSeries.values
        .where(widget.selectedSeries.contains)
        .toList();

    final bars =
        <LineChartBarData>[
              // 1. PROFIT LINE (Primary)
              LineChartBarData(
                spots: widget.data
                    .asMap()
                    .entries
                    .map(
                      (e) => FlSpot(
                        e.key.toDouble(),
                        e.value.income - e.value.expense,
                      ),
                    )
                    .toList(),
                isCurved: false,
                color: profitLineColor,
                barWidth: 2.4,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  // Seperti grafik saham: hanya harga terakhir yang diberi titik.
                  checkToShowDot: (spot, barData) =>
                      spot.x == widget.data.length - 1,
                  getDotPainter: (spot, percent, barData, index) =>
                      FlDotCirclePainter(
                        radius: 4.5,
                        color: profitLineColor,
                        strokeWidth: 2,
                        strokeColor: Colors.white,
                      ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      profitLineColor.withValues(alpha: 0.38),
                      profitLineColor.withValues(alpha: 0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              // 2. INCOME LINE (Secondary)
              LineChartBarData(
                spots: widget.data
                    .asMap()
                    .entries
                    .map((e) => FlSpot(e.key.toDouble(), e.value.income))
                    .toList(),
                isCurved: false,
                color: FinanceChartCard.colorIncome.withValues(alpha: 0.8),
                barWidth: 1.6,
                dotData: const FlDotData(show: false),
              ),
              // 2. OMSET LINE (Secondary)
              LineChartBarData(
                spots: widget.data
                    .asMap()
                    .entries
                    .map((e) => FlSpot(e.key.toDouble(), e.value.omset))
                    .toList(),
                isCurved: false,
                color: FinanceChartCard.colorOmset.withValues(alpha: 0.65),
                barWidth: 2,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      FinanceChartCard.colorOmset.withValues(alpha: 0.12),
                      FinanceChartCard.colorOmset.withValues(alpha: 0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              // 3. EXPENSE LINE (Dashed)
              LineChartBarData(
                spots: widget.data
                    .asMap()
                    .entries
                    .map((e) => FlSpot(e.key.toDouble(), e.value.expense))
                    .toList(),
                isCurved: false,
                color: FinanceChartCard.colorExpense.withValues(alpha: 0.7),
                barWidth: 1.5,
                dotData: const FlDotData(show: false),
              ),
            ]
            .asMap()
            .entries
            .where(
              (entry) => widget.selectedSeries.contains(
                FinanceChartSeries.values[entry.key],
              ),
            )
            .map((entry) => entry.value)
            .toList();

    final tipSpot = _tipIndex == null || bars.isEmpty
        ? null
        : bars.first.spots[_tipIndex!.clamp(0, bars.first.spots.length - 1)];
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B1220),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.fromLTRB(4, 14, 8, 8),
      child: LineChart(
        LineChartData(
          showingTooltipIndicators: tipSpot == null
              ? const []
              : [
                  ShowingTooltipIndicators([
                    LineBarSpot(bars.first, 0, tipSpot),
                  ]),
                ],
          maxY: maxY,
          minY: minY,
          lineTouchData: LineTouchData(
            // Tooltip dikendalikan manual: tap sekali menampilkan nominal dan
            // tetap tampil (tidak perlu tahan jari yang menutupi grafik).
            handleBuiltInTouches: false,
            // Tap tidak perlu tepat di titik: titik terdekat langsung dipilih.
            touchSpotThreshold: 1000,
            touchCallback: (event, response) {
              if (event is FlTapUpEvent) {
                final spots = response?.lineBarSpots;
                final tapped = (spots != null && spots.isNotEmpty)
                    ? spots.first.spotIndex
                    : null;
                HapticFeedback.selectionClick();
                setState(() {
                  _tipIndex = (tapped == null || tapped == _tipIndex)
                      ? null
                      : tapped;
                });
              }
            },
            getTouchedSpotIndicator: (barData, spotIndexes) {
              return spotIndexes.map((index) {
                return TouchedSpotIndicatorData(
                  FlLine(
                    color: Colors.white.withValues(alpha: 0.25),
                    strokeWidth: 1,
                  ),
                  FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: 8,
                          color: Colors.white,
                          strokeWidth: 4,
                          strokeColor: barData.color ?? Colors.green,
                        ),
                  ),
                );
              }).toList();
            },
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1A1A1A),
              tooltipBorderRadius: BorderRadius.circular(16),
              tooltipPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) {
                return spots.map((s) {
                  // Satu tooltip merangkum semua seri yang sedang dipilih.
                  if (s.barIndex != 0) return null;

                  final d = widget.data[s.spotIndex];
                  final fmt = NumberFormat.currency(
                    locale: 'id',
                    symbol: 'Rp',
                    decimalDigits: 0,
                  );
                  final values = <FinanceChartSeries, double>{
                    FinanceChartSeries.profit: d.income - d.expense,
                    FinanceChartSeries.income: d.income,
                    FinanceChartSeries.sales: d.omset,
                    FinanceChartSeries.expense: d.expense,
                  };
                  final labels = <FinanceChartSeries, String>{
                    FinanceChartSeries.profit: 'Pendapatan Bersih',
                    FinanceChartSeries.income: 'Pendapatan Kotor',
                    FinanceChartSeries.sales: 'Penjualan',
                    FinanceChartSeries.expense: 'Pengeluaran',
                  };
                  final colors = <FinanceChartSeries, Color>{
                    FinanceChartSeries.profit: profitLineColor,
                    FinanceChartSeries.income: FinanceChartCard.colorIncome,
                    FinanceChartSeries.sales: FinanceChartCard.colorOmset,
                    FinanceChartSeries.expense: FinanceChartCard.colorExpense,
                  };

                  return LineTooltipItem(
                    "${DateFormat('d MMMM yyyy').format(parseReportDate(d.date) ?? DateTime.now())}\n",
                    const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      fontWeight: AppFont.w500,
                    ),
                    children: activeSeries.asMap().entries.map((entry) {
                      final series = entry.value;
                      final isLast = entry.key == activeSeries.length - 1;
                      return TextSpan(
                        text:
                            '${labels[series]}: ${fmt.format(values[series])}${isLast ? '' : '\n'}',
                        style: TextStyle(
                          color: colors[series],
                          fontWeight: series == FinanceChartSeries.profit
                              ? AppFont.w900
                              : AppFont.w600,
                          fontSize: series == FinanceChartSeries.profit
                              ? 14
                              : 11,
                        ),
                      );
                    }).toList(),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= widget.data.length) {
                    return const SizedBox();
                  }
                  if (!visibleLabelIndexes.contains(idx))
                    return const SizedBox();
                  final date = parseReportDate(widget.data[idx].date);
                  if (date == null) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      DateFormat('d MMM', 'id_ID').format(date),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF8A93A6),
                        fontSize: 10,
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  );
                },
              ),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 52,
                interval: yInterval,
                getTitlesWidget: (value, meta) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    FinanceChartCard.formatCompactMoney(value, prefix: ''),
                    style: const TextStyle(
                      color: Color(0xFF8A93A6),
                      fontWeight: AppFont.w600,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.white.withValues(alpha: 0.06),
              strokeWidth: 0.8,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: bars,
        ),
      ),
    );
  }
}
