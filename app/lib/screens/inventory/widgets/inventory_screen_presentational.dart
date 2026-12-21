part of '../inventory_screen.dart';

extension _InventoryScreenPresentational on _InventoryScreenState {
  Widget _appBar(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
          color: AppPalette.ink,
        ),
        const Expanded(
          child: Text(
            'Inventori',
            style: TextStyle(
              fontSize: 17,
              fontWeight: AppFont.w700,
              color: AppPalette.ink,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Riwayat Inventori',
          onPressed: () => _openHistory(),
          icon: const Icon(Icons.history_rounded, color: AppPalette.ink),
        ),
        PopupMenuButton<String>(
          tooltip: 'Menu lainnya',
          icon: const Icon(Icons.more_vert_rounded, color: AppPalette.ink),
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onSelected: _onMenu,
          itemBuilder: (_) => [
            _menuItem('analytics', Icons.insights_outlined, 'Analitik'),
            _menuItem('adjust', Icons.fact_check_outlined, 'Penyesuaian Stok'),
            _menuItem(
              'archived',
              Icons.inventory_outlined,
              'Barang Diarsipkan',
            ),
            _menuItem('export', Icons.file_download_outlined, 'Export Data'),
            _menuItem('settings', Icons.settings_outlined, 'Pengaturan'),
          ],
        ),
      ],
    ),
  );

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) =>
      PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppPalette.primary),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: AppPalette.ink),
            ),
          ],
        ),
      );

  Widget _statCards(int out, int low, int total) => Row(
    children: [
      Expanded(
        child: _statCard(
          Icons.inventory_2_outlined,
          '$out',
          'Stok Habis',
          'Stok Habis',
          'Menampilkan jumlah produk yang memiliki stok tersedia 0 atau telah habis dan memerlukan pengisian ulang.',
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _statCard(
          Icons.warning_amber_rounded,
          '$low',
          'Stok Sedikit',
          'Stok Sedikit',
          'Menampilkan jumlah produk yang stoknya sama dengan atau berada di bawah batas stok minimum yang telah ditentukan.',
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _statCard(
          Icons.view_in_ar_outlined,
          '$total',
          'Total Stok',
          'Total Stok',
          'Menampilkan total seluruh produk inventory yang terdaftar dalam sistem, termasuk stok aman, stok sedikit, dan stok habis.',
        ),
      ),
    ],
  );

  Widget _statCard(
    IconData icon,
    String value,
    String label,
    String infoTitle,
    String infoBody,
  ) => Container(
    padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppPalette.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: AppPalette.primary),
            ),
            const Spacer(),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _showInfo(infoTitle, infoBody),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: Color(0xFFB4BCC6),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            height: 1.1,
            fontWeight: AppFont.w800,
            color: Color(0xFF1F2933),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: AppFont.w500,
            color: Color(0xFF5F6B7A),
          ),
        ),
      ],
    ),
  );

  void _showInfo(String title, String body) => showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 34,
              color: AppPalette.primary,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppPalette.muted,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                minimumSize: const Size(120, 40),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Selesai'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _allStockBanner() => Material(
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: Ink(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: AppPalette.heroGradient),
      ),
      child: InkWell(
        onTap: () => _push(const InventoryItemsScreen()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warehouse_rounded,
                  size: 20,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Semua Stock',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Lihat seluruh barang dan jumlah stok yang tersedia.',
                      style: TextStyle(fontSize: 11.5, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _manageCard() => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        _manageTile(
          Icons.category_rounded,
          'Kelola Kategori',
          () => _push(const InventoryCategoriesScreen()),
        ),
        const Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: Color(0xFFEDEFF2),
        ),
        _manageTile(
          Icons.sell_rounded,
          'Kelola Satuan',
          () => _push(const InventoryUnitsScreen()),
        ),
      ],
    ),
  );

  Widget _manageTile(IconData icon, String label, VoidCallback onTap) =>
      ListTile(
        onTap: onTap,
        dense: true,
        minLeadingWidth: 22,
        leading: Icon(icon, size: 19, color: const Color(0xFF1F2933)),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: AppFont.w600,
            color: AppPalette.ink,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppPalette.ink,
        ),
      );

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    VoidCallback? onSeeAll,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w800,
                color: Color(0xFF1F2933),
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ),
          ],
        ),
      ),
      if (onSeeAll != null)
        InkWell(
          onTap: onSeeAll,
          child: const Row(
            children: [
              Text(
                'Lihat Semua',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFont.w700,
                  color: AppPalette.primary,
                ),
              ),
              SizedBox(width: 2),
              Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: AppPalette.primary,
              ),
            ],
          ),
        ),
    ],
  );

  Widget _outOfStockCard(Map<String, dynamic> item) {
    final visual = _categoryIcon(item['category_name']?.toString() ?? '');
    final iconKey = item['category_icon_key']?.toString() ?? '';
    final asset = iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
        ? 'assets/icons/inventory/category_options/$iconKey'
        : visual.$1;
    final updated = DateTime.tryParse(
      item['updated_at']?.toString() ?? '',
    )?.toLocal();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => _showItemActions(item),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: visual.$2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: _asset(asset, 34),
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
                          color: AppPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['category_name']?.toString() ?? 'Tanpa kategori',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppPalette.muted,
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Row(
            children: [
              const Icon(
                Icons.update_rounded,
                size: 14,
                color: AppPalette.muted,
              ),
              const SizedBox(width: 4),
              Text(
                updated == null
                    ? '-'
                    : 'Diperbarui ${DateFormat('dd/MM/yy, HH:mm').format(updated)}',
                style: const TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 34,
            child: FilledButton.icon(
              onPressed: () => _openStockForm('in', itemID: item['id']),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1E9E4A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.add_circle_rounded, size: 16),
              label: const Text(
                'Tambah',
                style: TextStyle(fontSize: 12.5, fontWeight: AppFont.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(Map<String, dynamic> row) {
    final type = row['type']?.toString() ?? '';
    final isOut = type == 'out';
    final isIn = type == 'in' || type == 'initial';
    final color = isOut
        ? AppPalette.danger
        : isIn
        ? const Color(0xFF1E9E4A)
        : AppPalette.warning;
    final created = DateTime.tryParse(
      row['created_at']?.toString() ?? '',
    )?.toLocal();
    final note = row['note']?.toString().trim() ?? '';
    final reason = note.isNotEmpty
        ? note
        : switch (type) {
            'in' => 'Stok masuk',
            'out' => 'Stok keluar',
            'initial' => 'Stok awal',
            _ => 'Penyesuaian stok',
          };
    final inputQty = (row['input_quantity'] as num?)?.toDouble() ?? 0;
    final inputUnit = row['input_unit']?.toString() ?? '';
    final delta = inputQty > 0 && inputUnit.isNotEmpty
        ? (isOut ? -inputQty : inputQty)
        : ((row['stock_after'] as num?)?.toDouble() ?? 0) -
              ((row['stock_before'] as num?)?.toDouble() ?? 0);
    final unit = inputQty > 0 && inputUnit.isNotEmpty
        ? inputUnit
        : row['item_unit']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isOut ? Icons.north_rounded : Icons.south_rounded,
              size: 16,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row['item_name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                    color: Color(0xFF1F2933),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppPalette.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  '${created == null ? '-' : DateFormat('HH:mm').format(created)} · ${row['actor_name'] ?? 'Sistem'}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${delta > 0 ? '+' : ''}${_formatQuantity(delta)} $unit',
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomActions() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _bottomButton(
        'Tambah Stok',
        Icons.add_circle_rounded,
        const Color(0xFFBDF2CC),
        const Color(0xFF1E9E4A),
        () => _openStockForm('in'),
      ),
      const SizedBox(height: 10),
      _bottomButton(
        'Kurangi Stok',
        Icons.remove_circle_rounded,
        const Color(0xFFFFD9DE),
        AppPalette.primary,
        () => _openStockForm('out'),
      ),
    ],
  );

  Widget _bottomButton(
    String label,
    IconData icon,
    Color bg,
    Color fg,
    VoidCallback onTap,
  ) => SizedBox(
    width: double.infinity,
    height: 44,
    child: FilledButton.icon(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 20, color: fg),
      label: Text(
        label,
        style: TextStyle(fontSize: 14, fontWeight: AppFont.w700, color: fg),
      ),
    ),
  );

  String _formatQuantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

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

  Widget _asset(String name, double size) => Image.asset(
    name.startsWith('assets/') ? name : 'assets/icons/inventory/$name',
    width: size,
    height: size,
    fit: BoxFit.contain,
  );
}
