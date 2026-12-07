import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';

/// Kartu nota Riwayat Transaksi: header pelanggan dan total, info dalam
/// grid, lalu riwayat pembayaran.
class SalesHistoryCard extends StatelessWidget {
  final OmsetDetail item;
  final VoidCallback? onDetail;

  const SalesHistoryCard({super.key, required this.item, this.onDetail});

  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static const _ink = Color(0xFF1F2937);
  static const _tint = Color(0xFFF5F7FA);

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
    final batal = item.statusOrder.toLowerCase() == 'batal';
    final accent = batal
        ? AppPalette.muted
        : paid
        ? AppPalette.success
        : AppPalette.primary;
    final hasName =
        item.namaPelanggan.isNotEmpty && item.namaPelanggan != 'Tanpa Nama';
    final name = hasName ? item.namaPelanggan : 'Tanpa Nama';
    final initial = hasName ? item.namaPelanggan.trim()[0].toUpperCase() : '?';
    final statusLabel = batal
        ? 'Batal'
        : paid
        ? 'Lunas'
        : 'Belum Lunas';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: .05),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: accent.withValues(alpha: .12),
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: accent,
                            fontWeight: AppFont.w800,
                            fontSize: 15,
                          ),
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
                                fontSize: 15,
                                fontWeight: AppFont.w800,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.nomorNota,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _money.format(item.totalHarga),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: AppFont.w800,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _pill(statusLabel, accent),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _info('Tanggal masuk', item.tanggalMasuk),
                      ),
                      Expanded(
                        child: _info(
                          'Layanan',
                          item.jumlahLayanan > 0
                              ? '${item.jumlahLayanan} layanan'
                              : '-',
                        ),
                      ),
                      Expanded(child: _info('Status', item.statusOrder)),
                    ],
                  ),
                  if (item.payments.isNotEmpty ||
                      (!paid && item.dpAmount > 0)) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: _tint,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          for (final payment in item.payments)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.payments_outlined,
                                    size: 16,
                                    color: AppPalette.muted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          payment.metode,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: AppFont.w600,
                                            color: _ink,
                                          ),
                                        ),
                                        if (payment.tanggal != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            DateFormat(
                                              'dd/MM/yyyy · HH:mm',
                                            ).format(payment.tanggal!),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppPalette.muted,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _money.format(payment.jumlah),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: AppFont.w700,
                                      color: _ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (!paid && item.dpAmount > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.only(top: 8),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: Color(0xFFE5E9F0)),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Sudah DP',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppPalette.muted,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _money.format(item.dpAmount),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: AppFont.w700,
                                        color: _ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Lihat detail',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w700,
                          color: AppPalette.primary,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppPalette.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _info(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 10, color: AppPalette.muted),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: AppFont.w700,
          color: _ink,
        ),
      ),
    ],
  );

  Widget _pill(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 10, fontWeight: AppFont.w700, color: color),
    ),
  );
}
