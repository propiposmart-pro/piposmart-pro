import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/pendapatan/widgets/pendapatan_common.dart';

/// Kartu uang masuk per hari dengan gaya kotak tanggal. Ketuk kartu untuk
/// membuka rincian metode pembayaran.
class PendapatanDayTile extends StatefulWidget {
  final IncomeReport report;
  const PendapatanDayTile(this.report, {super.key});

  @override
  State<PendapatanDayTile> createState() => _PendapatanDayTileState();
}

class _PendapatanDayTileState extends State<PendapatanDayTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final isToday = report.tanggal.startsWith(todayStr);
    final date = parseReportDate(report.tanggal);
    final dayNum = date == null ? '-' : DateFormat('dd').format(date);
    final monthText = date == null
        ? ''
        : DateFormat('MMM', 'id_ID').format(date).toUpperCase();
    final weekdayText = date == null
        ? ''
        : DateFormat('EEEE, yyyy', 'id_ID').format(date);
    final count = report.breakdown.length;
    final tileColor = isToday ? AppPalette.primary : const Color(0xFFF4F5F8);
    final tileText = isToday ? Colors.white : AppPalette.ink;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDEFF4)),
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
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  // Kotak tanggal ala kalender.
                  Container(
                    width: 58,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: tileColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          monthText,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: AppFont.w800,
                            letterSpacing: 0.6,
                            color: isToday
                                ? Colors.white.withValues(alpha: 0.9)
                                : AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dayNum,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: AppFont.w900,
                            height: 1,
                            color: tileText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          weekdayText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                            color: AppPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isToday
                              ? 'Hari ini · $count metode'
                              : '$count metode',
                          // Boleh turun ke baris kedua agar tidak terpotong.
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Total dan panah sejajar di tengah secara vertikal.
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            pendapatanRp.format(report.totalHarian),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: AppFont.w900,
                              color: AppPalette.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF4F5F8),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFF1F3F6))),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < report.breakdown.length; i++) ...[
                    _BreakdownRow(
                      item: report.breakdown[i],
                      dateStr: report.tanggal,
                    ),
                    if (i < report.breakdown.length - 1)
                      const Divider(height: 1, color: Color(0xFFF1F3F6)),
                  ],
                ],
              ),
            ),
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
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.info
                        ? item.nama.replaceFirst('Pemakaian ', '')
                        : displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w600,
                      color: item.info ? AppPalette.muted : AppPalette.ink,
                    ),
                  ),
                  if (item.info)
                    const Text(
                      'Pemakaian, tidak dihitung',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted),
                    ),
                ],
              ),
            ),
            Text(
              pendapatanRp.format(item.nominal),
              style: TextStyle(
                fontSize: 13,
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
