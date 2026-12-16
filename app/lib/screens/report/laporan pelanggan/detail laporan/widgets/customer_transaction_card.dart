import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/assets_utils.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_common.dart';

class CustomerTransactionCard extends StatelessWidget {
  final OmsetDetail item;
  final String? gender;
  final VoidCallback onOpen;

  const CustomerTransactionCard({
    super.key,
    required this.item,
    required this.gender,
    required this.onOpen,
  });

  static String _fmtDateTime(String raw) {
    if (raw.isEmpty || raw == '-') return '-';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('EEEE, dd-MM-yy HH:mm', 'id_ID')
        .format(parsed.toLocal())
        .replaceFirstMapped(RegExp(r'^\w'), (m) => m[0]!.toUpperCase());
  }

  static String _fmtShort(String raw) {
    if (raw.isEmpty || raw == '-') return '-';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('dd MMM, HH:mm', 'id_ID').format(parsed.toLocal());
  }

  static Widget _chip(String label, Color fg, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, fontWeight: AppFont.w700, color: fg),
    ),
  );

  static Widget _dateCell(IconData icon, String label, String value) =>
      Expanded(
        child: Row(
          children: [
            Icon(icon, size: 16, color: const Color(0xFF9CA3AF)),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  // Susunan sama dengan kartu di menu Transaksi (tanpa tombol Ganti status).
  @override
  Widget build(BuildContext context) {
    final pay = item.statusPembayaran.toLowerCase();
    final isLunas = pay.contains('lunas') && !pay.contains('belum');
    final isDp = !isLunas && pay.contains('dp');
    final payLabel = isLunas ? 'Lunas' : (isDp ? 'DP' : 'Belum Lunas');
    final payFg = isLunas ? crGreen : crOrange;
    final payBg = isLunas ? crGreenBg : crOrangeBg;
    final genderText = crGenderLabel(gender);
    final status = item.statusOrder.trim().isEmpty
        ? '-'
        : item.statusOrder.trim();
    final (_, statusFg, statusBg) = _StatusStyle.of(status);
    final masuk = _fmtShort(
      item.tanggalMasuk.isNotEmpty ? item.tanggalMasuk : item.tanggal,
    );
    final estimasi = _fmtShort(item.tanggalSelesai);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Baris 1: nomor nota + badge status dan pembayaran.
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
                              color: Color(0xFF1F2937),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _chip(status.toUpperCase(), statusFg, statusBg),
                      const SizedBox(width: 6),
                      _chip(payLabel, payFg, payBg),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Baris 2: avatar dan nama pelanggan.
                  Row(
                    children: [
                      CrAvatar(name: item.namaPelanggan, gender: genderText),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.namaPelanggan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: AppFont.w800,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Baris 3: layanan dan total, dua kolom.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFD5DBE5),
                        width: 1.2,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Layanan',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.jumlahLayanan} layanan',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: AppFont.w700,
                                  color: Color(0xFF1F2937),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: const Color(0xFFE3E7EE),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Total',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  crMoney.format(item.totalHarga),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: AppFont.w800,
                                    color: AppPalette.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Baris 4: waktu diterima dan estimasi selesai.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFD5DBE5),
                        width: 1.2,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _dateCell(Icons.inbox_rounded, 'Diterima', masuk),
                        Container(
                          width: 1,
                          height: 28,
                          color: const Color(0xFFE3E6EC),
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        _dateCell(
                          Icons.event_available_rounded,
                          'Estimasi Selesai',
                          estimasi,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Baris 5: aksi.
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      onPressed: onOpen,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppPalette.primary,
                        side: const BorderSide(
                          color: AppPalette.primary,
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      child: const Text('Lihat detail'),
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
}

class _StatusStyle {
  static (String, Color, Color) of(String status) {
    final v = status.toLowerCase();
    if (v.contains('batal')) {
      return (
        AppImages.icBatal,
        const Color(0xFFDC2626),
        const Color(0xFFFEE2E2),
      );
    }
    if (v.contains('selesai')) return (AppImages.icSelesai, crGreen, crGreenBg);
    if (v.contains('siap')) {
      return (
        AppImages.icSiapAmbil,
        const Color(0xFF7C3AED),
        const Color(0xFFEDE9FE),
      );
    }
    if (v.contains('proses')) return (AppImages.icProses, crOrange, crOrangeBg);
    return (AppImages.icAntrian, crBlue, crBlueBg);
  }
}

class CrAvatar extends StatelessWidget {
  final String name;
  final String gender;
  final double size;
  const CrAvatar({
    super.key,
    required this.name,
    required this.gender,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    final asset = customerAvatarAsset(gender == 'Wanita' ? 'P' : 'L');
    final tint = gender == 'Wanita' ? crPink : crBlue;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            Icon(Icons.person_rounded, color: tint, size: 26),
      ),
    );
  }
}

class CrCardSkeleton extends StatelessWidget {
  const CrCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: crCardDecoration(),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CrBar(width: 40, height: 40),
              SizedBox(width: 10),
              CrBar(width: 120, height: 16),
            ],
          ),
          SizedBox(height: 14),
          CrBar(width: 180, height: 18),
          SizedBox(height: 12),
          CrBar(width: 130, height: 12),
        ],
      ),
    );
  }
}
