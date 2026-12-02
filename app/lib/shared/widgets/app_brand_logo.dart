import 'package:flutter/material.dart';

/// Logo Piposmart Pro memakai aset sumber beresolusi tinggi.
///
/// Ini sengaja tidak memakai SVG sementara karena path monogram SVG belum
/// merupakan master logo resmi dan menghasilkan bentuk yang berbeda di layar.
class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    required this.width,
    this.height,
    this.alignment = Alignment.center,
  });

  final double width;
  final double? height;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/asset_piposmartPro/logos/logo_piposmart_pro_splash.webp',
      width: width,
      height: height,
      fit: BoxFit.contain,
      alignment: alignment,
    );
  }
}
