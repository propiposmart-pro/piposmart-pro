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
        onTap: () => _showItemMenu(item),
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
                      color:
                          iconAsset == icon.$1 &&
                              (item['photo']?.toString() ?? '').isEmpty
                          ? icon.$2
                          : null,
                      padding:
                          iconAsset == icon.$1 &&
                              (item['photo']?.toString() ?? '').isEmpty
                          ? const EdgeInsets.all(10)
                          : EdgeInsets.zero,
                      child: (item['photo']?.toString() ?? '').isEmpty
                          ? Image.asset(iconAsset, fit: BoxFit.cover)
                          : Image.network(
                              ApiClient.resolveUploadUrl(
                                item['photo'].toString(),
                              ),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  Image.asset(iconAsset, fit: BoxFit.cover),
                            ),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE1E6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Kelola Item',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: AppFont.w700,
                        color: Color(0xFF1F2933),
                      ),
                    ),
                  ),
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE9ECEF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, size: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                'Pilih menu pengelolaan data item',
                style: TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
              const SizedBox(height: 14),
              _menuOption(
                ctx,
                'adjust',
                Icons.inventory_outlined,
                const Color(0xFFD3F9E0),
                const Color(0xFF1E9E4A),
                'Sesuaikan Stok',
                'Tambah dan kurangi jumlah stok',
              ),
              _menuOption(
                ctx,
                'detail',
                Icons.remove_red_eye_outlined,
                const Color(0xFFFFD9DE),
                AppPalette.danger,
                'Detail Item',
                'Lihat informasi lengkap item',
              ),
              _menuOption(
                ctx,
                'edit',
                Icons.edit_outlined,
                const Color(0xFFFFF3BF),
                const Color(0xFFB08800),
                'Edit Item',
                'Ubah informasi item',
              ),
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'delete'),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppPalette.danger,
                  ),
                  label: const Text(
                    'Hapus Item',
                    style: TextStyle(color: AppPalette.danger),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (value == 'adjust') {
      await InventoryStockFormSheet.show(
        context,
        type: 'in',
        initialItemID: item['id']?.toString(),
        adjust: true,
      );
    }
    if (value == 'detail') await _showItemDetail(item);
    if (value == 'edit') await _showEditItem(item);
    if (value == 'delete') await _deleteItem(item);
  }

  Widget _menuOption(
    BuildContext ctx,
    String value,
    IconData icon,
    Color bg,
    Color fg,
    String title,
    String subtitle,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: const Color(0xFFF5F6F8),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.pop(ctx, value),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 21, color: fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: Color(0xFF1F2933),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppPalette.muted),
            ],
          ),
        ),
      ),
    ),
  );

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
