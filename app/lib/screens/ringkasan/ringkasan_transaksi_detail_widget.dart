import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/ringkasan_model.dart';

class RingkasanTransaksiDetailWidget extends StatelessWidget {
  final RingkasanTransaksi transaksi;

  const RingkasanTransaksiDetailWidget({super.key, required this.transaksi});

  String _count(int value) => '$value Transaksi';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _section('Info Transaksi', [
          _row('Transaksi Reguler', _count(transaksi.reguler)),
          _row('Transaksi Lunas Dibatalkan', _count(transaksi.lunasDibatalkan)),
          _row('Transaksi Tidak Lunas', _count(transaksi.tidakLunas)),
          _row('Transaksi DP (Down Payment)', _count(transaksi.dp)),
          _row('Transaksi Deposit Satuan', _count(transaksi.depositSatuan)),
          _row('Transaksi Deposit Nominal', _count(transaksi.depositNominal)),
          _row('Total Transaksi', _count(transaksi.total), bold: true),
        ]),
        _section('Deposit', [
          _row(
            'Total Top Up Deposit',
            _count(transaksi.topUpDeposit),
            bold: true,
          ),
        ]),
        _section('Konsumen', [
          _row('TR Konsumen Baru', '${transaksi.konsumenBaru} Konsumen'),
          _row('TR Konsumen Lama', '${transaksi.konsumenLama} Konsumen'),
        ]),
      ],
    );
  }

  Widget _section(String title, List<Widget> rows) => Container(
    width: double.infinity,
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

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppPalette.muted, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 13,
            fontWeight: bold ? AppFont.w800 : AppFont.w600,
          ),
        ),
      ],
    ),
  );
}
