import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Menampilkan icon layanan/produk. Jika belum ada icon yang dipilih
/// (path kosong), tampilkan placeholder "tanpa icon", bukan icon bawaan.
class LayananIconImage extends StatelessWidget {
  final String path;
  final double? size;
  final Color? placeholderColor;

  const LayananIconImage({
    super.key,
    required this.path,
    this.size,
    this.placeholderColor,
  });

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) {
      return Icon(
        Icons.hide_image_outlined,
        size: size ?? 24,
        color: placeholderColor ?? Colors.grey.shade400,
      );
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(
          Icons.local_laundry_service_outlined,
          size: size ?? 24,
          color: AppPalette.primary,
        ),
      );
    }
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.local_laundry_service_outlined,
        size: size ?? 24,
        color: AppPalette.primary,
      ),
    );
  }
}
