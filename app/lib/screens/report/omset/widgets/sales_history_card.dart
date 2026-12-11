import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/assets_utils.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';

/// Kartu nota Riwayat Transaksi.
///
/// - Header: nomor nota dan status order.
/// - Tanggal transaksi dan tanggal bayar.
/// - Pelanggan, status pembayaran, dan total nota.
/// - Rincian pembayaran dengan tanggal dan jamnya.
/// - Tombol "Lihat detail".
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
  static const _label = Color(0xFF9CA3AF);
  static const _line = Color(0xFFF1F3F6);
  static const _blue = Color(0xFF2563EB);
  static const _blueBg = Color(0xFFDBEAFE);
  static const _orange = Color(0xFFEA580C);
  static const _orangeBg = Color(0xFFFFEDD5);
  static const _red = Color(0xFFC91C39);
  static const _redBg = Color(0xFFFEE2E2);
  static const _green = Color(0xFF15803D);
  static const _greenBg = Color(0xFFDCFCE7);

  Future<void> _open(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPesananScreen(transactionId: item.id),
      ),
    );
    onDetail?.call();
  }

  /// Tanggal dan jam, contoh "03 Des 2026, 13:27". Teks asli dipakai bila
  /// tidak bisa diparse.
  static String _fmt(String raw) {
    if (raw.isEmpty || raw == '-') return '-';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return _fmtDateTime(parsed.toLocal());
  }

  static String _fmtDateTime(DateTime dt) =>
      DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);

  @override
  Widget build(BuildContext context) {
    final hasName =
        item.namaPelanggan.isNotEmpty && item.namaPelanggan != 'Tanpa Nama';
    final name = hasName ? item.namaPelanggan : 'Tanpa Nama';
    final initial = hasName ? item.namaPelanggan.trim()[0].toUpperCase() : '?';

    final paid = item.statusPembayaran.toLowerCase() == 'lunas';
    final showDp = !paid && item.dpAmount > 0;
    final statusOrder = item.statusOrder.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tanggal transaksi dan status order dalam satu baris
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _dateColumn('Transaksi', _fmt(item.tanggal)),
                    ),
                    if (statusOrder.isNotEmpty) _statusPill(statusOrder),
                  ],
                ),

                const SizedBox(height: 14),
                const Divider(height: 1, color: _line),
                const SizedBox(height: 14),

                // Pelanggan, status, dan total
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: _blueBg,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: _blue,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                              color: _ink,
                            ),
                          ),
                          if (item.kasirName.isNotEmpty &&
                              item.kasirName != '-')
                            Text(
                              'Kasir ${item.kasirName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showDp) ...[
                              _pill('DP', bg: _orangeBg, fg: _orange),
                              const SizedBox(width: 6),
                            ],
                            _pill(
                              paid ? 'Lunas' : 'Belum Lunas',
                              bg: paid ? _greenBg : _redBg,
                              fg: paid ? _green : _red,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _money.format(item.totalHarga),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: AppFont.w800,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Rincian pembayaran
                if (item.payments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final p in item.payments) _paymentRow(p),
                ],

                const SizedBox(height: 10),
                const Divider(height: 1, color: _line),
                const SizedBox(height: 10),
                // Nomor nota dan status order
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.nomorNota,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w600,
                          color: _muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'LIHAT DETAIL',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w800,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: AppPalette.primary,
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

  Widget _dateColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: AppFont.w700,
            letterSpacing: .4,
            color: _label,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: AppFont.w600,
            color: _ink,
          ),
        ),
      ],
    );
  }

  Widget _paymentRow(OmsetPayment p) {
    final when = p.tanggal == null ? null : _fmtDateTime(p.tanggal!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _blueBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.payments_rounded, size: 16, color: _blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.metode.isEmpty ? 'Pembayaran' : p.metode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w600,
                    color: _ink,
                  ),
                ),
                if (when != null)
                  Text(
                    when,
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
              ],
            ),
          ),
          Text(
            _money.format(p.jumlah),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }

  /// Ikon status sama dengan yang dipakai di alur status pesanan.
  static String? _statusAsset(String status) {
    switch (status) {
      case 'Diterima':
        return AppImages.icAntrian;
      case 'Diproses':
        return AppImages.icProses;
      case 'Siap Diambil':
        return AppImages.icSiapAmbil;
      case 'Selesai':
        return AppImages.icSelesai;
      case 'Batal':
        return AppImages.icBatal;
      default:
        return null;
    }
  }

  Widget _statusPill(String status) {
    final asset = _statusAsset(status);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
      decoration: BoxDecoration(
        color: _blueBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (asset != null) ...[
            Image.asset(asset, width: 18, height: 18, fit: BoxFit.contain),
            const SizedBox(width: 4),
          ],
          Text(
            status,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: AppFont.w700,
              color: _blue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(
    String text, {
    required Color bg,
    required Color fg,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: AppFont.w700, color: fg),
          ),
        ],
      ),
    );
  }
}
