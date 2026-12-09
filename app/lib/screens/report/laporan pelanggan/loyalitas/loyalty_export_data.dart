import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';

/// Susun dokumen PDF/Excel Laporan Loyalitas Pelanggan.
///
/// [items] sudah diurutkan sesuai filter di layar, jadi isi file sama
/// dengan yang terlihat pengguna.
ReportPdfDocument buildLoyaltyPdfDocument({
  required List<TopCustomerItem> items,
  required TopCustomerPodiumData? data,
  required String periodLabel,
  required DateTime startDate,
  required DateTime endDate,
  Uint8List? logoBytes,
}) {
  final totalNominal = data?.totalNominal ?? 0;
  final totalOrder = data?.totalOrder ?? 0;
  final average = items.isEmpty ? 0.0 : totalNominal / items.length;

  return ReportPdfDocument(
    title: 'Laporan Loyalitas Pelanggan',
    subtitle:
        'Peringkat pelanggan berdasarkan total nominal dan jumlah transaksi pada periode ini.',
    periodLabel: periodLabel,
    rangeLabel: ReportExportBuilder.formatDateRange(startDate, endDate),
    filterLabel: 'Semua Pelanggan',
    generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
    primaryValue: ReportExportBuilder.formatRupiah(totalNominal),
    primaryCaption: 'Total nominal transaksi pelanggan',
    metrics: [
      ReportPdfMetric(
        title: 'Jumlah Pelanggan',
        value: '${data?.totalCustomers ?? items.length} pelanggan',
        background: PdfColor.fromHex(AppPalette.primaryPaleHex),
        accent: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      ReportPdfMetric(
        title: 'Total Transaksi',
        value: '$totalOrder transaksi',
        background: PdfColor.fromHex('#F5F8FF'),
        accent: PdfColor.fromHex('#3B82F6'),
      ),
      ReportPdfMetric(
        title: 'Rata-rata per Pelanggan',
        value: ReportExportBuilder.formatRupiah(average),
        background: PdfColor.fromHex('#F3FBF6'),
        accent: PdfColor.fromHex('#10B981'),
      ),
    ],
    tables: [
      ReportPdfTable(
        title: 'Peringkat Pelanggan',
        subtitle: 'Urut sesuai filter yang dipilih.',
        headers: const [
          'Peringkat',
          'Nama Pelanggan',
          'No. HP',
          'Transaksi',
          'Total Nominal',
        ],
        rows: [
          for (var i = 0; i < items.length; i++)
            [
              '${i + 1}',
              ReportExportBuilder.sanitizeText(
                items[i].nama,
                fallback: 'Tanpa Nama',
              ),
              items[i].noHp.isEmpty ? '-' : items[i].noHp,
              '${items[i].totalOrder}',
              ReportExportBuilder.formatRupiah(items[i].totalNominal),
            ],
        ],
      ),
    ],
    logoBytes: logoBytes,
  );
}

/// Nama file tanpa ekstensi, misalnya `loyalitas_pelanggan_2026-12-01_sd_2026-12-31`.
String loyaltyFileBaseName(DateTime startDate, DateTime endDate) {
  final start = ReportExportBuilder.formatFileDate(startDate);
  final end = ReportExportBuilder.formatFileDate(endDate);
  return 'loyalitas_pelanggan_${start}_sd_$end';
}
