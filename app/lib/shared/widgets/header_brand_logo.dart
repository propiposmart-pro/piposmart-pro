import 'package:flutter/material.dart';

/// Logo Piposmart Pro di header halaman tab (Transaksi, Status, Akun).
/// Ukuran & posisi sama di semua tab supaya logo tidak "loncat" saat
/// berpindah halaman.
class HeaderBrandLogo extends StatelessWidget {
  const HeaderBrandLogo({super.key});

  static const double width = 172;
  static const double height = 44;

  /// Jarak logo dari tepi kiri layar.
  static const double leftInset = 20;

  /// Tinggi baris logo (sama dengan tinggi AppBar standar).
  static const double rowHeight = kToolbarHeight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Image.asset(
        'assets/asset_piposmartPro/logos/logo_piposmart_pro_wordmark.webp',
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
      ),
    );
  }
}
