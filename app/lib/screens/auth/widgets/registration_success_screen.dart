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
                          alignment: Alignment.centerLeft,
                          child: Image.asset(
                            'assets/asset_piposmartPro/logos/logo_piposmart_pro_splash.webp',
                            width: 156,
                            semanticLabel: 'Piposmart Pro',
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildConfirmation(context),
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

  Widget _buildConfirmation(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.85, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEF1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: authRed,
                  size: 32,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: const Text(
                'Pendaftaran berhasil',
                style: TextStyle(
                  color: Color(0xFF172338),
                  fontSize: 29,
                  height: 1.15,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Akun Anda sudah siap. Masuk untuk mulai mengelola outlet pertama Anda.',
              style: TextStyle(
                color: Color(0xFF46546A),
                fontSize: 15,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onPrimary,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  backgroundColor: authRed,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 20),
                iconAlignment: IconAlignment.end,
                label: const Text('Masuk ke akun'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
