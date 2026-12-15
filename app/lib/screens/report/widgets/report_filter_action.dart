import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Tombol filter laporan di app bar (ikon di kanan atas), menggantikan
/// tombol mengambang di pojok kanan bawah. Titik penanda muncul saat
/// filter aktif.
class ReportFilterAction extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool active;

  const ReportFilterAction({
    super.key,
    required this.onPressed,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Filter',
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: active,
        backgroundColor: AppPalette.primary,
        smallSize: 8,
        child: const Icon(Icons.tune_rounded, color: AppPalette.primary),
      ),
    );
  }
}
