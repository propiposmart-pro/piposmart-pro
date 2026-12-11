import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';

/// Bagian kiri kartu kupon: tiket dengan takik di sisi kanan,
/// garis putus-putus, dan confetti dekoratif.
class DiskonStub extends StatelessWidget {
  final String potongan;
  final bool active;
  final List<Color> gradient;

  const DiskonStub({
    super.key,
    required this.potongan,
    required this.active,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: const _TicketClipper(),
      child: Container(
        width: 118,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -22, left: -22, child: _glow(74, 0.14)),
            Positioned(bottom: -30, right: -18, child: _glow(84, 0.10)),
            const Positioned(top: 12, right: 12, child: _Confetti(angle: 0.6)),
            const Positioned(
              bottom: 16,
              left: 12,
              child: _Confetti(angle: -0.5),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 12, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'DISKON',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 2.4,
                        fontWeight: AppFont.w800,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        potongan,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: AppFont.w900,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _dashedLine(),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'OFF',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.4,
                          fontWeight: AppFont.w900,
                          color: gradient.first,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }

  Widget _dashedLine() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        9,
        (_) => Container(
          width: 4,
          height: 1.5,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          color: Colors.white.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

class _Confetti extends StatelessWidget {
  final double angle;
  const _Confetti({required this.angle});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: 12,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// Tiket dengan takik setengah lingkaran di tengah sisi kanan.
class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper();

  static const double _r = 9;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h / 2 - _r)
      ..arcToPoint(
        Offset(w, h / 2 + _r),
        radius: const Radius.circular(_r),
        clockwise: false,
      )
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
