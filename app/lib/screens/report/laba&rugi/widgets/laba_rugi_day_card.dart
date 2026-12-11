import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/laba&rugi/filter_laporan_labarugi.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/utils/payment_colors.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'metode_pembayaran_tile.dart';
import 'pengeluaran_kategori_tile.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'laba_rugi_common.dart';

class LabaRugiDayCard extends StatelessWidget {
  final Map<String, dynamic> row;
  final String token;
  const LabaRugiDayCard({super.key, required this.row, required this.token});

  @override
  Widget build(BuildContext context) {
    final date = row['date']?.toString() ?? '';
    final income = (row['income'] ?? 0).toDouble();
    final expense = (row['expense'] ?? 0).toDouble();
    final laba = (row['laba_rugi'] ?? 0).toDouble();
    String label = date;
    try {
      label = DateFormat(
        'EEEE, dd MMM yyyy',
        'id_ID',
      ).format(DateTime.parse(date.split('T').first));
    } catch (_) {}
    final untung = laba >= 0;

    Widget col(
      String t,
      String v,
      Color c, {
      CrossAxisAlignment a = CrossAxisAlignment.start,
    }) => Expanded(
      child: Column(
        crossAxisAlignment: a,
        children: [
          Text(
            t,
            style: const TextStyle(fontSize: 10.5, color: AppPalette.muted),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              v,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFont.w800,
                color: c,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: date.isEmpty
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => LaporanPendapatanDetailScreen(
                  metodeNama: '',
                  startDate: date.split('T').first,
                  endDate: date.split('T').first,
                  token: token,
                ),
              ),
            ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: labaRugiCardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                labaRugiIconChip(Icons.event_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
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
                    color: (untung ? labaRugiGreen : AppPalette.danger)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    untung ? 'Laba' : 'Rugi',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: AppFont.w800,
                      color: untung ? labaRugiGreen : AppPalette.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F7FB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  col('Pendapatan', labaRugiRp.format(income), labaRugiGreen),
                  col(
                    'Pengeluaran',
                    labaRugiRp.format(expense),
                    AppPalette.danger,
                    a: CrossAxisAlignment.center,
                  ),
                  col(
                    'Laba/Rugi',
                    '${untung ? '' : '- '}${labaRugiRp.format(laba.abs())}',
                    untung ? labaRugiGreen : AppPalette.danger,
                    a: CrossAxisAlignment.end,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
