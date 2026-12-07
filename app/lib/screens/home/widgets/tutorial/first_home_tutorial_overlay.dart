import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class TutorialStepData {
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;

  const TutorialStepData({
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
  });
}

class FirstHomeTutorialOverlay extends StatefulWidget {
  final List<TutorialStepData> steps;
  final Future<void> Function() onCompleted;

  const FirstHomeTutorialOverlay({
    super.key,
    required this.steps,
    required this.onCompleted,
  });

  @override
  State<FirstHomeTutorialOverlay> createState() =>
      _FirstHomeTutorialOverlayState();
}

class _FirstHomeTutorialOverlayState extends State<FirstHomeTutorialOverlay>
    with SingleTickerProviderStateMixin {
  static const _primary = AppPalette.primary;
  static const _ink = Color(0xFF253040);
  static const _body = Color(0xFF64707F);
  static const _cardWidth = 328.0;
  static const _cardHeight = 260.0;
  static const _stepSlide = 0.14;
  static const _holeDuration = Duration(milliseconds: 420);

  /// Drives the entry (forward) and exit (reverse) of the whole overlay.
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _entry,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  int _index = 0;
  bool _forward = true;
  bool _closing = false;
  Rect? _targetRect;

  TutorialStepData get _step => widget.steps[_index];
  bool get _isLast => _index == widget.steps.length - 1;
  bool get _isFirst => _index == 0;

  @override
  void initState() {
    super.initState();
    _entry.forward();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant FirstHomeTutorialOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleMeasure();
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateTargetRect());
  }

  void _updateTargetRect() {
    if (!mounted) return;
    final targetContext = _step.targetKey.currentContext;
    if (targetContext == null) return;

    final renderBox = targetContext.findRenderObject();
    if (renderBox is! RenderBox || !renderBox.hasSize) return;

    final offset = renderBox.localToGlobal(Offset.zero);
    final rect = (offset & renderBox.size).inflate(10);
    // Keep the previous hole until the new target is measured, so the
    // spotlight glides to the next target instead of blinking out.
    if (rect != _targetRect) {
      setState(() => _targetRect = rect);
    }
  }

  Future<void> _next() async {
    if (_closing) return;
    HapticFeedback.lightImpact();
    if (_isLast) {
      await _close();
      return;
    }

    setState(() {
      _forward = true;
      _index++;
    });
    _scheduleMeasure();
  }

  void _back() {
    if (_isFirst || _closing) return;
    HapticFeedback.lightImpact();
    setState(() {
      _forward = false;
      _index--;
    });
    _scheduleMeasure();
  }

  Future<void> _close() async {
    _closing = true;
    await _entry.reverse();
    if (!mounted) return;
    await widget.onCompleted();
    // The parent normally removes this overlay. If it did not, bring it back.
    if (mounted) {
      _closing = false;
      _entry.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final safe = MediaQuery.of(context).padding;

    return Positioned.fill(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_isFirst) _back();
        },
        child: Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: _curve,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => HapticFeedback.selectionClick(),
                    child: TweenAnimationBuilder<Rect?>(
                      // TweenAnimationBuilder requires a non-null tween end;
                      // _HoleTween is a RectTween (Tween<Rect?>), so keep Rect?.
                      tween: _HoleTween(end: _targetRect ?? Rect.zero),
                      duration: _holeDuration,
                      curve: Curves.easeInOutCubic,
                      builder: (context, rect, _) => CustomPaint(
                        painter: _CoachmarkPainter(targetRect: rect),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              _buildCard(size, safe),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard(Size screenSize, EdgeInsets safe) {
    final targetRect = _targetRect;
    final availableWidth = screenSize.width - 32;
    final width = availableWidth < _cardWidth ? availableWidth : _cardWidth;
    final left = ((screenSize.width - width) / 2).clamp(16.0, screenSize.width);

    double top;
    if (targetRect == null) {
      top = safe.top + 88;
    } else {
      final spaceBelow = screenSize.height - targetRect.bottom - safe.bottom;
      final preferredBelow = targetRect.bottom + 24;
      final preferredAbove = targetRect.top - _cardHeight - 24;
      top = spaceBelow > _cardHeight + 24
          ? preferredBelow
          : preferredAbove.clamp(
              safe.top + 18,
              screenSize.height - _cardHeight,
            );
    }

    // AnimatedPositioned glides the card to the next target; the fade/slide/
    // scale wrapper handles the overlay's entry and exit.
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      left: left,
      top: top,
      width: width,
      child: FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(_curve),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(_curve),
            child: _card(),
          ),
        ),
      ),
    );
  }

  Widget _card() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFF1F3F6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33320A16),
            blurRadius: 36,
            spreadRadius: -4,
            offset: Offset(0, 16),
          ),
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Content changes per step: height animates, content slides/fades.
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topLeft,
                children: [...previous, ?current],
              ),
              transitionBuilder: _stepTransition,
              child: SizedBox(
                key: ValueKey<int>(_index),
                width: double.infinity,
                child: _stepContent(),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _controls(),
        ],
      ),
    );
  }

  /// Incoming content slides in from the direction of travel; outgoing
  /// content slides out the opposite way. Both fade.
  Widget _stepTransition(Widget child, Animation<double> animation) {
    final incoming = child.key == ValueKey<int>(_index);
    final dx = (incoming == _forward) ? _stepSlide : -_stepSlide;
    final slide = animation
        .drive(CurveTween(curve: Curves.easeOutCubic))
        .drive(Tween<Offset>(begin: Offset(dx, 0), end: Offset.zero));
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: slide, child: child),
    );
  }

  Widget _stepContent() {
    final step = _step;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppPalette.primarySoft, AppPalette.primaryBorder],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(step.icon, color: _primary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Panduan Awal',
                          style: TextStyle(
                            color: _primary,
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      Text(
                        '${_index + 1}/${widget.steps.length}',
                        style: TextStyle(
                          color: AppPalette.muted,
                          fontSize: 11,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: AppFont.w900,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          step.description,
          style: const TextStyle(
            color: _body,
            fontSize: 13.5,
            fontWeight: AppFont.w500,
            height: 1.55,
          ),
        ),
      ],
    );
  }

  Widget _controls() {
    return Row(
      children: [
        ...List.generate(widget.steps.length, (dotIndex) {
          final active = dotIndex == _index;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.only(right: 6),
            width: active ? 24 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: active ? _primary : AppPalette.primaryBorder,
              borderRadius: BorderRadius.circular(20),
            ),
          );
        }),
        const Spacer(),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerRight,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: _isFirst
                ? const SizedBox.shrink(key: ValueKey<String>('no-back'))
                : Row(
                    key: const ValueKey<String>('back'),
                    mainAxisSize: MainAxisSize.min,
                    children: [_backButton(), const SizedBox(width: 8)],
                  ),
          ),
        ),
        _nextButton(),
      ],
    );
  }

  Widget _backButton() {
    return Material(
      color: const Color(0xFFF2F4F7),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: _back,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Text(
            'Kembali',
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: Color(0xFF5B6675),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nextButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: _primary,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: _next,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: animation.drive(
                    Tween<Offset>(
                      begin: const Offset(0, 0.35),
                      end: Offset.zero,
                    ),
                  ),
                  child: child,
                ),
              ),
              child: Text(
                _isLast ? 'Mulai' : 'Lanjut',
                key: ValueKey<bool>(_isLast),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tweens the spotlight rect. When there was no previous hole, it appears at
/// its final size instead of growing out of the origin corner.
class _HoleTween extends RectTween {
  _HoleTween({super.end});

  @override
  Rect? lerp(double t) => Rect.lerp(begin ?? end, end, t);
}

class _CoachmarkPainter extends CustomPainter {
  final Rect? targetRect;

  _CoachmarkPainter({required this.targetRect});

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());

    // Background gelap semi-transparan
    canvas.drawRect(bounds, Paint()..color = const Color(0xCC000000));

    final rect = targetRect;
    if (rect != null) {
      // Bolong transparan — tidak ada efek tambahan
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(35)),
        Paint()..blendMode = ui.BlendMode.clear,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CoachmarkPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect;
  }
}
