import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';

import 'auth_theme.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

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
          backgroundColor: AppPalette.primaryDeep,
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
          0.55,
          curve: Curves.easeOutCubic,
        ).transform(progress);
        final check = const Interval(
          0.48,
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
                    offset: Offset(-42 * (1 - entrance), 0),
                    child: Transform.rotate(
                      angle: -0.20 * (1 - entrance),
                      child: mascot,
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 12,
                  child: Opacity(
                    opacity: check,
                    child: Transform.scale(
                      scale: 0.75 + 0.25 * check,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                        child: Center(
                          child: CustomPaint(
                            size: const Size.square(26),
                            painter: _SuccessCheckPainter(check),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Image.asset(
        MascotAssets.wavingAssistant,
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
                foregroundColor: AppPalette.primaryDeep,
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

class _SuccessCheckPainter extends CustomPainter {
  const _SuccessCheckPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.52)
      ..lineTo(size.width * 0.42, size.height * 0.75)
      ..lineTo(size.width * 0.83, size.height * 0.30);
    final stroke = path.computeMetrics().first;
    canvas.drawPath(
      stroke.extractPath(0, stroke.length * progress),
      Paint()
        ..color = AppPalette.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SuccessCheckPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
