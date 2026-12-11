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
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_metric_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_profit_highlight.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_combined_chart.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_legend_item.dart';

class BusinessTrendCard extends StatefulWidget {
  final List<ChartDataFinance> data;
  final bool isLoading;
  final bool isExpanded;
  final String periodLabel;
  final VoidCallback onToggle;
  final VoidCallback onFilterTap;

  const BusinessTrendCard({
    super.key,
    required this.data,
    required this.isLoading,
    required this.isExpanded,
    required this.periodLabel,
    required this.onToggle,
    required this.onFilterTap,
  });

  @override
  State<BusinessTrendCard> createState() => _BusinessTrendCardState();
}

class _BusinessTrendCardState extends State<BusinessTrendCard> {
  final Set<FinanceChartSeries> _selectedSeries = {
    FinanceChartSeries.profit,
    FinanceChartSeries.income,
    FinanceChartSeries.sales,
    FinanceChartSeries.expense,
  };

  void _toggleSeries(FinanceChartSeries series) {
    setState(() {
      if (_selectedSeries.contains(series)) {
        if (_selectedSeries.length > 1) {
          _selectedSeries.remove(series);
        }
      } else {
        _selectedSeries.add(series);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(radius: 16, shadow: AppShadows.cardSoft),
      child: Column(
        children: [
          InkWell(
            onTap: widget.onToggle,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.show_chart_rounded,
                      size: 18,
                      color: AppPalette.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Grafik Perkembangan Bisnis',
                      style: TextStyle(
                        color: AppPalette.ink,
                        fontSize: 12,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: widget.isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: widget.isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: Column(
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Tren Harian',
                        style: TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: widget.onFilterTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 12,
                                color: AppPalette.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                widget.periodLabel,
                                style: const TextStyle(
                                  color: AppPalette.primary,
                                  fontSize: 10,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FinanceLegendItem(
                            label: 'Laba/Rugi Kas',
                            color: FinanceChartCard.colorProfit,
                            isBold: true,
                            isSelected: _selectedSeries.contains(
                              FinanceChartSeries.profit,
                            ),
                            onTap: () =>
                                _toggleSeries(FinanceChartSeries.profit),
                          ),
                          const SizedBox(width: 6),
                          FinanceLegendItem(
                            label: 'Pendapatan',
                            color: FinanceChartCard.colorIncome,
                            isSelected: _selectedSeries.contains(
                              FinanceChartSeries.income,
                            ),
                            onTap: () =>
                                _toggleSeries(FinanceChartSeries.income),
                          ),
                          const SizedBox(width: 6),
                          FinanceLegendItem(
                            label: 'Penjualan',
                            color: FinanceChartCard.colorOmset,
                            isSelected: _selectedSeries.contains(
                              FinanceChartSeries.sales,
                            ),
                            onTap: () =>
                                _toggleSeries(FinanceChartSeries.sales),
                          ),
                          const SizedBox(width: 6),
                          FinanceLegendItem(
                            label: 'Pengeluaran',
                            color: FinanceChartCard.colorExpense,
                            isDashed: true,
                            isSelected: _selectedSeries.contains(
                              FinanceChartSeries.expense,
                            ),
                            onTap: () =>
                                _toggleSeries(FinanceChartSeries.expense),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 245,
                    child: widget.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : widget.data.isEmpty
                        ? const EmptyStateWidget.laporan(
                            icon: Icons.show_chart_rounded,
                            title: 'Belum ada data',
                            message: 'Belum ada aktivitas pada periode ini',
                            imageWidth: 120,
                          )
                        : CombinedChart(
                            data: widget.data,
                            selectedSeries: _selectedSeries,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
