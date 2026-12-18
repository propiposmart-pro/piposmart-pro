import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PendapatanIncomeChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const PendapatanIncomeChip({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(fontSize: 9.2, fontWeight: AppFont.w900, color: color),
      ),
    );
  }
}
