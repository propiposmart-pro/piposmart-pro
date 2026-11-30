import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

class InventorySettingsSectionHeader extends StatelessWidget {
  const InventorySettingsSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: AppFont.w800,
          color: AppPalette.ink,
        ),
      ),
      const Spacer(),
      if (actionLabel != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            actionLabel!.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: AppFont.w700,
              color: AppPalette.primary,
            ),
          ),
        ),
    ],
  );
}
