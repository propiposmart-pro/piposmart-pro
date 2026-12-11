import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Judul section dengan keterangan jumlah di sisi kanan.
class LoyaltySectionTitle extends StatelessWidget {
  final String title;
  final String trailing;

  const LoyaltySectionTitle({
    super.key,
    required this.title,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
        Text(
          trailing,
          style: const TextStyle(fontSize: 11, color: AppPalette.muted),
        ),
      ],
    );
  }
}
