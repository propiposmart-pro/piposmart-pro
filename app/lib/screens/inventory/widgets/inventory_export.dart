import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';

bool _exporting = false;

String _formatQuantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

/// Popup "Export Laporan" (PDF / Excel) untuk data inventory.
Future<void> showInventoryExportDialog(BuildContext context) async {
  if (context.read<InventoryProvider>().items.isEmpty) {
    CustomToast.show(
      context,
      message: 'Belum ada data inventory untuk diexport',
      isError: true,
    );
    return;
  }
  final pdf = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      Widget option(bool isPdf) => InkWell(
        onTap: () => Navigator.pop(ctx, isPdf),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isPdf
                      ? const Color(0xFFFFE3E6)
                      : const Color(0xFFD3F9E0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isPdf
                      ? Icons.picture_as_pdf_outlined
                      : Icons.table_chart_outlined,
                  size: 18,
                  color: isPdf ? AppPalette.danger : const Color(0xFF1E9E4A),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                isPdf ? 'Export PDF' : 'Export Excel',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: AppFont.w600,
                  color: Color(0xFF1F2933),
                ),
              ),
            ],
          ),
        ),
      );
      return Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Export Laporan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                  color: Color(0xFF1F2933),
                ),
              ),
              const SizedBox(height: 6),
              option(true),
              option(false),
            ],
          ),
        ),
      );
    },
  );
  if (pdf == null || !context.mounted) return;
  await exportInventoryReport(context, pdf: pdf);
}

Future<void> exportInventoryReport(
  BuildContext context, {
  required bool pdf,
}) async {
  if (_exporting) return;
  _exporting = true;
  try {
    final provider = context.read<InventoryProvider>();
    // Refresh first so the export is not built from stale screen data.
    await provider.fetchOverview();
    if (!context.mounted) return;
    if (provider.error != null) {
      CustomToast.show(
        context,
        message: 'Data inventory terbaru gagal dimuat',
        isError: true,
      );
      return;
    }
    if (provider.items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data inventory untuk diexport',
        isError: true,
      );
      return;
    }
    final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
    if (!context.mounted) return;
    final document = _buildInventoryExport(provider, logo);
    final date = ReportExportBuilder.formatFileDate(DateTime.now());
    if (pdf) {
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName: 'inventory_$date.pdf',
        shareTitle: 'Data Inventory Piposmart Pro',
      );
    } else {
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName: 'inventory_$date.xlsx',
        shareTitle: 'Data Inventory Piposmart Pro',
      );
    }
  } catch (error) {
    if (context.mounted) {
      CustomToast.show(
        context,
        message: 'Gagal export inventory. Silakan coba lagi.',
        isError: true,
      );
    }
  } finally {
    _exporting = false;
  }
}

ReportPdfDocument _buildInventoryExport(
  InventoryProvider provider,
  Uint8List? logo,
) {
  String statusOf(Map<String, dynamic> item) {
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    if (stock <= 0) return 'Habis';
    if (stock <= minimum) return 'Hampir Habis';
    return 'Aman';
  }

  String movementLabel(Map<String, dynamic> item) {
    return switch (item['last_movement_type']?.toString()) {
      'initial' => 'Stok Awal',
      'in' => 'Penambahan',
      'out' => 'Pengurangan',
      'set' || 'opname' => 'Penyesuaian',
      _ => '-',
    };
  }

  String movementAmount(Map<String, dynamic> item) {
    final inputQuantity =
        (item['last_input_quantity'] as num?)?.toDouble() ?? 0;
    final inputUnit = item['last_input_unit']?.toString() ?? '';
    if (inputQuantity > 0 && inputUnit.isNotEmpty) {
      final sign = item['last_movement_type']?.toString() == 'out' ? '-' : '+';
      return '$sign${_formatQuantity(inputQuantity)} $inputUnit';
    }
    final before = (item['last_stock_before'] as num?)?.toDouble();
    final after = (item['last_stock_after'] as num?)?.toDouble();
    if (before == null || after == null) return '-';
    final delta = after - before;
    final prefix = delta > 0 ? '+' : '';
    return '$prefix${_formatQuantity(delta)} ${item['unit'] ?? ''}';
  }

  final rows = provider.items.asMap().entries.map((entry) {
    final item = entry.value;
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    return [
      '${entry.key + 1}',
      ReportExportBuilder.sanitizeText(item['name']?.toString() ?? ''),
      ReportExportBuilder.sanitizeText(
        item['category_name']?.toString() ?? 'Tanpa kategori',
      ),
      _formatQuantity(stock),
      item['unit']?.toString() ?? '-',
      _formatQuantity(minimum),
      statusOf(item),
      movementLabel(item),
      movementAmount(item),
      ReportExportBuilder.sanitizeText(
        item['pic_name']?.toString() ?? 'Sistem',
      ),
      ReportExportBuilder.formatTableDate(item['updated_at']),
    ];
  }).toList();

  return ReportPdfDocument(
    title: 'Laporan Inventory',
    subtitle: 'Daftar seluruh barang aktif dan posisi stok terbaru di outlet.',
    periodLabel: 'Posisi Inventory',
    generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
    primaryValue: '${provider.totalItems} Barang',
    primaryCaption: 'Total barang aktif',
    metrics: [
      ReportPdfMetric(
        title: 'Total Barang',
        value: '${provider.totalItems}',
        background: PdfColor.fromHex('#FFF1EC'),
        accent: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      ReportPdfMetric(
        title: 'Stok Hampir Habis',
        value: '${provider.lowStock}',
        background: PdfColor.fromHex('#FFF8E8'),
        accent: PdfColor.fromHex('#FFA12B'),
      ),
      ReportPdfMetric(
        title: 'Stok Habis',
        value: '${provider.outOfStock}',
        background: PdfColor.fromHex('#FFF0F0'),
        accent: PdfColor.fromHex('#E03131'),
      ),
    ],
    tables: [
      ReportPdfTable(
        title: 'Daftar Barang Aktif',
        subtitle: '${rows.length} barang diexport',
        headers: const [
          'No',
          'Nama Barang',
          'Kategori',
          'Stok',
          'Satuan',
          'Batas Minimum',
          'Status',
          'Aktivitas Terakhir',
          'Perubahan',
          'Petugas',
          'Diperbarui',
        ],
        rows: rows,
      ),
    ],
    logoBytes: logo,
    landscape: true,
  );
}
