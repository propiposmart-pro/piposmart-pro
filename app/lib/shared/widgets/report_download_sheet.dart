import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

import 'app_asset_image.dart';

const _pdfIcon = 'assets/asset_piposmartPro/icons/icon_export_pdf.webp';
const _excelIcon = 'assets/asset_piposmartPro/icons/icon_export_excel.webp';

/// Sheet pilihan format export ("Export Laporan"): PDF dan Excel.
/// [description] dipertahankan untuk kompatibilitas pemanggil, tetapi tidak
/// lagi ditampilkan agar sesuai tampilan ringkas.
class ReportDownloadSheet extends StatelessWidget {
  final bool isExporting;
  final String description;
  final VoidCallback onExportPdf;
  final VoidCallback? onExportExcel;
  final Widget? filter;

  const ReportDownloadSheet({
    super.key,
    required this.isExporting,
    required this.description,
    required this.onExportPdf,
    this.onExportExcel,
    this.filter,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Export Laporan',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w700,
                  color: Colors.black87,
                ),
              ),
              if (filter != null) ...[
                const SizedBox(height: 12),
                Material(color: Colors.transparent, child: filter!),
              ],
              const SizedBox(height: 8),
              _ExportOption(
                icon: _pdfIcon,
                label: 'Export PDF',
                onTap: isExporting ? null : onExportPdf,
              ),
              if (onExportExcel != null)
                _ExportOption(
                  icon: _excelIcon,
                  label: 'Export Excel',
                  onTap: isExporting ? null : onExportExcel,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportOption extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback? onTap;

  const _ExportOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            AppAssetImage(icon, width: 44, height: 44, fit: BoxFit.contain),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: AppFont.w600,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
