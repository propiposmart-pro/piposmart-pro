import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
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

class LabaRugiExpenseSection extends StatelessWidget {
  final ProfitLossReport? report;
  final String token;
  final DateTime startDate;
  final DateTime endDate;
  const LabaRugiExpenseSection({
    super.key,
    required this.report,
    required this.token,
    required this.startDate,
    required this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    final pengeluaranList = (report?.detailPengeluaran ?? [])
        .map(
          (e) =>
              ProfitLossDetailPengeluaran.fromJson(e as Map<String, dynamic>),
        )
        .toList();
    if (pengeluaranList.isEmpty)
      return const LabaRugiEmptyCard(
        title: 'Belum ada pengeluaran',
        message:
            'Belum ada pengeluaran tercatat pada periode ini. Coba ubah periode.',
      );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: labaRugiCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          labaRugiSectionHeader(
            Icons.receipt_long_rounded,
            'Kategori Pengeluaran',
          ),
          const SizedBox(height: 4),
          ...pengeluaranList.asMap().entries.map((entry) {
            final item = entry.value;
            return PengeluaranKategoriTile(
              token: token,
              startDate: labaRugiFmt(startDate),
              endDate: labaRugiFmt(endDate),
              kategoriId: item.kategoriId,
              kategori: item.kategoriNama,
              total: item.total,
              showDivider: entry.key < pengeluaranList.length - 1,
            );
          }),
        ],
      ),
    );
  }
}
