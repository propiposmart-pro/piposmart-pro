part of '../inventory_items_screen.dart';

extension _InventoryItemsPresentational on _InventoryItemsScreenState {
  Widget _itemRow(Map<String, dynamic> item) {
    final status = _status(item);
    final icon = _categoryIcon(item['category_name']?.toString() ?? '');
    final iconKey = item['category_icon_key']?.toString() ?? '';
    final iconAsset = iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
        ? 'assets/icons/inventory/category_options/$iconKey'
        : icon.$1;
    return InkWell(
      onTap: () => _showItemDetail(item),
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: AppDecorations.card(radius: 14, shadow: const []),
        child: Row(
          children: [
            SizedBox(width: 50, height: 50, child: Image.asset(iconAsset)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                  Text(
                    item['category_name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: status.$3.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status.$2,
                      style: TextStyle(
                        fontSize: 9,
                        color: status.$3,
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '${_quantity(item['stock'])} ${item['unit'] ?? ''}',
              style: const TextStyle(fontSize: 13, fontWeight: AppFont.w700),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 18),
              color: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 8,
              shadowColor: Colors.black.withValues(alpha: .16),
              onSelected: (value) async {
                if (value == 'detail') await _showItemDetail(item);
                if (value == 'edit') await _showEditItem(item);
                if (value == 'delete') await _deleteItem(item);
              },
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE8EBEF), width: 1),
              ),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'detail',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.visibility_outlined, size: 19),
                    title: Text('Lihat Detail'),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined, size: 19),
                    title: Text('Edit Barang'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppPalette.danger,
                    ),
                    title: Text(
                      'Hapus',
                      style: TextStyle(color: AppPalette.danger),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
