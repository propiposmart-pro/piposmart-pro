import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class OmsetBottomBar extends StatelessWidget {
  final VoidCallback onFilter;
  final bool hasActiveFilter;

  const OmsetBottomBar({
    super.key,
    required this.onFilter,
    this.hasActiveFilter = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: onFilter,
            icon: Icon(
              Icons.tune_rounded,
              size: 16,
              color: hasActiveFilter ? AppPalette.primary : Colors.black87,
            ),
            label: Text(
              hasActiveFilter ? 'Filter Aktif' : 'Filter',
              style: TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w600,
                color: hasActiveFilter ? AppPalette.primary : Colors.black87,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: hasActiveFilter
                    ? AppPalette.primary
                    : const Color(0xFFEEEEEE),
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: hasActiveFilter
                  ? AppPalette.primary.withValues(alpha: 0.1)
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
