import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';

class KeuntunganMiniTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color color;
  final bool wide;
  final Widget? trailing;
  final VoidCallback? onTap;
  const KeuntunganMiniTile({
    required this.label,
    required this.value,
    this.icon,
    required this.color,
    this.wide = false,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconBox = icon == null
        ? null
        : Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: color),
          );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: AppPalette.muted),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
      ],
    );
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: keuntunganCardDecoration(),
      child: Row(
        children: [
          if (iconBox != null) ...[iconBox, const SizedBox(width: 10)],
          Expanded(child: texts),
          if (trailing != null) trailing!,
        ],
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: card,
      ),
    );
  }
}
