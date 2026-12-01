import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';

import 'auth_theme.dart';

class RegistrationSuccessScreen extends StatelessWidget {
  const RegistrationSuccessScreen({super.key, required this.onPrimary});

  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    return withAuthTheme(
      context,
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: AppScaffold(
          backgroundColor: const Color(0xFF90142E),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 48)
                          .clamp(0.0, double.infinity)
                          .toDouble(),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.center,
                          child: Image.asset(
                            'assets/asset_piposmartPro/logos/logo_piposmart_pro_splash.webp',
                            width: 156,
                            semanticLabel: 'Piposmart Pro',
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildCelebration(context),
                        const SizedBox(height: 12),
                        _buildConfirmation(),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCelebration(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1200),
      builder: (context, progress, mascot) {
        final entrance = const Interval(
          0,
          0.40,
          curve: Curves.easeOutCubic,
        ).transform(progress);
        final check = const Interval(
          0.70,
          1,
          curve: Curves.easeOutCubic,
        ).transform(progress);
        return Center(
          child: SizedBox.square(
            dimension: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 172,
                  height: 172,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.09),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                ),
                Opacity(
                  opacity: entrance,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - entrance)),
                    child: Transform.scale(
                      scale: 0.82 + 0.18 * entrance,
                      child: mascot,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _SuccessOrbitPainter(progress)),
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 12,
                  child: Transform.scale(
                    scale: check,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                      child: const Icon(Icons.check_rounded, color: authRed),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Image.asset(
        'assets/asset_piposmartPro/mascots/Flying red-caped P mascot-6.png',
        width: 192,
        height: 192,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }

  Widget _buildConfirmation() {
    return Column(
      children: [
        Semantics(
          header: true,
          child: const Text(
            'Akun siap!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 34,
              height: 1.1,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPrimary,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF90142E),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              iconAlignment: IconAlignment.end,
              label: const Text('Masuk'),
            ),
          ),
        ),
      ],
    );
  }
}

class _SuccessOrbitPainter extends CustomPainter {
  const _SuccessOrbitPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.15 || progress >= 1) return;

    final sweep = const Interval(
      0.15,
      0.70,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    final fade = 1 - const Interval(0.70, 1).transform(progress);
    final center = size.center(Offset.zero);
    const radius = 87.0;
    const endAngle = math.pi / 4;
    const startAngle = endAngle - math.pi * 2;
    final sweepAngle = sweep * math.pi * 2;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    const light = Color(0xFFFFD98E);
    final trail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = light.withValues(alpha: fade * 0.9);
    canvas.drawArc(bounds, startAngle, sweepAngle, false, trail);

    final tip = startAngle + sweepAngle;
    final position = center + Offset(math.cos(tip), math.sin(tip)) * radius;
    canvas.drawCircle(
      position,
      8,
      Paint()..color = light.withValues(alpha: fade * 0.22),
    );
    canvas.drawCircle(
      position,
      4,
      Paint()..color = Colors.white.withValues(alpha: fade),
    );
  }

  @override
  bool shouldRepaint(_SuccessOrbitPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
