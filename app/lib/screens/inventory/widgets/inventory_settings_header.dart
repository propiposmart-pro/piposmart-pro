import 'package:piposmart_pro/screens/inventory/widgets/inventory_page_header.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

class InventorySettingsHeader extends StatelessWidget {
  const InventorySettingsHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        InkWell(
          onTap: onBack,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              boxShadow: kPipoCardShadow,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chevron_left_rounded, size: 26),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Pengaturan Inventory',
          style: TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
      ],
    ),
  );
}
