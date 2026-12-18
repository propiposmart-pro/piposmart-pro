import 'package:audioplayers/audioplayers.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class CelebrationChipData {
  const CelebrationChipData({required this.icon, required this.text});

  final IconData icon;
  final String text;
}

class CeremonialSuccessScreen extends StatefulWidget {
  const CeremonialSuccessScreen({
    super.key,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.onPrimary,
    required this.chips,
    this.chipsVertical = false,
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
  final bool chipsVertical;
  final String mascotAsset;
  final String? soundAsset;
  final bool playSound;

  @override
  State<CeremonialSuccessScreen> createState() =>
      _CeremonialSuccessScreenState();
}

class _CeremonialSuccessScreenState extends State<CeremonialSuccessScreen>
    with TickerProviderStateMixin {
  static const _confettiColors = [
    AppPalette.primary,
    AppPalette.primaryAccent,
    AppPalette.primaryBorderStrong,
    Colors.white,
  ];

  late final AnimationController _intro;
  late final AnimationController _ripple;
  late final AnimationController _bob;
  late final ConfettiController _burst;
  late final ConfettiController _sideLeft;
  late final ConfettiController _sideRight;
  late final AudioPlayer _audioPlayer;

  late final Animation<double> _headerFade;
  late final Animation<double> _mascotPop;
  late final Animation<double> _bobOffset;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _chipsFade;
  late final Animation<double> _buttonFade;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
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
    _mascotPop = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.1, 0.7, curve: Curves.elasticOut),
    );
    _bobOffset = Tween<double>(
      begin: 0,
      end: -10,
    ).animate(CurvedAnimation(parent: _bob, curve: Curves.easeInOutSine));
    _textFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.35, 0.6, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _intro,
            curve: const Interval(0.35, 0.65, curve: Curves.easeOutCubic),
          ),
        );
    _chipsFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.55, 0.8, curve: Curves.easeOut),
    );
    _buttonFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.7, 1.0, curve: Curves.easeOut),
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
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _burst.dispose();
    _sideLeft.dispose();
    _sideRight.dispose();
    _bob.dispose();
    _ripple.dispose();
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
      debugPrint('🔇 Success sound playback failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final headerHeight = size.height * 0.5;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Column(
            children: [
              // Header merah dengan maskot
              FadeTransition(
                opacity: _headerFade,
                child: Container(
                  height: headerHeight,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppPalette.primaryDeep, AppPalette.primary],
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(40),
                      bottomRight: Radius.circular(40),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: SizedBox(
                              width: 260,
                              height: 260,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Cincin yang memancar terus
                                  AnimatedBuilder(
                                    animation: _ripple,
                                    builder: (context, _) => Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        for (final offset in [0.0, 0.5])
                                          _ringAt((_ripple.value + offset) % 1),
                                      ],
                                    ),
                                  ),
                                  ScaleTransition(
                                    scale: _mascotPop,
                                    child: AnimatedBuilder(
                                      animation: _bobOffset,
                                      builder: (context, child) =>
                                          Transform.translate(
                                            offset: Offset(0, _bobOffset.value),
                                            child: child,
                                          ),
                                      child: Container(
                                        width: 210,
                                        height: 210,
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.18,
                                              ),
                                              blurRadius: 30,
                                              offset: const Offset(0, 14),
                                            ),
                                          ],
                                        ),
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
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ),
              // Panel isi di bawah header
              Expanded(
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                SlideTransition(
                                  position: _textSlide,
                                  child: FadeTransition(
                                    opacity: _textFade,
                                    child: Column(
                                      children: [
                                        Text(
                                          widget.title,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppPalette.ink,
                                            fontSize: 26,
                                            fontWeight: AppFont.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          widget.subtitle,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AppPalette.muted,
                                            fontSize: 14,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FadeTransition(
                                  opacity: _chipsFade,
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (final chip in widget.chips)
                                        _FeatureChip(
                                          icon: chip.icon,
                                          text: chip.text,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        FadeTransition(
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
                      ],
                    ),
                  ),
                ),
              ),
            ],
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

  Widget _ringAt(double t) {
    final size = 210 + (t * 90);
    final opacity = (1 - t).clamp(0.0, 1.0) * 0.45;
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: opacity),
            width: 3,
          ),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppPalette.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 13,
                fontWeight: AppFont.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
