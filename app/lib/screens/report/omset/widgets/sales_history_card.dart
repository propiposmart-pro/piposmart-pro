import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';

/// Kartu nota pada Riwayat Transaksi laporan penjualan.
class SalesHistoryCard extends StatelessWidget {
  final OmsetDetail item;
  final VoidCallback? onDetail;

  const SalesHistoryCard({super.key, required this.item, this.onDetail});

  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  Future<void> _open(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPesananScreen(transactionId: item.id),
      ),
    );
    onDetail?.call();
  }

  @override
  Widget build(BuildContext context) {
    final paid = item.statusPembayaran.toLowerCase() == 'lunas';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(item.nomorNota, style: _label)),
                    _badge(item.statusOrder.toUpperCase(), AppPalette.info),
                  ],
                ),
                const SizedBox(height: 8),
                _line('TANGGAL TRANSAKSI', item.tanggalMasuk),
                const Divider(height: 20),
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 17,
                      backgroundColor: AppPalette.primarySoft,
                      child: Icon(
                        Icons.person_rounded,
                        size: 20,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.namaPelanggan, style: _bold),
                          if (item.jumlahLayanan > 0)
                            Text(
                              '${item.jumlahLayanan} layanan',
                              style: _label,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            if (!paid && item.dpAmount > 0)
                              _badge('DP', AppPalette.warning),
                            _badge(
                              paid ? 'Lunas' : 'Belum Lunas',
                              paid ? AppPalette.success : AppPalette.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _money.format(item.totalHarga),
                          style: _bold.copyWith(fontSize: 16),
                        ),
                      ],
                    ),
                  ],
                ),
                for (final payment in item.payments) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _badge(payment.metode, AppPalette.info),
                      const Spacer(),
                      Text(_money.format(payment.jumlah), style: _bold),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _line(
                    'TANGGAL BAYAR',
                    payment.tanggal == null
                        ? '-'
                        : DateFormat(
                            'dd/MM/yyyy HH:mm',
                          ).format(payment.tanggal!),
                  ),
                ],
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'LIHAT DETAIL →',
                    style: _bold.copyWith(
                      fontSize: 12,
                      color: AppPalette.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _label = TextStyle(fontSize: 11, color: AppPalette.muted);
  static const _bold = TextStyle(
    fontSize: 13,
    fontWeight: AppFont.w700,
    color: AppPalette.ink,
  );

  Widget _line(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: _label),
      Text(value, style: _label.copyWith(color: AppPalette.ink)),
    ],
  );

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 10, fontWeight: AppFont.w700, color: color),
    ),
  );
}
