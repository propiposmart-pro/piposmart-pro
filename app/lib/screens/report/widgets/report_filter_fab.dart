import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Tombol filter seragam untuk semua laporan: kotak merah di pojok kanan
/// bawah dengan titik penanda saat filter aktif.
class ReportFilterFab extends StatelessWidget {
  final VoidCallback onPressed;
  final bool active;
  final String heroTag;

  const ReportFilterFab({
    super.key,
    required this.onPressed,
    required this.heroTag,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: heroTag,
      onPressed: onPressed,
      backgroundColor: AppPalette.primary,
      foregroundColor: Colors.white,
      child: Badge(
        isLabelVisible: active,
        backgroundColor: Colors.white,
        smallSize: 9,
        child: const Icon(Icons.tune_rounded),
      ),
    );
  }
}
