import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/payment_icon_helper.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/pendapatan/widgets/pendapatan_common.dart';

/// Kartu uang masuk per hari. Header berwarna lembut berisi tanggal dan total,
/// rincian metode pembayaran di bawahnya. Tanpa dropdown.
class PendapatanDayTile extends StatelessWidget {
  final IncomeReport report;
  const PendapatanDayTile(this.report, {super.key});

  @override
  Widget build(BuildContext context) {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final isToday = report.tanggal.startsWith(todayStr);
    final date = parseReportDate(report.tanggal);
    final dateText = date == null
        ? report.tanggal
        : DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(date);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isToday
              ? AppPalette.primary.withValues(alpha: 0.3)
              : const Color(0xFFEDEFF4),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A1B2A4A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppPalette.primaryPale,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              dateText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: AppFont.w700,
                                color: AppPalette.ink,
                              ),
                            ),
                          ),
                          if (isToday) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppPalette.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Hari ini',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: AppFont.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${report.breakdown.length} metode pembayaran',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  pendapatanRp.format(report.totalHarian),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: AppFont.w900,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < report.breakdown.length; i++) ...[
            _BreakdownRow(item: report.breakdown[i], dateStr: report.tanggal),
            if (i < report.breakdown.length - 1)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: Color(0xFFF1F3F6),
              ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final IncomeBreakdown item;
  final String dateStr;

  const _BreakdownRow({required this.item, required this.dateStr});

  @override
  Widget build(BuildContext context) {
    final datePart = dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr;
    final kategori = pendapatanDetectKategori(item.nama);
    final displayName = pendapatanResolveDisplayName(item.nama, kategori);
    final assetPath = pendapatanResolveAsset(item.nama, kategori);

    return InkWell(
      onTap: () {
        final token = context.read<AuthProvider>().token ?? '';
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LaporanPendapatanDetailScreen(
              metodeNama: item.nama,
              startDate: datePart,
              endDate: datePart,
              token: token,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(
                  PaymentIconHelper.getFallbackIcon(kategori),
                  size: 18,
                  color: AppPalette.muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: AppFont.w600,
                      color: item.info ? AppPalette.muted : AppPalette.ink,
                    ),
                  ),
                  if (item.info)
                    const Text(
                      'Info, tidak dihitung ke total',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted),
                    ),
                ],
              ),
            ),
            Text(
              pendapatanRp.format(item.nominal),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: AppFont.w800,
                color: item.info ? AppPalette.muted : AppPalette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
