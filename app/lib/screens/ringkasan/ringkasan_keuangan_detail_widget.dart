import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/ringkasan_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

class RingkasanKeuanganDetailWidget extends StatelessWidget {
  final RingkasanKeuangan keuangan;
  const RingkasanKeuanganDetailWidget({super.key, required this.keuangan});

  String _money(num value) => CurrencyFormatter.formatToRupiah(value);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _section('Penjualan', [_row('Penjualan', _money(keuangan.penjualan))]),
      _section('Pendapatan', [
        _row('TR Lunas Langsung', _money(keuangan.lunasLangsung)),
        _row('TR Pengambilan/Pelunasan', _money(keuangan.pelunasan)),
        _row('TR DP (Down Payment)', _money(keuangan.dp)),
        _row('TR Top Up Deposit', _money(keuangan.topUpDeposit)),
        _row('Pendapatan Transaksi', _money(keuangan.pendapatanTransaksi)),
        _row(
          'Total Pendapatan Kotor',
          _money(keuangan.pendapatanKotor),
          bold: true,
          color: const Color(0xFF2563EB),
        ),
      ]),
      _section('Piutang Penjualan', [
        _row('TR Belum Lunas', _money(keuangan.piutangBelumLunas)),
        _row('TR Tagihan (Piutang)', _money(keuangan.piutangTagihan)),
        _row(
          'TR Deposit',
          _money(keuangan.piutangDeposit),
          note:
              '*Dibayar dengan saldo deposit; uangnya sudah dihitung saat top up',
        ),
        _row(
          'Pendapatan yang akan didapat',
          _money(keuangan.akanDidapat),
          bold: true,
          color: const Color(0xFFF97316),
        ),
      ]),
      _section('Pengeluaran', [
        _row('Pengeluaran', _money(keuangan.pengeluaran)),
        _row(
          'Pembatalan Transaksi',
          _money(keuangan.pembatalan),
          note: '*Uang yang sudah dibayar pada transaksi yang dibatalkan',
        ),
        _row(
          'Total Pengeluaran',
          _money(keuangan.totalPengeluaran),
          bold: true,
          color: AppPalette.danger,
        ),
        _row(
          'Pendapatan Bersih',
          _money(keuangan.pendapatanBersih),
          bold: true,
          color: const Color(0xFF16A34A),
        ),
      ]),
    ],
  );

  Widget _section(String title, List<Widget> rows) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xFFF1F2F6)),
          rows[i],
        ],
      ],
    ),
  );

  Widget _row(
    String label,
    String value, {
    String? note,
    bool bold = false,
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color ?? AppPalette.muted,
                  fontSize: 13,
                  fontWeight: bold ? AppFont.w800 : AppFont.w400,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: color ?? AppPalette.ink,
                fontSize: 13,
                fontWeight: bold ? AppFont.w800 : AppFont.w600,
              ),
            ),
          ],
        ),
        if (note != null)
          Text(
            note,
            style: const TextStyle(
              fontSize: 10.5,
              fontStyle: FontStyle.italic,
              color: AppPalette.muted,
            ),
          ),
      ],
    ),
  );
}
