import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';

/// Susun tabel dan dokumen PDF/Excel Laba & Rugi sesuai tab yang aktif.
List<ReportPdfTable> labaRugiExportTables(
  LaporanProvider provider,
  ProfitLossReport report,
  int tab,
) {
  final metodeList =
      (provider.profitLossDetailMetode.isNotEmpty
              ? provider.profitLossDetailMetode
              : (report.detailMetode).whereType<Map>().map(
                  (e) => ProfitLossDetailMetode.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                ))
          .toList();
  final pengeluaranList =
      (provider.profitLossDetailPengeluaran.isNotEmpty
              ? provider.profitLossDetailPengeluaran
              : (report.detailPengeluaran).whereType<Map>().map(
                  (e) => ProfitLossDetailPengeluaran.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                ))
          .toList();

  return switch (tab) {
    0 => [
      ReportPdfTable(
        title: 'Ringkasan Laba Rugi Harian',
        subtitle: 'Pendapatan, pengeluaran, dan laba rugi per tanggal.',
        headers: const ['Tanggal', 'Pendapatan', 'Pengeluaran', 'Laba/Rugi'],
        rows: report.detailHarian
            .map<List<String>>(
              (row) => [
                ReportExportBuilder.formatTableDate(row['date']),
                ReportExportBuilder.formatRupiah((row['income'] ?? 0) as num),
                ReportExportBuilder.formatRupiah((row['expense'] ?? 0) as num),
                ReportExportBuilder.formatRupiah(
                  (row['laba_rugi'] ?? 0) as num,
                ),
              ],
            )
            .toList(),
      ),
    ],
    1 => [
      ReportPdfTable(
        title: 'Metode Pembayaran',
        subtitle: 'Penerimaan kas laundry dan top up deposit per metode.',
        headers: const ['Metode', 'Nominal'],
        rows: metodeList
            .map(
              (item) => [
                item.metodeNama,
                ReportExportBuilder.formatRupiah(item.total),
              ],
            )
            .toList(),
      ),
    ],
    _ => [
      ReportPdfTable(
        title: 'Kategori Pengeluaran',
        subtitle: 'Kontribusi pengeluaran berdasarkan kategori.',
        headers: const ['Kategori', 'Nominal'],
        rows: pengeluaranList
            .map(
              (item) => [
                item.kategoriNama,
                ReportExportBuilder.formatRupiah(item.total),
              ],
            )
            .toList(),
      ),
    ],
  };
}

ReportPdfDocument labaRugiExportDocument(
  LaporanProvider provider,
  ProfitLossReport report,
  Uint8List? logoBytes, {
  required int tab,
  required String tabLabel,
  required String exportPeriodLabel,
  required DateTime startDate,
  required DateTime endDate,
}) {
  return ReportPdfDocument(
    title: 'Laporan Laba & Rugi',
    subtitle:
        'Ringkasan performa keuangan berdasarkan pendapatan, pengeluaran, dan laba rugi pada periode aktif.',
    periodLabel: exportPeriodLabel,
    rangeLabel: ReportExportBuilder.formatDateRange(startDate, endDate),
    filterLabel: tabLabel,
    generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
    primaryValue: ReportExportBuilder.formatRupiah(report.labaRugi),
    primaryCaption: 'Laba atau rugi bersih periode ini',
    metrics: [
      ReportPdfMetric(
        title: 'Pendapatan',
        value: ReportExportBuilder.formatRupiah(report.totalPendapatan),
        background: PdfColor.fromHex('#F3FBF6'),
        accent: PdfColor.fromHex('#10B981'),
      ),
      ReportPdfMetric(
        title: 'Pengeluaran',
        value: ReportExportBuilder.formatRupiah(report.totalPengeluaran),
        background: PdfColor.fromHex(AppPalette.primaryPaleHex),
        accent: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      ReportPdfMetric(
        title: 'Total Transaksi',
        value: '${report.totalTransaksi} transaksi',
        background: PdfColor.fromHex('#F5F8FF'),
        accent: PdfColor.fromHex('#3B82F6'),
      ),
    ],
    tables: labaRugiExportTables(provider, report, tab),
    logoBytes: logoBytes,
  );
}
