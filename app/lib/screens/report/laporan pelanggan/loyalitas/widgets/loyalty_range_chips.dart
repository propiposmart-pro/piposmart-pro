import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Pilihan periode (Minggu Ini / Bulan Ini / Tahun Ini) dalam bentuk chip.
class LoyaltyRangeChips extends StatelessWidget {
  final List<String> ranges;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const LoyaltyRangeChips({
    super.key,
    required this.ranges,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < ranges.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selectedIndex == i ? AppPalette.primary : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: selectedIndex == i
                      ? [
                          BoxShadow(
                            color: AppPalette.primary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : const [
                          BoxShadow(
                            color: Color(0x0A1B2A4A),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                ),
                child: Text(
                  ranges[i],
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: AppFont.w800,
                    color: selectedIndex == i ? Colors.white : AppPalette.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
