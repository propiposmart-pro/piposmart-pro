import 'package:flutter/material.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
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

    final paid = item.statusPembayaran.toLowerCase() == 'lunas';
    final showDp = !paid && item.dpAmount > 0;
    final statusOrder = item.statusOrder.trim();
    final hasKasir = item.kasirName.isNotEmpty && item.kasirName != '-';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFEEF0F4)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris 1: nomor nota dan badge status.
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      item.nomorNota,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w800,
                        letterSpacing: 0.3,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (statusOrder.isNotEmpty) ...[
                  _statusPill(statusOrder),
                  const SizedBox(width: 6),
                ],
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
            const SizedBox(height: 14),
            // Baris 2: avatar dan nama pelanggan, kasir di bawahnya.
            Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    customerAvatarAsset(item.pelangganGender),
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: AppFont.w800,
                          color: _ink,
                        ),
                      ),
                      if (hasKasir)
                        Text(
                          'Kasir ${item.kasirName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Baris 3: tanggal dan total, dua kolom dalam satu kotak.
            _infoBox(
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tanggal',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _fmt(item.tanggal),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: AppFont.w700,
                              color: _ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: const Color(0xFFD5DBE5),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.receipt_long_rounded,
                              size: 16,
                              color: _red,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _money.format(item.totalHarga),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: AppFont.w800,
                                color: _red,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Baris 4: rincian pembayaran dalam kotak yang sama.
            if (item.payments.isNotEmpty) ...[
              const SizedBox(height: 10),
              _infoBox(
                Column(
                  children: [for (final p in item.payments) _paymentRow(p)],
                ),
              ),
            ],
            const SizedBox(height: 12),
            // Tombol lihat detail.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _open(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _red,
                  side: const BorderSide(color: _red, width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Lihat detail',
                  style: TextStyle(fontSize: 14, fontWeight: AppFont.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kotak putih bergaris, dipakai untuk tanggal, total, dan rincian bayar.
  Widget _infoBox(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFD5DBE5), width: 1.2),
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );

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
        ],
      ),
    );
  }

  /// Ikon status sama dengan yang dipakai di alur status pesanan.
  static String? _statusAsset(String status) {
    switch (status) {
      case 'Diterima':
      case 'Antrian':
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
    // Status "Antrian" dari data ditampilkan sebagai "Diterima".
    final label = status == 'Antrian' ? 'Diterima' : status;
    final asset = _statusAsset(label);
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
            label,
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
