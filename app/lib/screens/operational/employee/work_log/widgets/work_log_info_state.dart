import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

/// Reusable feedback state for an empty or failed employee list.
class WorkLogInfoState extends StatelessWidget {
  const WorkLogInfoState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.imagePath,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: imagePath == null ? 72 : 24),
      child: Column(
        children: [
          if (imagePath case final path?)
            Image.asset(path, width: 200, height: 160, fit: BoxFit.contain)
          else
            Icon(icon, size: 58, color: AppPalette.primaryBorderStrong),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: AppPalette.ink,
              fontSize: 16,
              fontWeight: AppFont.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppPalette.muted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
