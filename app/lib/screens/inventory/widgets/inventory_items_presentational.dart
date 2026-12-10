part of '../inventory_items_screen.dart';

extension _InventoryItemsPresentational on _InventoryItemsScreenState {
  Widget _itemRow(Map<String, dynamic> item) {
    final status = _status(item);
    final icon = _categoryIcon(item['category_name']?.toString() ?? '');
    final iconKey = item['category_icon_key']?.toString() ?? '';
    final iconAsset = iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
        ? 'assets/icons/inventory/category_options/$iconKey'
        : icon.$1;
    final updated = DateTime.tryParse(
      item['updated_at']?.toString() ?? '',
    )?.toLocal();
    final (pillBg, pillFg) = switch (status.$1) {
      'out' => (const Color(0xFFFFD9DE), AppPalette.danger),
      'low' => (const Color(0xFFFFE8CC), const Color(0xFFD9480F)),
      _ => (const Color(0xFFD3F9E0), const Color(0xFF1E9E4A)),
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => _showItemDetail(item),
        onLongPress: () => _showItemMenu(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 56,
                      height: 56,
                      color: iconAsset == icon.$1 ? icon.$2 : null,
                      padding: iconAsset == icon.$1
                          ? const EdgeInsets.all(10)
                          : EdgeInsets.zero,
                      child: Image.asset(iconAsset, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: AppFont.w700,
                            color: Color(0xFF1F2933),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item['category_name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Menu barang',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showItemMenu(item),
                    icon: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20, color: Color(0xFFEDEFF2)),
              Row(
                children: [
                  const Icon(
                    Icons.update_rounded,
                    size: 14,
                    color: AppPalette.muted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      updated == null
                          ? '-'
                          : 'Diperbarui ${DateFormat('dd/MM/yy, HH:mm').format(updated)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.muted,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Stok ${_quantity(item['stock'])} ${item['unit'] ?? ''}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w700,
                        color: pillFg,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showItemMenu(Map<String, dynamic> item) async {
    final value = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('Lihat Detail'),
              onTap: () => Navigator.pop(ctx, 'detail'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Barang'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppPalette.danger,
              ),
              title: const Text(
                'Hapus',
                style: TextStyle(color: AppPalette.danger),
              ),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (value == 'detail') await _showItemDetail(item);
    if (value == 'edit') await _showEditItem(item);
    if (value == 'delete') await _deleteItem(item);
  }

  String _quantity(dynamic raw) {
    final value = (raw as num?)?.toDouble() ?? 0;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value
              .toStringAsFixed(3)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
  }

  (String, Color) _categoryIcon(String name) {
    final normalized = name.toLowerCase();
    if (normalized.contains('packag')) {
      return (
        'assets/icons/inventory/03_icon_packaging_pink.webp',
        const Color(0xFFFFE4F1),
      );
    }
    if (normalized.contains('pewangi') || normalized.contains('pelembut')) {
      return (
        'assets/icons/inventory/04_icon_pewangi_pelembut_kuning.webp',
        const Color(0xFFFFF3CC),
      );
    }
    if (normalized.contains('perlengkapan')) {
      return (
        'assets/icons/inventory/05_icon_perlengkapan_hijau.webp',
        const Color(0xFFE2F9E9),
      );
    }
    return (
      'assets/icons/inventory/02_icon_bahan_pencucian_biru.webp',
      const Color(0xFFE0F6FF),
    );
  }
}
