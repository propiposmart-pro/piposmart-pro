import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LayananDateTile extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const LayananDateTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });
  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Pilih tanggal'
        : DateFormat('d MMMM yyyy', 'id_ID').format(value!);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF0E3DD)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: AppPalette.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF8A7D77),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                      color: Color(0xFF221816),
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Color(0xFF9E908B),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
