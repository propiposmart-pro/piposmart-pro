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

class LabaRugiPaymentSection extends StatelessWidget {
  final ProfitLossReport? report;
  final String token;
  final DateTime startDate;
  final DateTime endDate;
  const LabaRugiPaymentSection({
    super.key,
    required this.report,
    required this.token,
    required this.startDate,
    required this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    final rawMetodeList = (report?.detailMetode ?? [])
        .map((e) => ProfitLossDetailMetode.fromJson(e as Map<String, dynamic>))
        .toList();
    if (rawMetodeList.isEmpty)
      return const LabaRugiEmptyCard(
        title: 'Belum ada pembayaran',
        message:
            'Belum ada pembayaran masuk pada periode ini. Coba ubah periode.',
      );

    Widget methodCard(String title, IconData icon, String sumber) {
      final Map<String, Map<String, dynamic>> grouped = {};
      for (final item in rawMetodeList.where((e) => e.sumber == sumber)) {
        final category = labaRugiResolveCategory(item.metodeNama);
        final displayNama = category == 'Transfer'
            ? PaymentNameHelper.getBankDisplayName(item.metodeNama)
            : category == 'E-Wallet'
            ? PaymentNameHelper.getEwalletDisplayName(item.metodeNama)
            : (category == 'Cash'
                  ? 'Tunai / Cash'
                  : PaymentNameHelper.getCategoryDisplayName(item.metodeNama));
        if (grouped.containsKey(displayNama)) {
          grouped[displayNama]!['total'] += item.total;
        } else {
          grouped[displayNama] = {
            'total': item.total,
            'category': category,
            'raw': item.metodeNama,
          };
        }
      }
      final entries = grouped.entries.toList();
      final sectionTotal = entries.fold<double>(
        0,
        (sum, e) => sum + (e.value['total'] as double),
      );

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        decoration: labaRugiCardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: labaRugiSectionHeader(icon, title)),
                Text(
                  labaRugiRp.format(sectionTotal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Belum ada pembayaran pada periode ini',
                  style: TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ),
            ...entries.asMap().entries.map((mapEntry) {
              final isLast = mapEntry.key == entries.length - 1;
              final data = mapEntry.value.value;
              final category = data['category'] as String;
              final raw = data['raw'] as String;
              final String? logoAsset = category == 'Transfer'
                  ? PaymentAssetUtil.getBankLogo(raw)
                  : category == 'E-Wallet'
                  ? PaymentAssetUtil.getEwalletLogo(raw)
                  : PaymentAssetUtil.getCategoryImage(category);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LaporanPendapatanDetailScreen(
                      metodeNama: raw,
                      startDate: labaRugiFmt(startDate),
                      endDate: labaRugiFmt(endDate),
                      token: token,
                    ),
                  ),
                ),
                child: MetodePembayaranTile(
                  nama: mapEntry.value.key,
                  total: data['total'] as double,
                  logoAsset: logoAsset,
                  bgColor: PaymentColors.getBackgroundColor(category),
                  showDivider: !isLast,
                ),
              );
            }),
          ],
        ),
      );
    }

    return Column(
      children: [
        methodCard(
          'Pembayaran Transaksi',
          Icons.receipt_long_rounded,
          'transaksi',
        ),
        methodCard(
          'Top Up Deposit',
          Icons.account_balance_wallet_rounded,
          'deposit',
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppPalette.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hanya pembayaran yang sudah diterima yang dihitung sebagai pendapatan. Nota yang belum lunas (piutang) belum masuk. Pendapatan ${labaRugiRp.format(report?.totalKasMasuk ?? 0)} sudah termasuk top up deposit ${labaRugiRp.format(report?.totalTopUpDeposit ?? 0)}; pemakaian saldo deposit tidak dihitung lagi.',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppPalette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
