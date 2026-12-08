import 'package:flutter/material.dart';

import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';

class FilterLoadingToast extends StatefulWidget {
  const FilterLoadingToast({super.key});

  @override
  State<FilterLoadingToast> createState() => _FilterLoadingToastState();
}

class _FilterLoadingToastState extends State<FilterLoadingToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/asset_piposmartPro/logos/logo_apk_pro_master.png',
          width: 74,
          height: 74,
        ),
        const SizedBox(height: 5),
        AnimatedBuilder(
          animation: _controller,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (index) {
              final distance = (_controller.value * 3 - index).abs();
              final opacity = 1 - distance.clamp(0.0, 1.0) * .65;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Opacity(
                  opacity: opacity,
                  child: const CircleAvatar(
                    radius: 3,
                    backgroundColor: AppPalette.primary,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Mencari data...',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 13,
            fontWeight: AppFont.w800,
          ),
        ),
      ],
    ),
  );
}

OverlayEntry showFilterLoadingToast(BuildContext context) {
  final entry = OverlayEntry(
    builder: (_) => const Positioned.fill(
      child: IgnorePointer(child: Center(child: FilterLoadingToast())),
    ),
  );
  Overlay.of(context).insert(entry);
  return entry;
}

Future<void> runWithFilterLoadingToast(
  BuildContext context,
  Future<void> Function() action,
) async {
  final toast = showFilterLoadingToast(context);
  final startedAt = DateTime.now();
  try {
    await action();
    final remaining = const Duration(milliseconds: 900) -
        DateTime.now().difference(startedAt);
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
  } finally {
    toast.remove();
  }
}
