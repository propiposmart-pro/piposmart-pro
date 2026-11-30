import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

class InventoryShimmer extends StatefulWidget {
  const InventoryShimmer({
    super.key,
    this.itemCount = 5,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.compact = false,
  });

  final int itemCount;
  final EdgeInsets padding;
  final bool compact;

  @override
  State<InventoryShimmer> createState() => _InventoryShimmerState();
}

class _InventoryShimmerState extends State<InventoryShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, child) => ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment(-1.8 + _controller.value * 3.6, 0),
        end: Alignment(-.8 + _controller.value * 3.6, 0),
        colors: const [Color(0xFFE9EDF1), Colors.white, Color(0xFFE9EDF1)],
      ).createShader(bounds),
      child: child,
    ),
    child: ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: widget.itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        height: widget.compact ? 64 : 82,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEDF0F3)),
        ),
        child: Row(
          children: [
            _box(widget.compact ? 38 : 46, widget.compact ? 38 : 46, 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _box(double.infinity, 13, 5),
                  const SizedBox(height: 9),
                  FractionallySizedBox(
                    widthFactor: .58,
                    child: _box(double.infinity, 10, 5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            _box(42, 12, 5),
          ],
        ),
      ),
    ),
  );

  static Widget _box(double width, double height, double radius) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE9EDF1),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class InventoryShimmerBox extends StatefulWidget {
  const InventoryShimmerBox({
    super.key,
    this.width = 22,
    this.height = 22,
    this.color = const Color(0xFFFFD8CC),
  });

  final double width;
  final double height;
  final Color color;

  @override
  State<InventoryShimmerBox> createState() => _InventoryShimmerBoxState();
}

class _InventoryShimmerBoxState extends State<InventoryShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: .35, end: 1).animate(_controller),
    child: Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.height / 2),
      ),
    ),
  );
}

class InventoryEmptyState extends StatelessWidget {
  const InventoryEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: AppPalette.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: AppPalette.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppPalette.muted,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    ),
  );
}
