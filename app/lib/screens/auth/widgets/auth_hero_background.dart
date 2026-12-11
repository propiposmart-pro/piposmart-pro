import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

class AuthHeroBackground extends CustomPainter {
  const AuthHeroBackground({this.splash = false});

  final bool splash;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      Rect.fromLTWH(0, size.height, size.width, 28),
      Paint()..color = AppPalette.primaryDeep,
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppPalette.primaryDeep,
            AppPalette.heroShadow,
            AppPalette.primaryWarm,
          ],
        ).createShader(bounds),
    );
    if (splash) {
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, -0.05),
            radius: 0.85,
            colors: [
              AppPalette.splashHighlight,
              AppPalette.primaryDeep,
              AppPalette.splashShadow,
            ],
            stops: [0, 0.56, 1],
          ).createShader(bounds),
      );
      return;
    }
    canvas.save();
    canvas.clipRect(bounds);
    for (var index = 0; index < 3; index++) {
      final offset = index * .09;
      final ribbon = Path()
        ..moveTo(size.width * (.26 + offset), size.height)
        ..cubicTo(
          size.width * (.70 + offset),
          size.height * .94,
          size.width * (.86 + offset),
          size.height * .36,
          size.width * (.93 + offset),
          0,
        )
        ..lineTo(size.width * (1.01 + offset), 0)
        ..cubicTo(
          size.width * (.98 + offset),
          size.height * .56,
          size.width * (.78 + offset),
          size.height,
          size.width * (.44 + offset),
          size.height,
        )
        ..close();
      canvas.drawPath(ribbon, Paint()..color = const Color(0x24FF8BA7));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AuthHeroBackground oldDelegate) =>
      oldDelegate.splash != splash;
}
