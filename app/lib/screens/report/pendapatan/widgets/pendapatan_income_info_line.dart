import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PendapatanIncomeInfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const PendapatanIncomeInfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 12, color: const Color(0xFFB9AEA9)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF8E817B),
              fontWeight: AppFont.w600,
            ),
          ),
        ),
      ],
    );
  }
}
