import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../data/models/report_model.dart';
import '../../../providers/auth_provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/trend_label.dart';

class SummaryGridSection extends StatelessWidget {
  final SummaryReport? summary;
  final String dateLabel;

  const SummaryGridSection({super.key, this.summary, required this.dateLabel});

  static const _primary = AppPalette.primary;
  static const _ink = Color(0xFF262338);
  static const _muted = Color(0xFF9A96A8);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canReadSummary = auth.canReadDailyReportSummary;
    final currency = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    final totalOrder = summary?.totalTransaksi ?? 0;
    final averageOrder = totalOrder == 0
        ? 0
        : (summary?.totalOmset ?? 0) / totalOrder;
    const salesColor = Color(0xFF2F80ED);
    const incomeColor = Color(0xFF16A34A);
    const expenseColor = Color(0xFFE53935);

    final items = [
      _MetricData(
        title: 'Total Penjualan',
        value: canReadSummary
            ? currency.format(summary?.totalOmset ?? 0)
            : '∗∗∗∗∗∗',
        trend: summary?.omsetTrend ?? 0,
        icon: Icons.payments_rounded,
        accent: salesColor,
        isLocked: !canReadSummary,
      ),
      _MetricData(
        title: 'Pendapatan Kotor',
        value: canReadSummary
            ? currency.format(summary?.totalIncome ?? 0)
            : '∗∗∗∗∗∗',
        trend: summary?.incomeTrend ?? 0,
        icon: Icons.account_balance_wallet_rounded,
        accent: incomeColor,
        isLocked: !canReadSummary,
      ),
      _MetricData(
        title: 'Rata-rata Order',
        value: canReadSummary ? currency.format(averageOrder) : '∗∗∗∗∗∗',
        trend: 0,
        icon: Icons.bar_chart_rounded,
        isLocked: !canReadSummary,
        showTrend: false,
      ),
      _MetricData(
        title: 'Pengeluaran',
        value: canReadSummary
            ? currency.format(summary?.totalExpense ?? 0)
            : '∗∗∗∗∗∗',
        trend: summary?.expenseTrend ?? 0,
        icon: Icons.shopping_cart_rounded,
        accent: expenseColor,
        isLocked: !canReadSummary,
        isNegativeTrendGood: true,
      ),
      _MetricData(
        title: 'Total Transaksi',
        value: canReadSummary ? '${summary?.totalTransaksi ?? 0}' : '∗∗∗',
        trend: summary?.transaksiTrend ?? 0,
        icon: Icons.insert_chart_rounded,
        isLocked: !canReadSummary,
      ),
      _MetricData(
        title: 'Pesanan Selesai',
        value: canReadSummary ? '${summary?.pesananDiambil ?? 0}' : '∗∗∗',
        trend: summary?.pesananTrend ?? 0,
        icon: Icons.task_alt_rounded,
        isLocked: !canReadSummary,
      ),
    ];

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Text(
                'Ringkasan Hari Ini',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: AppFont.w900,
                  letterSpacing: -0.1,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              dateLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: AppFont.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Perubahan dibandingkan periode sebelumnya',
            style: TextStyle(
              color: _muted,
              fontSize: 10.5,
              fontWeight: AppFont.w500,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _BalanceHero(
          profit: canReadSummary ? (summary?.profitLoss ?? 0) : 0,
          profitText: canReadSummary
              ? currency.format(summary?.profitLoss ?? 0)
              : '∗∗∗∗∗∗',
          trend: summary?.profitLossTrend ?? 0,
          isLocked: !canReadSummary,
          income: canReadSummary ? (summary?.totalIncome ?? 0) : 0,
          expense: canReadSummary ? (summary?.totalExpense ?? 0) : 0,
          incomeText: items[1].value,
          expenseText: items[3].value,
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              const idx = [0, 2, 4, 5];
              return _ChipStat(data: items[idx[i]]);
            },
          ),
        ),
        // _buildInfoFooter(),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final _MetricData data;

  const _MetricCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final isPositive = data.trend >= 0;
    final isGoodTrend = data.isNegativeTrendGood ? !isPositive : isPositive;
    final trendColor = isGoodTrend
        ? const Color(0xFF16A34A)
        : SummaryGridSection._primary;
    final trendText = formatTrendLabel(data.trend);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!, width: 1.5),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            bottom: -14,
            child: Icon(
              data.icon,
              size: 58,
              color: data.accent.withValues(alpha: 0.045),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: data.accent.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: data.accent.withValues(alpha: 0.12),
                        width: 1,
                      ),
                    ),
                    child: Icon(data.icon, size: 14, color: data.accent),
                  ),
                  const Spacer(),
                  if (!data.isLocked && data.showTrend)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: trendColor.withValues(alpha: 0.095),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: trendColor.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        trendText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 7.6,
                          color: trendColor,
                          fontWeight: AppFont.w900,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SummaryGridSection._muted,
                  fontSize: 9.2,
                  fontWeight: AppFont.w900,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 5),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.value,
                      maxLines: 1,
                      style: TextStyle(
                        color: data.accent,
                        fontSize: 17.5,
                        fontWeight: AppFont.w900,
                        letterSpacing: 0,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfitSummaryCard extends StatelessWidget {
  final String value;
  final double trend;
  final bool isLocked;
  final bool isNegative;
  final bool isZero;

  const _ProfitSummaryCard({
    required this.value,
    required this.trend,
    required this.isLocked,
    required this.isNegative,
    required this.isZero,
  });

  @override
  Widget build(BuildContext context) {
    final valueColor = isNegative
        ? AppPalette.danger
        : isZero
        ? SummaryGridSection._muted
        : const Color(0xFF16A34A);
    final trendColor = trend < 0
        ? AppPalette.danger
        : trend > 0
        ? const Color(0xFF16A34A)
        : SummaryGridSection._muted;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!, width: 1.5),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: valueColor.withValues(alpha: 0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.auto_graph_rounded, color: valueColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pendapatan Bersih',
                  style: TextStyle(
                    color: SummaryGridSection._muted,
                    fontSize: 10,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 20,
                    fontWeight: AppFont.w900,
                  ),
                ),
              ],
            ),
          ),
          if (!isLocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: trendColor.withValues(alpha: 0.095),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: trendColor.withValues(alpha: 0.08)),
              ),
              child: Text(
                formatTrendLabel(trend, decimalDigits: 0),
                style: TextStyle(
                  color: trendColor,
                  fontSize: 9,
                  fontWeight: AppFont.w900,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricData {
  final String title;
  final String value;
  final double trend;
  final IconData icon;
  final bool isLocked;
  final bool isNegativeTrendGood;
  final bool showTrend;
  final Color accent;

  const _MetricData({
    required this.title,
    required this.value,
    required this.trend,
    required this.icon,
    this.isLocked = false,
    this.isNegativeTrendGood = false,
    this.showTrend = true,
    this.accent = SummaryGridSection._primary,
  });
}

String _trendText(_MetricData d) => formatTrendLabel(d.trend, decimalDigits: 0);

Color _trendColor(_MetricData d) {
  if (d.trend == 0) return SummaryGridSection._muted;
  final good = d.isNegativeTrendGood ? d.trend < 0 : d.trend > 0;
  return good ? const Color(0xFF16A34A) : AppPalette.danger;
}

class _MiniStat extends StatelessWidget {
  final _MetricData data;

  const _MiniStat({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[200]!, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.title,
            style: const TextStyle(
              color: SummaryGridSection._muted,
              fontSize: 11,
              fontWeight: AppFont.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: data.accent,
              fontSize: 16,
              fontWeight: AppFont.w900,
            ),
          ),
          if (data.showTrend && !data.isLocked) ...[
            const SizedBox(height: 6),
            Text(
              _trendText(data),
              style: TextStyle(
                color: _trendColor(data),
                fontSize: 10,
                fontWeight: AppFont.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ListStat extends StatelessWidget {
  final _MetricData data;

  const _ListStat({required this.data});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              data.title,
              style: const TextStyle(
                color: SummaryGridSection._ink,
                fontSize: 13,
                fontWeight: AppFont.w700,
              ),
            ),
          ),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: data.accent,
              fontSize: 14,
              fontWeight: AppFont.w900,
            ),
          ),
          if (data.showTrend && !data.isLocked) ...[
            const SizedBox(width: 8),
            Text(
              _trendText(data),
              style: TextStyle(
                color: _trendColor(data),
                fontSize: 10,
                fontWeight: AppFont.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BalanceHero extends StatelessWidget {
  final double profit;
  final String profitText;
  final double trend;
  final bool isLocked;
  final double income;
  final double expense;
  final String incomeText;
  final String expenseText;

  const _BalanceHero({
    required this.profit,
    required this.profitText,
    required this.trend,
    required this.isLocked,
    required this.income,
    required this.expense,
    required this.incomeText,
    required this.expenseText,
  });

  @override
  Widget build(BuildContext context) {
    final total = income + expense;
    final incomeShare = total == 0 ? 0.5 : income / total;
    final negative = profit < 0;
    final valueColor = negative ? AppPalette.danger : const Color(0xFF16A34A);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey[200]!, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pendapatan Bersih',
                  style: TextStyle(
                    color: SummaryGridSection._muted,
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              if (!isLocked) ...[
                Text(
                  formatTrendLabel(trend),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w800,
                    color: trend < 0
                        ? AppPalette.danger
                        : trend > 0
                        ? const Color(0xFF16A34A)
                        : SummaryGridSection._muted,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  trend < 0
                      ? Icons.trending_down_rounded
                      : Icons.trending_up_rounded,
                  size: 22,
                  color: trend < 0
                      ? AppPalette.danger
                      : const Color(0xFF16A34A),
                ),
              ],
            ],
          ),
          if (!isLocked)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text(
                'dibandingkan kemarin',
                style: TextStyle(
                  color: SummaryGridSection._muted,
                  fontSize: 11,
                  fontWeight: AppFont.w500,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            profitText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 26,
              fontWeight: AppFont.w900,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 10,
              width: double.infinity,
              color: AppPalette.danger,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: incomeShare.clamp(0.0, 1.0),
                child: Container(height: 10, color: const Color(0xFF16A34A)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Legend(
                color: const Color(0xFF16A34A),
                label: 'Pendapatan Kotor',
                value: incomeText,
              ),
              const Spacer(),
              _Legend(
                color: AppPalette.danger,
                label: 'Pengeluaran',
                value: expenseText,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: SummaryGridSection._muted,
                fontSize: 11,
                fontWeight: AppFont.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SummaryGridSection._ink,
            fontSize: 13,
            fontWeight: AppFont.w800,
          ),
        ),
      ],
    );
  }
}

class _ChipStat extends StatelessWidget {
  final _MetricData data;

  const _ChipStat({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 120,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[200]!, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -12,
              child: IgnorePointer(
                child: Icon(
                  data.icon,
                  size: 72,
                  color: data.accent.withValues(alpha: 0.08),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 6, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.title,
                      maxLines: 1,
                      style: const TextStyle(
                        color: SummaryGridSection._muted,
                        fontSize: 12,
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    data.value,
                    maxLines: 1,
                    style: TextStyle(
                      color: data.accent,
                      fontSize: 18,
                      height: 1.3,
                      fontWeight: AppFont.w900,
                    ),
                  ),
                ],
              ),
            ),
            if (data.showTrend && !data.isLocked)
              Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  data.trend >= 0
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  size: 18,
                  color: _trendColor(data),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
