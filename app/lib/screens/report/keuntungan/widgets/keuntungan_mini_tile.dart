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

  /// Label di kiri dan nominal di kanan dalam satu baris.
  final bool valueRight;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Warna nominal; default ink.
  final Color valueColor;
  const KeuntunganMiniTile({
    required this.label,
    required this.value,
    this.icon,
    required this.color,
    this.wide = false,
    this.valueRight = false,
    this.trailing,
    this.onTap,
    this.valueColor = AppPalette.ink,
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
            style: TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w800,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
    final Widget content = valueRight
        ? Row(
            children: [
              if (iconBox != null) ...[iconBox, const SizedBox(width: 10)],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppPalette.muted),
                ),
              ),
              const SizedBox(width: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                    color: valueColor,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          )
        : Row(
            children: [
              if (iconBox != null) ...[iconBox, const SizedBox(width: 10)],
              Expanded(child: texts),
              if (trailing != null) trailing!,
            ],
          );
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: keuntunganCardDecoration(),
      child: content,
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
