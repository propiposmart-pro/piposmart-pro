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
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_chart_series.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/business_trend_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_metric_card.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_profit_highlight.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_combined_chart.dart';
import 'package:piposmart_pro/screens/report/widgets/finance_chart/finance_legend_item.dart';

class FinanceChartCard extends StatelessWidget {
  final List<ChartDataFinance> data;
  final SummaryReport? summary; // Tambahkan summary untuk quick metrics
  final DateTime selectedMonth;
  final VoidCallback onFilterTap;

  const FinanceChartCard({
    super.key,
    required this.data,
    this.summary,
    required this.selectedMonth,
    required this.onFilterTap,
  });

  static const Color colorOmset = Color(0xFFF2994A);
  static const Color colorExpense = AppPalette.danger;
  static const Color colorProfit = Color(0xFF27AE60);
  static const Color colorIncome = Color(0xFF3B82F6);
  static const Color colorBg = Color(0xFFF8F9FB);

  static String formatCompactMoney(num value, {String prefix = 'Rp'}) {
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    final symbol = prefix.isEmpty ? '' : prefix;

    String formatAmount(double amount, {bool allowDecimal = false}) {
      final hasDecimal = allowDecimal && amount % 1 != 0;
      return NumberFormat.decimalPattern('id_ID').format(
        hasDecimal ? double.parse(amount.toStringAsFixed(1)) : amount.round(),
      );
    }

    if (abs >= 1000000000) {
      final amount = value.abs() / 1000000000;
      return '$sign$symbol${formatAmount(amount, allowDecimal: true)} M';
    }
    if (abs >= 1000000) {
      final amount = value.abs() / 1000000;
      return '$sign$symbol${formatAmount(amount, allowDecimal: true)} jt';
    }
    if (abs >= 1000) {
      final amount = value.abs() / 1000;
      return '$sign$symbol${formatAmount(amount)} rb';
    }
    return '$sign$symbol${NumberFormat.decimalPattern('id_ID').format(abs.round())}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: AppDecorations.card(
        radius: 28,
        shadow: [
          const BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: _buildHeader(),
          ),
          const SizedBox(height: 20),
          if (summary != null) _buildQuickMetrics(),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _buildLegend(),
          ),
          const SizedBox(height: 14),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFD),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFEEF1F5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.show_chart_rounded,
                        size: 18,
                        color: colorProfit,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'Tren Harian',
                        style: TextStyle(
                          color: AppPalette.ink,
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      Spacer(),
                      Text(
                        'Ketuk titik untuk detail',
                        style: TextStyle(
                          color: AppPalette.muted,
                          fontSize: 9.5,
                          fontWeight: AppFont.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 245,
                  child: data.isEmpty
                      ? _buildEmptyState()
                      : CombinedChart(data: data),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Analisa Keuangan",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: Color(0xFF1A1A1A),
                  letterSpacing: -0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                "Performa outlet ${DateFormat('MMMM yyyy', 'id_ID').format(selectedMonth)}",
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.black.withValues(alpha: 0.4),
                  fontWeight: AppFont.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onFilterTap();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: colorExpense,
                ),
                const SizedBox(width: 8),
                Text(
                  DateFormat('MMM yy', 'id_ID').format(selectedMonth),
                  style: const TextStyle(
                    color: colorExpense,
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickMetrics() {
    double avgOrderValue = 0;
    if (summary!.totalTransaksi > 0) {
      avgOrderValue = summary!.totalOmset / summary!.totalTransaksi;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          FinanceProfitHighlight(
            value: summary!.profitLoss,
            trend: summary!.profitLossTrend,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FinanceMetricCard(
                  label: "Total Penjualan",
                  value: summary!.totalOmset,
                  trend: summary!.omsetTrend,
                  color: colorOmset,
                  icon: Icons.payments_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FinanceMetricCard(
                  label: "Pendapatan",
                  value: summary!.totalIncome,
                  trend: summary!.incomeTrend,
                  color: colorIncome,
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FinanceMetricCard(
                  label: "Pengeluaran",
                  value: summary!.totalExpense,
                  trend: summary!.expenseTrend,
                  color: colorExpense,
                  icon: Icons.outbox_rounded,
                  isNegativeTrendGood: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FinanceMetricCard(
                  label: "Rata-rata Order",
                  value: avgOrderValue,
                  trend: 0,
                  color: const Color(0xFF00A6A6),
                  icon: Icons.shopping_basket_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return const SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FinanceLegendItem(
            label: "Laba Bersih",
            color: colorProfit,
            isBold: true,
          ),
          SizedBox(width: 8),
          FinanceLegendItem(label: "Pendapatan", color: colorIncome),
          SizedBox(width: 8),
          FinanceLegendItem(label: "Penjualan", color: colorOmset),
          SizedBox(width: 8),
          FinanceLegendItem(
            label: "Pengeluaran",
            color: colorExpense,
            isDashed: true,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const EmptyStateWidget.laporan(
      icon: Icons.show_chart_rounded,
      title: 'Belum ada data',
      message: 'Belum ada data untuk ditampilkan',
      imageWidth: 140,
    );
  }
}
