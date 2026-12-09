import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/ringkasan_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

class RingkasanMetricGridWidget extends StatelessWidget {
  final RingkasanKeuangan? keuangan;
  final bool loading;
  final void Function(BuildContext context, String title, String body) onInfo;
  const RingkasanMetricGridWidget({
    super.key,
    required this.keuangan,
    required this.loading,
    required this.onInfo,
  });

  @override
  Widget build(BuildContext context) {
    final v = keuangan ?? const RingkasanKeuangan();
    Widget tile(String label, double value, Color color, String info) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => onInfo(context, label, info),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (loading)
                  Container(width: 96, height: 16, color: Colors.black12)
                else
                  Text(
                    CurrencyFormatter.formatToRupiah(value),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: AppFont.w800,
                      color: color,
                    ),
                  ),
              ],
            ),
          ),
        );
    return Column(
      children: [
        Row(
          children: [
            tile(
              'Penjualan',
              v.penjualan,
              AppPalette.ink,
              'Total nilai nota yang dibuat pada periode ini.',
            ),
            const SizedBox(width: 10),
            tile(
              'Pengeluaran',
              v.totalPengeluaran,
              AppPalette.primary,
              'Pengeluaran operasional dan pembatalan transaksi.',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(
              'Pendapatan Bersih',
              v.pendapatanBersih,
              AppPalette.success,
              'Pendapatan kotor dikurangi total pengeluaran.',
            ),
            const SizedBox(width: 10),
            tile(
              'Pendapatan Kotor',
              v.pendapatanKotor,
              AppPalette.primary,
              'Pembayaran transaksi ditambah top up deposit.',
            ),
          ],
        ),
      ],
    );
  }
}
