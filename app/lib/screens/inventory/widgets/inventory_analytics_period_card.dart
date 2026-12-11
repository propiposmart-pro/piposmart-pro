import 'package:piposmart_pro/screens/inventory/widgets/inventory_page_header.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class InventoryAnalyticsPeriodCard extends StatelessWidget {
  final String label;
  final VoidCallback onChange;
  const InventoryAnalyticsPeriodCard({
    super.key,
    required this.label,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: kPipoCardShadow,
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.calendar_month_rounded,
            size: 21,
            color: AppPalette.primary,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PERIODE ANALITIK',
                style: TextStyle(
                  fontSize: 10,
                  color: AppPalette.primary,
                  fontWeight: AppFont.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppPalette.ink,
                  fontWeight: AppFont.w700,
                ),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: onChange,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Ubah'),
        ),
      ],
    ),
  );
}
