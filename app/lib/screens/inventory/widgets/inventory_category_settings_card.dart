import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/screens/inventory/models/inventory_category.dart';
import 'package:flutter/material.dart';

class InventoryCategorySettingsCard extends StatelessWidget {
  const InventoryCategorySettingsCard({
    super.key,
    required this.categories,
    required this.onEdit,
    required this.onDelete,
  });

  final List<InventoryCategory> categories;
  final ValueChanged<InventoryCategory> onEdit;
  final ValueChanged<InventoryCategory> onDelete;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppDecorations.card(radius: 14, shadow: const []),
    child: Column(
      children: categories.asMap().entries.map((entry) {
        final category = entry.value;
        return Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              leading: SizedBox(
                width: 42,
                height: 42,
                child: Image.asset(
                  category.iconKey.isNotEmpty &&
                          category.iconKey != 'category_icon_22.webp'
                      ? 'assets/icons/inventory/category_options/${category.iconKey}'
                      : 'assets/icons/inventory/${category.iconAsset}',
                  fit: BoxFit.contain,
                ),
              ),
              title: Text(
                category.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              trailing: PopupMenuButton<_CategoryAction>(
                tooltip: 'Aksi kategori',
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppPalette.muted,
                ),
                color: Colors.white,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFEDEFF3)),
                ),
                onSelected: (action) {
                  if (action == _CategoryAction.edit) {
                    onEdit(category);
                  } else {
                    onDelete(category);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _CategoryAction.edit,
                    height: 40,
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          color: AppPalette.primary,
                          size: 19,
                        ),
                        SizedBox(width: 9),
                        Text('Edit', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _CategoryAction.delete,
                    height: 40,
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: AppPalette.danger,
                          size: 19,
                        ),
                        SizedBox(width: 9),
                        Text(
                          'Hapus',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppPalette.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (entry.key != categories.length - 1)
              const Divider(
                height: 1,
                indent: 62,
                endIndent: 14,
                color: Color(0xFFF2F3F5),
              ),
          ],
        );
      }).toList(),
    ),
  );
}

enum _CategoryAction { edit, delete }
