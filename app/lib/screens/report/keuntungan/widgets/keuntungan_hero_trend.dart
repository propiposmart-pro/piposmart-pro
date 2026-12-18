import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';

class KeuntunganHeroTrend extends StatelessWidget {
  final double pct;
  const KeuntunganHeroTrend({required this.pct});

  @override
  Widget build(BuildContext context) {
    final up = pct >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 15,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '${up ? '+' : ''}${pct.toStringAsFixed(1)}%',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: AppFont.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
