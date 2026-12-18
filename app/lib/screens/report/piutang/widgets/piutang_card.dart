import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';

final NumberFormat _rp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String _fmtDate(String raw) {
  final d = parseReportDate(raw);
  if (d == null) return raw.isEmpty ? '-' : raw;
  return DateFormat('dd MMM yyyy', 'id_ID').format(d);
}

/// Kartu satu nota piutang: status, pelanggan, progres pembayaran, jatuh tempo.
class PiutangCard extends StatelessWidget {
  final PiutangReport item;

  /// Kode/label gender pelanggan (L/P/Laki-laki/Perempuan), bila diketahui.
  final String? gender;
  const PiutangCard({super.key, required this.item, this.gender});

  static const _orange = Color(0xFFFF8A1F);

  @override
  Widget build(BuildContext context) {
    final tempo = item.isJatuhTempo;
    final accent = tempo ? AppPalette.danger : _orange;
    final name = item.namaPelanggan.trim().isEmpty
        ? 'Tanpa Nama'
        : item.namaPelanggan.trim();
    final total = item.totalHarga;
    final sisa = item.sisaPiutang;
    final dibayar = (total - sisa).clamp(0, total).toDouble();
    final progress = total <= 0 ? 0.0 : (dibayar / total).clamp(0.0, 1.0);

    // Selisih hari terhadap estimasi selesai.
    String dueText = '-';
    final est = parseReportDate(item.tanggalEstimasi);
    if (est != null) {
      final now = DateTime.now();
      final diff = DateTime(
        est.year,
        est.month,
        est.day,
      ).difference(DateTime(now.year, now.month, now.day)).inDays;
      dueText = diff < 0
          ? 'Terlambat ${-diff} hari'
          : diff == 0
          ? 'Jatuh tempo hari ini'
          : '$diff hari lagi';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    DetailPesananScreen(transactionId: item.nomorNota),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.receipt_long_rounded,
                                size: 15,
                                color: AppPalette.muted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  item.nomorNota,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: AppFont.w800,
                                    color: AppPalette.ink,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  tempo ? 'Jatuh Tempo' : 'Belum Jatuh Tempo',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: AppFont.w800,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _avatar(),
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
                                        color: AppPalette.ink,
                                      ),
                                    ),
                                    if (item.statusPembayaran.trim().isNotEmpty)
                                      Text(
                                        item.statusPembayaran,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppPalette.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _rp.format(sisa),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: AppFont.w800,
                                      color: accent,
                                    ),
                                  ),
                                  const Text(
                                    'Sisa Piutang',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Text(
                                'Terbayar ${(progress * 100).round()}%',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: AppFont.w700,
                                  color: AppPalette.ink,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_rp.format(dibayar)} / ${_rp.format(total)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: progress),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, _) => LinearProgressIndicator(
                                value: v,
                                minHeight: 7,
                                backgroundColor: accent.withValues(alpha: 0.14),
                                valueColor: AlwaysStoppedAnimation(accent),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF6F7FB),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _dateCell(
                                      Icons.inbox_rounded,
                                      'Diterima',
                                      _fmtDate(item.tanggalMasuk),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 28,
                                      color: const Color(0xFFE3E6EC),
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                    ),
                                    _dateCell(
                                      Icons.event_available_rounded,
                                      'Estimasi Selesai',
                                      _fmtDate(item.tanggalEstimasi),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  width: double.infinity,
                                  child: Text(
                                    dueText,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: AppFont.w800,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            decoration: BoxDecoration(
                              color: AppPalette.primarySoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Lihat Detail',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: AppFont.w800,
                                    color: AppPalette.primary,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 15,
                                  color: AppPalette.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateCell(IconData icon, String label, String value) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppPalette.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: AppPalette.muted),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _avatar() {
    final g = (gender ?? '').toLowerCase();
    final female = g == 'p' || g == 'perempuan' || g == 'wanita';
    return ClipOval(
      child: Image.asset(
        customerAvatarAsset(female ? 'P' : 'L'),
        width: 46,
        height: 46,
        fit: BoxFit.cover,
      ),
    );
  }
}
