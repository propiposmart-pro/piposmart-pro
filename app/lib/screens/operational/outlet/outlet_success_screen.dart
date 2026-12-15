import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/ceremonial_success_screen.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

/// Layar sukses khusus pembuatan outlet.
/// Tampilan: header merah melengkung dengan ribbon, maskot yang memancar,
/// dan kartu tiket putih bergerigi (gaya referensi) berisi detail outlet.
class OutletSuccessScreen extends StatefulWidget {
  const OutletSuccessScreen({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.onPrimary,
    required this.chips,
    this.mascotAsset = MascotAssets.outletSuccess,
    this.soundAsset,
    this.playSound = true,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final List<CelebrationChipData> chips;
  final String mascotAsset;
  final String? soundAsset;
  final bool playSound;

  @override
  State<OutletSuccessScreen> createState() => _OutletSuccessScreenState();
}

class _OutletSuccessScreenState extends State<OutletSuccessScreen>
    with TickerProviderStateMixin {
  static const _confettiColors = [
    AppPalette.primary,
    AppPalette.primaryAccent,
    AppPalette.primaryBorderStrong,
    Colors.white,
  ];

  late final AnimationController _intro;
  late final AnimationController _bob;
  late final AnimationController _spin;
  late final ConfettiController _burst;
  late final ConfettiController _sideLeft;
  late final ConfettiController _sideRight;
  late final AudioPlayer _audioPlayer;

  late final Animation<double> _headerFade;
  late final Animation<double> _ticketFade;
  late final Animation<Offset> _ticketSlide;
  late final Animation<double> _mascotPop;
  late final Animation<double> _bobOffset;
  late final Animation<double> _contentFade;
  late final Animation<double> _buttonFade;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _burst = ConfettiController(duration: const Duration(milliseconds: 1500));
    _sideLeft = ConfettiController(
      duration: const Duration(milliseconds: 1600),
    );
    _sideRight = ConfettiController(
      duration: const Duration(milliseconds: 1600),
    );
    _audioPlayer = AudioPlayer();

    _headerFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.3, curve: Curves.easeOut),
    );
    _ticketFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.2, 0.55, curve: Curves.easeOut),
    );
    _ticketSlide = Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _intro,
            curve: const Interval(0.2, 0.65, curve: Curves.easeOutBack),
          ),
        );
    _mascotPop = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.3, 0.85, curve: Curves.elasticOut),
    );
    _bobOffset = Tween<double>(
      begin: 0,
      end: -8,
    ).animate(CurvedAnimation(parent: _bob, curve: Curves.easeInOutSine));
    _contentFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.5, 0.8, curve: Curves.easeOut),
    );
    _buttonFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.8, 1.0, curve: Curves.easeOut),
    );

    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _bob.repeat(reverse: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _burst.play();
      _sideLeft.play();
      _sideRight.play();
      _playSound();
      CustomToast.show(
        context,
        message: widget.badge,
        icon: Icons.check_circle_rounded,
      );
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _burst.dispose();
    _sideLeft.dispose();
    _sideRight.dispose();
    _bob.dispose();
    _spin.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _playSound() async {
    final soundAsset = widget.soundAsset;
    if (!widget.playSound || soundAsset == null || soundAsset.trim().isEmpty) {
      return;
    }
    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      await _audioPlayer.play(
        AssetSource(soundAsset.replaceFirst('assets/', '')),
      );
    } catch (e) {
      debugPrint('🔇 Outlet success sound playback failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final headerHeight = size.height * 0.46;
    const ticketOverlap = 72.0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Header merah melengkung dengan ribbon dan maskot
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerHeight,
            child: FadeTransition(
              opacity: _headerFade,
              child: ClipPath(
                clipper: const _ArcHeaderClipper(),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppPalette.primaryDeep, AppPalette.primary],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        Expanded(child: Center(child: _buildMascot())),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Kartu tiket putih bergerigi
          Positioned(
            top: headerHeight - ticketOverlap,
            left: 20,
            right: 20,
            child: FadeTransition(
              opacity: _ticketFade,
              child: SlideTransition(
                position: _ticketSlide,
                child: CustomPaint(
                  painter: const _TicketPainter(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                    child: FadeTransition(
                      opacity: _contentFade,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppPalette.ink,
                                fontSize: 24,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppPalette.muted,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            const _DashedDivider(),
                            const SizedBox(height: 16),
                            for (final chip in widget.chips) ...[
                              _DetailRow(icon: chip.icon, text: chip.text),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Tombol utama di bawah
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: FadeTransition(
              opacity: _buttonFade,
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: widget.onPrimary,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    widget.primaryLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Confetti merah-putih
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                children: [
                  Align(
                    alignment: const Alignment(0, -0.6),
                    child: ConfettiWidget(
                      confettiController: _burst,
                      blastDirectionality: BlastDirectionality.explosive,
                      shouldLoop: false,
                      colors: _confettiColors,
                      emissionFrequency: 0.05,
                      numberOfParticles: 40,
                      maxBlastForce: 60,
                      minBlastForce: 30,
                      gravity: 0.2,
                      minimumSize: const Size(8, 10),
                      maximumSize: const Size(14, 16),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(-1.05, -0.5),
                    child: ConfettiWidget(
                      confettiController: _sideLeft,
                      blastDirectionality: BlastDirectionality.directional,
                      blastDirection: -0.6,
                      shouldLoop: false,
                      colors: _confettiColors,
                      emissionFrequency: 0.08,
                      numberOfParticles: 16,
                      maxBlastForce: 30,
                      minBlastForce: 16,
                      gravity: 0.26,
                      minimumSize: const Size(7, 9),
                      maximumSize: const Size(13, 15),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(1.05, -0.5),
                    child: ConfettiWidget(
                      confettiController: _sideRight,
                      blastDirectionality: BlastDirectionality.directional,
                      blastDirection: -2.5,
                      shouldLoop: false,
                      colors: _confettiColors,
                      emissionFrequency: 0.08,
                      numberOfParticles: 16,
                      maxBlastForce: 30,
                      minBlastForce: 16,
                      gravity: 0.26,
                      minimumSize: const Size(7, 9),
                      maximumSize: const Size(13, 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMascot() {
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cahaya lembut di belakang maskot agar menyatu dengan latar
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.28),
                  Colors.white.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          // Bintang belakang berputar searah jarum jam
          AnimatedBuilder(
            animation: _spin,
            builder: (context, child) => Transform.rotate(
              angle: _spin.value * 2 * math.pi,
              child: child,
            ),
            child: CustomPaint(
              size: const Size(200, 200),
              painter: _StarPainter(
                color: Colors.white.withValues(alpha: 0.12),
                points: 9,
              ),
            ),
          ),
          // Bintang depan berputar berlawanan arah, sedikit lebih lambat
          AnimatedBuilder(
            animation: _spin,
            builder: (context, child) => Transform.rotate(
              angle: -_spin.value * 2 * math.pi * 0.6,
              child: child,
            ),
            child: CustomPaint(
              size: const Size(180, 180),
              painter: _StarPainter(
                color: Colors.white.withValues(alpha: 0.08),
                points: 8,
              ),
            ),
          ),
          ScaleTransition(
            scale: _mascotPop,
            child: AnimatedBuilder(
              animation: _bobOffset,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _bobOffset.value),
                child: child,
              ),
              child: SizedBox(
                width: 230,
                height: 230,
                child: Image.asset(
                  widget.mascotAsset,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bintang bersudut banyak dengan sudut sedikit membulat.
class _StarPainter extends CustomPainter {
  const _StarPainter({required this.color, required this.points});

  final Color color;
  final int points;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2;
    final inner = outer * 0.84;
    final path = Path();
    final count = points * 2;
    for (var i = 0; i < count; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -math.pi / 2 + i * math.pi / points;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();

    final paint = Paint()..color = color;
    canvas.drawPath(path, paint);
    // Garis tipis dengan sudut membulat untuk melembutkan ujung bintang
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.points != points;
}

class _ArcHeaderClipper extends CustomClipper<Path> {
  const _ArcHeaderClipper();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 40)
      ..quadraticBezierTo(size.width / 2, size.height + 36, 0, size.height - 40)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Kartu tiket: putih dengan takik setengah lingkaran di kiri-kanan.
class _TicketPainter extends CustomPainter {
  const _TicketPainter();

  static const _radius = 24.0;
  static const _notchRadius = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(_radius),
        ),
      );
    final notchY = size.height * 0.42;
    final notches = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(0, notchY), radius: _notchRadius),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width, notchY),
          radius: _notchRadius,
        ),
      );
    final ticket = Path.combine(PathOperation.difference, body, notches);

    canvas.drawShadow(ticket, Colors.black.withValues(alpha: 0.25), 10, false);
    canvas.drawPath(ticket, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _TicketPainter oldDelegate) => false;
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter()),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppPalette.primaryBorderStrong
      ..strokeWidth = 1.2;
    const dash = 6.0;
    const gap = 5.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) => false;
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: AppPalette.primarySoft,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: AppPalette.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppPalette.ink,
              fontSize: 14,
              fontWeight: AppFont.w600,
            ),
          ),
        ),
      ],
    );
  }
}
