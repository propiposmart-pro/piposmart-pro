import 'dart:convert';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';

class OmsetExportDialog extends StatelessWidget {
  const OmsetExportDialog({super.key});

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    backgroundColor: Colors.white,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.black54,
                ),
              ),
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppPalette.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.upload_file_rounded,
              color: AppPalette.primary,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Export Laporan',
            style: TextStyle(
              fontSize: 17,
              fontWeight: AppFont.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih format export laporan',
            style: TextStyle(fontSize: 12, color: Colors.black45),
          ),
          const SizedBox(height: 22),
          _ExportButton(
            label: 'Export Excel (.xlsx)',
            icon: Icons.table_chart_outlined,
            iconColor: const Color(0xFF10B981),
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(height: 10),
          _ExportButton(
            label: 'Export PDF',
            icon: Icons.picture_as_pdf_outlined,
            iconColor: AppPalette.primary,
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}

class _ExportButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _ExportButton({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: iconColor),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: AppFont.w600,
          color: Colors.black87,
        ),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color(0xFFEEEEEE)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.center,
      ),
    ),
  );
}
