import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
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

  @override
  Widget build(BuildContext context) {
    final pay = item.statusPembayaran.toLowerCase();
    final isLunas = pay.contains('lunas') && !pay.contains('belum');
    final isDp = !isLunas && pay.contains('dp');
    final payLabel = isLunas ? 'Lunas' : (isDp ? 'DP' : 'Belum Lunas');
    final accent = isLunas ? crGreen : crOrange;
    final genderText = crGenderLabel(gender);
    final method = (item.metodePembayaran ?? '').trim();
    final trxDate = _fmtDateTime(
      item.tanggalMasuk.isNotEmpty ? item.tanggalMasuk : item.tanggal,
    );
    final status = item.statusOrder.trim().isEmpty
        ? '-'
        : item.statusOrder.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.04),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CrAvatar(name: item.namaPelanggan, gender: genderText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.namaPelanggan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w700,
                              color: Color(0xFF1F2937),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.nomorNota,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF9CA3AF),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            method.isEmpty ? payLabel : '$payLabel • $method',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: AppFont.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      crMoney.format(item.totalHarga),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFF1F3F6)),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _StatusBadge(label: status),
                    const Spacer(),
                    Text(
                      trxDate,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF9CA3AF),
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
}

class _StatusBadge extends StatelessWidget {
  final String label;
  const _StatusBadge({required this.label});

  static (String, Color, Color) _style(String status) {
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

  @override
  Widget build(BuildContext context) {
    final (asset, fg, _) = _style(label);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          asset,
          width: 24,
          height: 24,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              Icon(Icons.local_laundry_service_outlined, size: 20, color: fg),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(fontSize: 12.5, fontWeight: AppFont.w700, color: fg),
        ),
      ],
    );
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
