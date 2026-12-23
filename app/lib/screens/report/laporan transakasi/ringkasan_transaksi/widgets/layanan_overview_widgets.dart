import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

class LayananHeroCard extends StatelessWidget {
  final TransaksiPerLayananHeader header;
  final bool loading;
  final String dateLabel;
  const LayananHeroCard({
    super.key,
    required this.header,
    required this.loading,
    required this.dateLabel,
  });

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: AppFont.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        colors: [AppPalette.primaryDeep, AppPalette.primary],
      ),
    ),
    child: Stack(
      children: [
        // Watermark ikon kategori, rata tengah di sisi kanan kartu.
        Positioned(
          top: 0,
          bottom: 52,
          right: 0,
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Opacity(
                  opacity: 0.16,
                  child: Icon(
                    Icons.category_rounded,
                    size: 80,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.category_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Total Penjualan Layanan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (loading)
              Container(width: 170, height: 32, color: Colors.white24)
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  ReportExportBuilder.formatRupiah(header.totalHarga),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: AppFont.w800,
                    height: 1.1,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(Icons.calendar_month_rounded, dateLabel),
                _chip(
                  Icons.shopping_bag_outlined,
                  '${header.totalPesanan} pesanan',
                ),
                _chip(Icons.layers_rounded, '${header.totalLayanan} layanan'),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class LayananSummaryCard extends StatelessWidget {
  final TransaksiPerLayananHeader header;
  const LayananSummaryCard({super.key, required this.header});
  @override
  Widget build(BuildContext context) {
    final q = header.totalQuantity;
    final rows = <(String, String, IconData, Color)>[
      (
        'Total Layanan',
        '${header.totalLayanan}',
        Icons.category_rounded,
        AppPalette.primary,
      ),
      (
        'Total Pesanan',
        '${header.totalPesanan}',
        Icons.receipt_long_rounded,
        const Color(0xFF3B82F6),
      ),
      if ((q['kg'] ?? 0) > 0)
        (
          'Quantity (Kg)',
          _qtyText(q['kg']),
          Icons.scale_rounded,
          AppPalette.success,
        ),
      if ((q['pcs'] ?? 0) > 0)
        (
          'Quantity (Pcs)',
          _qtyText(q['pcs']),
          Icons.inventory_2_rounded,
          const Color(0xFFFF8A1F),
        ),
      if ((q['m'] ?? 0) > 0)
        (
          'Quantity (m²)',
          _qtyText(q['m']),
          Icons.square_foot_rounded,
          const Color(0xFF8B5CF6),
        ),
      if ((q['koin'] ?? 0) > 0)
        (
          'Quantity (Koin)',
          '${(q['koin'] ?? 0).toInt()}',
          Icons.toll_rounded,
          const Color(0xFFE0A100),
        ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          Column(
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
                      Icons.summarize_rounded,
                      size: 18,
                      color: AppPalette.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Ringkasan Layanan',
                    style: TextStyle(
                      fontWeight: AppFont.w800,
                      fontSize: 15,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFE6E8EF)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: rows[i].$4.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(rows[i].$3, size: 16, color: rows[i].$4),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppPalette.muted,
                            fontWeight: AppFont.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            rows[i].$2,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w800,
                              color: rows[i].$4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Bilangan bulat tampil tanpa desimal; pecahan sampai 4 angka di belakang koma.
String _qtyText(num? value) {
  final v = (value ?? 0).toDouble();
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v
      .toStringAsFixed(4)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '')
      .replaceAll('.', ',');
}
