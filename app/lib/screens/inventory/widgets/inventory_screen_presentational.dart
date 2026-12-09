part of '../inventory_screen.dart';

extension _InventoryScreenPresentational on _InventoryScreenState {
  Widget _header(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        InkWell(
          onTap: () => Navigator.pop(context),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE9EAEC)),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chevron_left_rounded, size: 26),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Inventory',
            style: TextStyle(fontSize: 20, fontWeight: AppFont.w800),
          ),
        ),
        IconButton(
          tooltip: 'Export inventory',
          onPressed: _isExporting ? null : _showExportSheet,
          icon: _isExporting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Image.asset(
                  'assets/icons/ic_download.webp',
                  width: 22,
                  height: 22,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.download_rounded,
                    size: 22,
                    color: Colors.black87,
                  ),
                ),
        ),
        IconButton(
          tooltip: 'Kelola kategori dan inventory',
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const InventorySettingsScreen(),
              ),
            );
            if (context.mounted) {
              context.read<InventoryProvider>().fetchSetting();
            }
          },
          icon: const Icon(
            Icons.settings_outlined,
            size: 25,
            color: AppPalette.primary,
          ),
        ),
      ],
    ),
  );

  Widget _summary(int total, int low, int out) => Container(
    height: 94,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    decoration: AppDecorations.card(radius: 15, shadow: const []),
    child: Row(
      children: [
        _summaryMetric(
          '08_icon_total_barang.webp',
          'Total Barang',
          total,
          AppPalette.primary,
        ),
        const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFEEF0F3)),
        _summaryMetric(
          '06_icon_stok_menipis.webp',
          'Menipis',
          low,
          AppPalette.warning,
        ),
        const VerticalDivider(width: 1, thickness: 1, color: Color(0xFFEEF0F3)),
        _summaryMetric(
          '07_icon_stok_habis.webp',
          'Habis',
          out,
          const Color(0xFFF52F55),
        ),
      ],
    ),
  );

  Widget _summaryMetric(String icon, String label, int value, Color color) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _asset(icon, 16),
                  ),
                  const Spacer(),
                  Text(
                    '$value',
                    style: const TextStyle(
                      fontSize: 23,
                      height: 1,
                      fontWeight: AppFont.w800,
                      color: AppPalette.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: AppFont.w600,
                    color: AppPalette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _title(String t, {String? action, VoidCallback? onAction}) => Row(
    children: [
      Text(
        t,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: AppFont.w800,
          color: AppPalette.ink,
        ),
      ),
      const Spacer(),
      if (action != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            action,
            style: const TextStyle(
              fontSize: 11,
              color: AppPalette.primary,
              fontWeight: AppFont.w700,
            ),
          ),
        ),
    ],
  );

  (String, String, String, String, String, Color, String) _toStock(
    Map<String, dynamic> item,
  ) {
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    final isOut = stock <= 0;
    final icon = _categoryIcon(item['category_name'] as String? ?? '');
    final iconKey = item['category_icon_key'] as String? ?? '';
    return (
      item['name'] as String? ?? '-',
      item['category_name'] as String? ?? 'Tanpa kategori',
      '${_formatQuantity(stock)} ${item['unit'] ?? ''}',
      isOut
          ? 'HABIS'
          : stock <= minimum
          ? 'MENIPIS'
          : 'AMAN',
      iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
          ? 'assets/icons/inventory/category_options/$iconKey'
          : icon.$1,
      icon.$2,
      _criticalSinceLabel(item['critical_since']),
    );
  }

  String _criticalSinceLabel(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    return DateFormat('dd MMM yyyy', 'id').format(parsed.toLocal());
  }

  (String, Color) _categoryIcon(String name) {
    final normalized = name.toLowerCase();
    if (normalized.contains('packag')) {
      return ('03_icon_packaging_pink.webp', const Color(0xFFFFE4F1));
    }
    if (normalized.contains('pewangi') || normalized.contains('pelembut')) {
      return ('04_icon_pewangi_pelembut_kuning.webp', const Color(0xFFFFF3CC));
    }
    if (normalized.contains('perlengkapan')) {
      return ('05_icon_perlengkapan_hijau.webp', const Color(0xFFE2F9E9));
    }
    return ('02_icon_bahan_pencucian_biru.webp', const Color(0xFFE0F6FF));
  }

  String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

  Widget _stock(
    (String, String, String, String, String, Color, String) x,
  ) => InkWell(
    onTap: () {
      final item = context.read<InventoryProvider>().items.firstWhere(
        (row) => row['name'] == x.$1,
        orElse: () => const {},
      );
      if (item.isNotEmpty) _showItemActions(item);
    },
    borderRadius: BorderRadius.circular(12),
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: AppDecorations.card(radius: 12, shadow: const []),
      child: Row(
        children: [
          // Category assets already contain their own background treatment.
          // Render them exactly like the category list to avoid a second,
          // mismatched color tile around the icon.
          SizedBox(width: 42, height: 42, child: _asset(x.$5, 42)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  x.$1,
                  style: const TextStyle(
                    fontWeight: AppFont.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  x.$2,
                  style: const TextStyle(color: AppPalette.muted, fontSize: 11),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 3,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: x.$4 == 'HABIS'
                              ? const Color(0xFFFFE5EA)
                              : const Color(0xFFFFEDD9),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          x.$4,
                          style: TextStyle(
                            color: x.$4 == 'HABIS'
                                ? const Color(0xFFF52F55)
                                : AppPalette.warning,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (x.$7.isNotEmpty)
                        Text(
                          'Sejak ${x.$7}',
                          style: const TextStyle(
                            color: AppPalette.muted,
                            fontSize: 10,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Text(
            x.$3,
            style: const TextStyle(fontWeight: AppFont.w700, fontSize: 13),
          ),
          const SizedBox(width: 7),
          const Icon(Icons.more_vert_rounded, size: 19, color: AppPalette.ink),
        ],
      ),
    ),
  );
  Widget _categories(List<Map<String, dynamic>> categories) => Container(
    decoration: AppDecorations.card(radius: 12, shadow: const []),
    child: Column(
      children: categories.asMap().entries.map((entry) {
        final category = entry.value;
        final id = category['id']?.toString();
        final count = context
            .read<InventoryProvider>()
            .items
            .where((item) => item['category_id']?.toString() == id)
            .length;
        final icon = _categoryIcon(category['name'] as String? ?? '');
        final iconKey = category['icon_key'] as String? ?? '';
        return Column(
          children: [
            _cat(
              category['name'] as String? ?? '-',
              '$count barang',
              iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
                  ? 'assets/icons/inventory/category_options/$iconKey'
                  : icon.$1,
              () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => InventoryItemsScreen(
                    initialCategoryID: id,
                    initialCategoryName:
                        category['name']?.toString() ?? 'Kategori Barang',
                  ),
                ),
              ),
            ),
            if (entry.key != categories.length - 1)
              const Divider(height: 1, indent: 58, color: Color(0xFFF0F0F0)),
          ],
        );
      }).toList(),
    ),
  );
  Widget _cat(String title, String count, String icon, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              SizedBox(width: 42, height: 42, child: _asset(icon, 42)),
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
                      ),
                    ),
                    Text(
                      count,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _asset('12_icon_panah_kanan.webp', 16),
            ],
          ),
        ),
      );

  Widget _actions() => Column(
    children: [
      _navigationAction(
        title: context.watch<InventoryProvider>().isStockAdjustmentDue
            ? 'Waktunya Sesuaikan Stok'
            : 'Penyesuaian Stok',
        subtitle: 'Cocokkan stok fisik dengan stok di sistem',
        icon: Icons.fact_check_outlined,
        accent: context.watch<InventoryProvider>().isStockAdjustmentDue,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const InventoryAdjustStockScreen()),
        ),
      ),
      const SizedBox(height: 10),
      _navigationAction(
        title: 'Riwayat Inventory',
        subtitle: 'Lihat stok masuk, keluar, dan penyesuaian',
        icon: Icons.history_rounded,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const InventoryGlobalHistoryScreen(),
          ),
        ),
      ),
    ],
  );

  Widget _navigationAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
    bool accent = false,
  }) => Material(
    color: accent ? AppPalette.primaryPale : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: accent
            ? AppPalette.primaryBorderStrong
            : const Color(0xFFEDEFF3),
      ),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent
                    ? AppPalette.primarySoft
                    : const Color(0xFFF3F5F7),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 21,
                color: accent ? AppPalette.primary : AppPalette.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 21,
              color: accent ? AppPalette.primary : AppPalette.muted,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _bottomAction() => SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InventoryUpdateStockScreen()),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: const Text(
        'UPDATE STOK',
        style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
      ),
    ),
  );

  Widget _asset(String name, double size) => Image.asset(
    name.startsWith('assets/') ? name : 'assets/icons/inventory/$name',
    width: size,
    height: size,
    fit: BoxFit.contain,
  );
}
