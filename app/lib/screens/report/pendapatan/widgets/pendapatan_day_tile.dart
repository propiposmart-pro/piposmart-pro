import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_skeleton.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/core/utils/payment_icon_helper.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/report/pendapatan/widgets/pendapatan_common.dart';
import 'package:piposmart_pro/screens/report/pendapatan/widgets/pendapatan_breakdown_item.dart';

const kPrimary = AppPalette.primary;

class PendapatanDayTile extends StatelessWidget {
  final IncomeReport report;
  const PendapatanDayTile(this.report, {super.key});

  @override
  Widget build(BuildContext context) {
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final bool isToday = report.tanggal.startsWith(todayStr);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: isToday
            ? Border.all(color: kPrimary.withValues(alpha: 0.35), width: 1.5)
            : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1B2A4A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (isToday)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: const BoxDecoration(
                  color: kPrimary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                  ),
                ),
                child: const Text(
                  'HARI INI',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: AppFont.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          // Material di dalam DecoratedBox (background putih) agar ListTile
          // menggambar ink/splash di atasnya, bukan tersembunyi di bawah.
          Material(
            color: Colors.transparent,
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                childrenPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: kPrimary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_today_rounded,
                    size: 16,
                    color: kPrimary,
                  ),
                ),
                title: Text(
                  pendapatanDayLabel(report.tanggal),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pendapatanRp.format(report.totalHarian),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w900,
                        color: kPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: AppPalette.muted,
                    ),
                  ],
                ),
                children: [
                  const Divider(height: 1, color: Color(0xFFF1F1F1)),
                  ...report.breakdown.map((item) {
                    final isLast = item == report.breakdown.last;
                    return PendapatanBreakdownItem(
                      report.tanggal,
                      item,
                      isLast,
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
