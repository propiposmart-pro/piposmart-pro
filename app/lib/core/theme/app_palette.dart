import 'package:flutter/material.dart';

/// Design token warna Piposmart Pro (merah marun).
///
/// Pakai token ini, jangan menulis `Color(0x...)` langsung di layar, supaya
/// branding cukup diubah di satu tempat. Turunan dari layar auth:
/// `primaryDeep` = warna utama brand, `primary` = tombol/aksen.
class AppPalette {
  const AppPalette._();

  /// Latar hero gelap (header auth, paywall).
  static const heroDark = Color(0xFF5F102D);

  static const primary = Color(0xFFC91C39);
  static const primaryDeep = Color(0xFF90142E);
  static const primaryWarm = Color(0xFFE2445C);
  static const primaryAccent = Color(0xFFEF6B7E);
  static const primarySoft = Color(0xFFFFEBEF);
  static const primaryPale = Color(0xFFFFF6F8);
  static const primaryBorder = Color(0xFFF7CCD4);
  static const primaryBorderStrong = Color(0xFFF0A9B6);

  static const ink = Color(0xFF10192D);
  static const muted = Color(0xFF6B7A90);
  static const surface = Color(0xFFF5F7FA);

  static const danger = Color(0xFFE03131);
  static const warning = Color(0xFFFFA12B);
  static const success = Color(0xFF15B86A);
  static const info = Color(0xFF31B8EF);

  static const primaryHex = '#C91C39';
  static const primaryDeepHex = '#90142E';
  static const primaryAccentHex = '#EF6B7E';
  static const primarySoftHex = '#FFEBEF';
  static const primaryPaleHex = '#FFF6F8';
  static const primaryBorderHex = '#F7CCD4';

  static const brandGradient = [primary, primaryWarm];
  static const heroGradient = [primaryDeep, primary];
  static const softGradient = [primarySoft, primaryPale];
}

class AppShadows {
  const AppShadows._();

  static const card = [
    BoxShadow(color: Color(0x0A000000), blurRadius: 14, offset: Offset(0, 6)),
  ];

  static const cardSoft = [
    BoxShadow(color: Color(0x08000000), blurRadius: 12, offset: Offset(0, 4)),
  ];

  static List<BoxShadow> colored(Color color) => [
    BoxShadow(
      color: color.withValues(alpha: 0.18),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];
}

class AppBorders {
  const AppBorders._();

  static final card = Border.all(color: const Color(0xFFEDEFF3), width: 1.2);
}

class AppBorderSides {
  const AppBorderSides._();

  static const card = BorderSide(color: Color(0xFFEDEFF3), width: 1.2);
}

class AppDecorations {
  const AppDecorations._();

  static BoxDecoration card({
    double radius = 16,
    List<BoxShadow>? shadow,
    Border? border,
    Color color = Colors.white,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: border ?? AppBorders.card,
      boxShadow: shadow ?? AppShadows.cardSoft,
    );
  }
}
