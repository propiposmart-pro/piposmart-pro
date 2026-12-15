import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';

class OmsetCountDateRow extends StatelessWidget {
  final int count;
  final String dateLabel;

  const OmsetCountDateRow({
    super.key,
    required this.count,
    required this.dateLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          dateLabel,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black54,
          ),
        ),
        Text(
          '$count Transaksi',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
