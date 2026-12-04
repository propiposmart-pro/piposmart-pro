import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/core/utils/sales_report_pdf_builder.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/report/omset/sales_export_data.dart';

/// Ekspor PDF Laporan Penjualan dari data yang sudah dimuat.
Future<void> exportSalesPdf(
  BuildContext context, {
  required SalesExportData data,
  required String start,
  required String end,
  required String filterLabel,
  required Uint8List? logoBytes,
}) async {
  final outlet = context.read<AppProvider>().outlet;
  final periodLabel = ReportExportBuilder.formatDateRange(start, end);
  final bytes = await SalesReportPdfBuilder.build(
    SalesPdfInput(
      outletName: outlet?.nama ?? 'Outlet',
      outletPhone: outlet?.noHp ?? '-',
      outletAddress: outlet?.alamat ?? '-',
      periodLabel: periodLabel,
      filterLabel: filterLabel,
      summary: data.summary,
      transactions: data.transactions,
      logoBytes: logoBytes,
    ),
  );
  if (!context.mounted) return;
  await ReportExportService.exportPdfBytes(
    context: context,
    bytes: bytes,
    fileName:
        'laporan_penjualan_${ReportExportBuilder.formatFileDate(start)}_sd_${ReportExportBuilder.formatFileDate(end)}.pdf',
    shareTitle: 'Laporan Penjualan $periodLabel',
  );
}

/// Ekspor Excel Laporan Penjualan dari data yang sudah dimuat.
Future<void> exportSalesExcel(
  BuildContext context, {
  required SalesExportData data,
  required String start,
  required String end,
  required String filterLabel,
}) async {
  final periodLabel = ReportExportBuilder.formatDateRange(start, end);
  final document = buildSalesExcelDocument(
    data: data,
    periodLabel: periodLabel,
    filterLabel: filterLabel,
  );
  await ReportExportService.exportExcel(
    context: context,
    document: document,
    fileName:
        'laporan_penjualan_${ReportExportBuilder.formatFileDate(start)}_sd_${ReportExportBuilder.formatFileDate(end)}.xlsx',
    shareTitle: 'Laporan Penjualan $periodLabel',
  );
}
