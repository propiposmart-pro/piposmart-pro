import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/kategori_color.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

/// Kartu "Distribusi Pengeluaran": donut chart per kategori + legenda.
class DistribusiPengeluaranCard extends StatefulWidget {
  final List<ExpenseByCategory> items;
  final double total;

  const DistribusiPengeluaranCard({
    super.key,
    required this.items,
    required this.total,
  });

  @override
  State<DistribusiPengeluaranCard> createState() =>
      _DistribusiPengeluaranCardState();
}

class _DistribusiPengeluaranCardState extends State<DistribusiPengeluaranCard> {
  static const int _previewCount = 3;

  bool _showAll = false;

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static Color _colorFor(ExpenseByCategory item) => kategoriColor(
    item.kategoriId.isNotEmpty ? item.kategoriId : item.kategoriNama,
  );

  /// Contoh: 7000000 -> "Rp 7jt", 1500000 -> "Rp 1,5jt".
  static String _compactRupiah(double value) {
    String fmt(double x) {
      final s = x.toStringAsFixed(x >= 10 ? 0 : 1);
      return s.endsWith('.0')
          ? s.substring(0, s.length - 2)
          : s.replaceAll('.', ',');
    }

    if (value >= 1e9) return 'Rp ${fmt(value / 1e9)}M';
    if (value >= 1e6) return 'Rp ${fmt(value / 1e6)}jt';
    if (value >= 1e3) return 'Rp ${fmt(value / 1e3)}rb';
    return 'Rp ${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final total = widget.total > 0
        ? widget.total
        : items.fold<double>(0, (sum, e) => sum + e.totalPengeluaran);
    final visible = _showAll ? items : items.take(_previewCount).toList();
    final hasMore = items.length > _previewCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1B2A4A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppPalette.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.donut_large_rounded,
                  size: 18,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Distribusi Pengeluaran',
                style: TextStyle(
                  fontSize: 14.5,
                  color: AppPalette.ink,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 180,
              height: 180,
              child: TweenAnimationBuilder<double>(
                // Donut "menggambar" dirinya dari 0 saat kartu dibuka.
                key: ValueKey(items.length),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeInOutCubicEmphasized,
                builder: (context, t, _) {
                  final sum = items.fold<double>(
                    0,
                    (a, e) => a + e.totalPengeluaran,
                  );
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        duration: Duration.zero,
                        PieChartData(
                          startDegreeOffset: -90,
                          sectionsSpace: 2,
                          centerSpaceRadius: 58,
                          sections: [
                            for (var i = 0; i < items.length; i++)
                              PieChartSectionData(
                                value: items[i].totalPengeluaran * t,
                                color: _colorFor(items[i]),
                                radius: 26,
                                title: '',
                              ),
                            // Sisa lingkaran yang belum tergambar.
                            if (t < 1)
                              PieChartSectionData(
                                value: sum * (1 - t),
                                color: Colors.transparent,
                                radius: 26,
                                title: '',
                              ),
                          ],
                        ),
                      ),
                      Opacity(
                        opacity: Curves.easeIn.transform(t),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _compactRupiah(total * t),
                              style: const TextStyle(
                                fontSize: 15,
                                color: AppPalette.ink,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < visible.length; i++)
            _LegendRow(
              color: _colorFor(visible[i]),
              name: visible[i].kategoriNama.isEmpty
                  ? 'Tanpa kategori'
                  : visible[i].kategoriNama,
              percent: total > 0
                  ? (visible[i].totalPengeluaran / total * 100).round()
                  : 0,
              amount: _currency.format(visible[i].totalPengeluaran),
            ),
          if (hasMore)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                style: TextButton.styleFrom(foregroundColor: AppPalette.ink),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _showAll ? 'Tutup' : 'Lihat Semua',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _showAll
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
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

class _LegendRow extends StatelessWidget {
  final Color color;
  final String name;
  final int percent;
  final String amount;

  const _LegendRow({
    required this.color,
    required this.name,
    required this.percent,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppPalette.ink,
                    fontWeight: AppFont.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                amount,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppPalette.ink,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$percent%',
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (percent / 100).clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeInOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 5,
                backgroundColor: color.withValues(alpha: 0.14),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
