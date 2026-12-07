import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';

/// Kartu nota Riwayat Transaksi.
///
/// Baris atas: nama pelanggan dan nominal yang sudah dibayar.
/// Chip: jenis pembayaran (DP/Lunas) dan metode pembayaran.
/// Baris tanggal: tanggal bayar dan tanggal transaksi.
/// Footer: nomor transaksi dan total nota, dengan tanda untuk buka detail.
class SalesHistoryCard extends StatelessWidget {
  final OmsetDetail item;
  final VoidCallback? onDetail;

  const SalesHistoryCard({super.key, required this.item, this.onDetail});

  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static const _ink = Color(0xFF111827);
  static const _muted = Color(0xFF6B7280);
  static const _line = Color(0xFFEEF0F3);
  static const _chipBg = Color(0xFFF3F4F6);
  static const _dpBg = Color(0xFFEDE9FE);
  static const _dpFg = Color(0xFF6D28D9);
  static const _lunasBg = Color(0xFFDCFCE7);
  static const _lunasFg = Color(0xFF15803D);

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
    final hasName =
        item.namaPelanggan.isNotEmpty && item.namaPelanggan != 'Tanpa Nama';
    final name = hasName ? item.namaPelanggan : 'Tanpa Nama';

    final paid = item.statusPembayaran.toLowerCase() == 'lunas';
    final showDp = !paid && item.dpAmount > 0;

    // Nominal yang sudah masuk: jumlah riwayat pembayaran, atau DP bila belum ada riwayat.
    final paidTotal = item.payments.fold<double>(0, (sum, p) => sum + p.jumlah);
    final amount = paidTotal > 0 ? paidTotal : item.dpAmount;

    // Metode pembayaran unik, untuk chip.
    final methods = <String>{
      for (final p in item.payments)
        if (p.metode.trim().isNotEmpty) p.metode.trim(),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: .06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Nama dan nominal
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: AppFont.w800,
                          color: _ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _money.format(amount),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                        color: AppPalette.primary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Chip jenis dan metode pembayaran
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (showDp)
                      _chip('DP', bg: _dpBg, fg: _dpFg, bold: true)
                    else if (paid)
                      _chip('Lunas', bg: _lunasBg, fg: _lunasFg, bold: true),
                    for (final m in methods)
                      _chip(
                        m,
                        bg: _chipBg,
                        fg: _ink,
                        icon: Icons.qr_code_2_rounded,
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                // Tanggal bayar dan tanggal transaksi
                Row(
                  children: [
                    Expanded(
                      child: _dateItem(
                        Icons.calendar_today_outlined,
                        item.tanggalPembayaran.isEmpty
                            ? '-'
                            : 'Dibayar ${item.tanggalPembayaran}',
                      ),
                    ),
                    Expanded(
                      child: _dateItem(
                        Icons.receipt_outlined,
                        item.tanggal.isEmpty ? '-' : 'TRX ${item.tanggal}',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                const Divider(height: 1, color: _line),
                const SizedBox(height: 10),

                // Nomor transaksi dan total nota
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.nomorNota,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                    Text(
                      'Nota: ${_money.format(item.totalHarga)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w700,
                        color: _ink,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: _muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(
    String label, {
    required Color bg,
    required Color fg,
    IconData? icon,
    bool bold = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: bold ? AppFont.w800 : AppFont.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateItem(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: _muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
        ),
      ],
    );
  }
}
