import 'package:flutter/material.dart';

class AppPalette {
  const AppPalette._();

  static const primary = Color(0xFFC91C39);
  static const primaryDeep = Color(0xFF90142E);
  static const primaryWarm = Color(0xFFBA2146);
  static const primaryAccent = Color(0xFFE05D77);
  static const primarySoft = Color(0xFFFFEEF1);
  static const primaryPale = Color(0xFFFFF7F8);
  static const primaryBorder = Color(0xFFFFD7E0);
  static const primaryBorderStrong = Color(0xFFF9B5C4);

  static const heroShadow = Color(0xFF5F102D);
  // Warna dasar hero gelap. Alias ini dipakai oleh layar membership dan
  // komponen hero lain agar tidak mendefinisikan warna merek sendiri.
  static const heroDark = primaryDeep;
  static const splashHighlight = Color(0xFFAC2040);
  static const splashShadow = Color(0xFF73112C);

  static const ink = Color(0xFF2C3E50);
  static const muted = Color(0xFF8B98A8);
  static const surface = Color(0xFFF8FAFC);

  static const danger = Color(0xFFE03131);
  static const warning = Color(0xFFFFA12B);
  static const success = Color(0xFF15B86A);
  static const info = Color(0xFF31B8EF);

  static final primaryHex = _toHex(primary);
  static final primaryDeepHex = _toHex(primaryDeep);
  static final primaryAccentHex = _toHex(primaryAccent);
  static final primarySoftHex = _toHex(primarySoft);
  static final primaryPaleHex = _toHex(primaryPale);
  static final primaryBorderHex = _toHex(primaryBorder);

  static String _toHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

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
