import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/addon_gate_helper.dart';
import 'package:piposmart_pro/providers/addon_provider.dart';
import 'package:piposmart_pro/screens/inventory/inventory_settings_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_update_stock_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_global_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_adjust_stock_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_analytics_screen.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_loading_shimmer.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';
import 'package:provider/provider.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _isExporting = false;
  bool _didRequestInitialLoad = false;

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final hasAddon = context.watch<AddonProvider>().isFeatureActive(
      'INVENTORY',
    );
    final canAccessAddonFeature = hasAddonAccess(
      context: context,
      hasAddon: hasAddon,
    );

    if (inventory.addonRequired || !canAccessAddonFeature) {
      return const InventoryAddonLockedScreen();
    }

    _ensureInitialLoad(inventory);
    final items = inventory.items.map(_toStock).toList();
    final itemCountByCategory = <String, int>{};
    for (final item in inventory.items) {
      final categoryID = item['category_id']?.toString();
      if (categoryID == null || categoryID.isEmpty) continue;
      itemCountByCategory.update(
        categoryID,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final usedCategories =
        inventory.categories
            .where(
              (category) =>
                  (itemCountByCategory[category['id']?.toString()] ?? 0) > 0,
            )
            .toList()
          ..sort((a, b) {
            final aCount = itemCountByCategory[a['id']?.toString()] ?? 0;
            final bCount = itemCountByCategory[b['id']?.toString()] ?? 0;
            return bCount.compareTo(aCount);
          });
    final visibleCategories = usedCategories.take(5).toList();
    final criticalItems = items
        .where((item) => item.$4 == 'HABIS' || item.$4 == 'MENIPIS')
        .toList();
    final isInitialLoading = !inventory.hasLoaded || inventory.isLoading;
    final isEmpty =
        inventory.hasLoaded && !inventory.isLoading && inventory.items.isEmpty;
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      floatingActionButton: SizedBox(
        height: 50,
        child: ElevatedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const InventoryAnalyticsScreen()),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.primary,
            foregroundColor: Colors.white,
            elevation: 4,
            shadowColor: Colors.black.withValues(alpha: .2),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.insights_outlined, size: 21),
          label: const Text(
            'Analitik',
            style: TextStyle(fontWeight: AppFont.w700),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: _bottomAction(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final h = c.maxWidth > 650 ? c.maxWidth * .18 : 18.0;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(h, 12, h, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(context),
                  const SizedBox(height: 16),
                  _summary(
                    inventory.totalItems,
                    inventory.lowStock,
                    inventory.outOfStock,
                  ),
                  if (isInitialLoading)
                    const InventoryLoadingShimmer()
                  else if (isEmpty)
                    InventoryEmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: inventory.categories.isEmpty
                          ? 'Inventory belum disiapkan'
                          : 'Belum ada barang inventory',
                      subtitle: inventory.categories.isEmpty
                          ? 'Buat kategori lalu tambahkan barang agar stok dapat mulai dipantau.'
                          : 'Kategori sudah tersedia. Tambahkan barang pertama untuk mulai mencatat stok.',
                      actionLabel: inventory.categories.isEmpty
                          ? 'Kelola Inventory'
                          : 'Tambah Barang',
                      onAction: inventory.categories.isEmpty
                          ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const InventorySettingsScreen(),
                              ),
                            )
                          : () => _showItemEditor(),
                    )
                  else ...[
                    if (criticalItems.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _title(
                        'Perlu Diperhatikan',
                        action: 'LIHAT SEMUA',
                        onAction: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const InventoryItemsScreen(
                              initialCriticalOnly: true,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...criticalItems.take(3).map(_stock),
                      const SizedBox(height: 18),
                    ] else
                      const SizedBox(height: 20),
                    _title(
                      'Kategori Barang',
                      action: usedCategories.length > 5 ? 'LIHAT SEMUA' : null,
                      onAction: usedCategories.length > 5
                          ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const InventoryItemsScreen(),
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    if (inventory.isLoading && inventory.categories.isEmpty)
                      const SizedBox(
                        height: 250,
                        child: InventoryShimmer(itemCount: 3, compact: true),
                      )
                    else if (visibleCategories.isNotEmpty)
                      _categories(visibleCategories),
                    const SizedBox(height: 12),
                    _actions(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _ensureInitialLoad(InventoryProvider inventory) {
    if (_didRequestInitialLoad || inventory.hasLoaded) return;
    _didRequestInitialLoad = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await inventory.fetchOverview();
      try {
        await inventory.fetchSetting();
      } catch (_) {}
    });
  }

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

  Future<void> _showExportSheet() async {
    final inventory = context.read<InventoryProvider>();
    if (inventory.items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data inventory untuk diexport',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description:
            'Export seluruh barang aktif beserta stok, batas minimum, kategori, dan statusnya.',
        onExportPdf: () {
          Navigator.pop(sheetContext);
          _exportInventory(pdf: true);
        },
        onExportExcel: () {
          Navigator.pop(sheetContext);
          _exportInventory(pdf: false);
        },
      ),
    );
  }

  Future<void> _exportInventory({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = context.read<InventoryProvider>();
      // Refresh first so the export is not built from stale screen data.
      await provider.fetchOverview();
      if (!mounted) return;
      if (provider.error != null) {
        CustomToast.show(
          context,
          message: 'Data inventory terbaru gagal dimuat',
          isError: true,
        );
        return;
      }
      if (provider.items.isEmpty) {
        CustomToast.show(
          context,
          message: 'Belum ada data inventory untuk diexport',
          isError: true,
        );
        return;
      }
      final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
      if (!mounted) return;
      final document = _buildInventoryExport(provider, logo);
      final date = ReportExportBuilder.formatFileDate(DateTime.now());
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: document,
          fileName: 'inventory_$date.pdf',
          shareTitle: 'Data Inventory Piposmart Pro',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: document,
          fileName: 'inventory_$date.xlsx',
          shareTitle: 'Data Inventory Piposmart Pro',
        );
      }
    } catch (error) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal export inventory. Silakan coba lagi.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildInventoryExport(
    InventoryProvider provider,
    Uint8List? logo,
  ) {
    String statusOf(Map<String, dynamic> item) {
      final stock = (item['stock'] as num?)?.toDouble() ?? 0;
      final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
      if (stock <= 0) return 'Habis';
      if (stock <= minimum) return 'Menipis';
      return 'Aman';
    }

    String movementLabel(Map<String, dynamic> item) {
      return switch (item['last_movement_type']?.toString()) {
        'initial' => 'Stok Awal',
        'in' => 'Penambahan',
        'out' => 'Pengurangan',
        'set' || 'opname' => 'Penyesuaian',
        _ => '-',
      };
    }

    String movementAmount(Map<String, dynamic> item) {
      final inputQuantity =
          (item['last_input_quantity'] as num?)?.toDouble() ?? 0;
      final inputUnit = item['last_input_unit']?.toString() ?? '';
      if (inputQuantity > 0 && inputUnit.isNotEmpty) {
        final sign = item['last_movement_type']?.toString() == 'out'
            ? '-'
            : '+';
        return '$sign${_formatQuantity(inputQuantity)} $inputUnit';
      }
      final before = (item['last_stock_before'] as num?)?.toDouble();
      final after = (item['last_stock_after'] as num?)?.toDouble();
      if (before == null || after == null) return '-';
      final delta = after - before;
      final prefix = delta > 0 ? '+' : '';
      return '$prefix${_formatQuantity(delta)} ${item['unit'] ?? ''}';
    }

    final rows = provider.items.asMap().entries.map((entry) {
      final item = entry.value;
      final stock = (item['stock'] as num?)?.toDouble() ?? 0;
      final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
      return [
        '${entry.key + 1}',
        ReportExportBuilder.sanitizeText(item['name']?.toString() ?? ''),
        ReportExportBuilder.sanitizeText(
          item['category_name']?.toString() ?? 'Tanpa kategori',
        ),
        _formatQuantity(stock),
        item['unit']?.toString() ?? '-',
        _formatQuantity(minimum),
        statusOf(item),
        movementLabel(item),
        movementAmount(item),
        ReportExportBuilder.sanitizeText(
          item['pic_name']?.toString() ?? 'Sistem',
        ),
        ReportExportBuilder.formatTableDate(item['updated_at']),
      ];
    }).toList();

    return ReportPdfDocument(
      title: 'Data Inventory',
      subtitle:
          'Daftar seluruh barang aktif dan posisi stok terbaru di outlet.',
      periodLabel: 'Posisi Inventory',
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: '${provider.totalItems} Barang',
      primaryCaption: 'Total barang aktif',
      metrics: [
        ReportPdfMetric(
          title: 'Total Barang',
          value: '${provider.totalItems}',
          background: PdfColor.fromHex('#FFF1EC'),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Stok Menipis',
          value: '${provider.lowStock}',
          background: PdfColor.fromHex('#FFF8E8'),
          accent: PdfColor.fromHex('#FFA12B'),
        ),
        ReportPdfMetric(
          title: 'Stok Habis',
          value: '${provider.outOfStock}',
          background: PdfColor.fromHex('#FFF0F0'),
          accent: PdfColor.fromHex('#E03131'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Daftar Barang Aktif',
          subtitle: '${rows.length} barang diexport',
          headers: const [
            'No',
            'Nama Barang',
            'Kategori',
            'Stok',
            'Satuan',
            'Batas Minimum',
            'Status',
            'Aktivitas Terakhir',
            'Perubahan',
            'Petugas',
            'Diperbarui',
          ],
          rows: rows,
        ),
      ],
      logoBytes: logo,
      landscape: true,
    );
  }

  Future<void> _showItemEditor({Map<String, dynamic>? item}) async {
    final provider = context.read<InventoryProvider>();
    if (provider.categories.isEmpty) {
      CustomToast.show(
        context,
        message: 'Tambahkan kategori terlebih dahulu',
        isError: true,
      );
      return;
    }
    await InventoryItemEditorSheet.show(
      context,
      categories: provider.categories,
      item: item,
      onSave:
          ({
            required name,
            required categoryID,
            required unit,
            required usageUnit,
            required usageConversion,
            required initialStock,
            required minimumStock,
            required purchaseTotal,
          }) async {
            final ok = await provider.saveItem(
              id: item?['id']?.toString(),
              name: name,
              categoryID: categoryID,
              unit: unit,
              usageUnit: usageUnit,
              usageConversion: usageConversion,
              minimumStock: minimumStock,
              purchaseTotal: purchaseTotal,
              initialStock: initialStock,
            );
            if (!ok && mounted) {
              CustomToast.show(
                context,
                message: provider.error ?? 'Barang gagal disimpan',
                isError: true,
              );
            }
            return ok;
          },
    );
  }

  Future<void> _showItemActions(Map<String, dynamic> item) async {
    if (!mounted) return;
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final categoryVisual = _categoryIcon(category);
    final iconKey = item['category_icon_key']?.toString() ?? '';
    final iconAsset = iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
        ? 'assets/icons/inventory/category_options/$iconKey'
        : categoryVisual.$1;
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final stockLabel = '${_formatQuantity(stock)} ${item['unit'] ?? ''}';
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return SafeArea(
          top: false,
          bottom: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: media.size.height * .9),
            child: Material(
              color: const Color(0xFFFCFCFD),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  media.viewPadding.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE1E4E8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: categoryVisual.$2,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: _asset(iconAsset, 34),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['name']?.toString() ?? '-',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$category  •  Stok $stockLabel',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF3F5F7),
                            fixedSize: const Size(42, 42),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE8EBEF)),
                      ),
                      child: Column(
                        children: [
                          _actionTile(
                            icon: Icons.tune_rounded,
                            title: 'Update stok',
                            subtitle:
                                'Catat stok masuk atau stok yang digunakan',
                            onTap: () => Navigator.pop(sheetContext, 'update'),
                          ),
                          const Divider(
                            height: 1,
                            indent: 66,
                            color: Color(0xFFE9ECF0),
                          ),
                          _actionTile(
                            icon: Icons.edit_outlined,
                            title: 'Edit barang',
                            subtitle:
                                'Ubah nama, kategori, satuan, atau batas stok',
                            onTap: () => Navigator.pop(sheetContext, 'edit'),
                          ),
                          const Divider(
                            height: 1,
                            indent: 66,
                            color: Color(0xFFE9ECF0),
                          ),
                          _actionTile(
                            icon: Icons.history_rounded,
                            title: 'Riwayat stok',
                            subtitle: 'Lihat seluruh aktivitas barang ini',
                            onTap: () => Navigator.pop(sheetContext, 'history'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Material(
                      color: const Color(0xFFFFF5F5),
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => Navigator.pop(sheetContext, 'archive'),
                        borderRadius: BorderRadius.circular(16),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.archive_outlined,
                                size: 22,
                                color: AppPalette.danger,
                              ),
                              SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Arsipkan barang',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: AppFont.w700,
                                        color: AppPalette.danger,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Barang disembunyikan dari inventory aktif.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppPalette.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: AppPalette.danger,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'update':
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => InventoryUpdateStockScreen(
              initialItemID: item['id']?.toString(),
            ),
          ),
        );
        return;
      case 'edit':
        await _showItemEditor(item: item);
        return;
      case 'history':
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => InventoryHistoryScreen(item: item)),
        );
        return;
      case 'archive':
        await _confirmArchiveItem(item);
        return;
    }
  }

  Future<void> _confirmArchiveItem(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan barang?'),
        content: Text(
          '${item['name'] ?? 'Barang ini'} tidak lagi dihitung sebagai stok aktif, tetapi masih dapat dipulihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<InventoryProvider>();
    final archived = await provider.deleteItem(item['id'].toString());
    if (!mounted) return;
    CustomToast.show(
      context,
      message: archived
          ? '${item['name']} berhasil diarsipkan'
          : provider.error ?? 'Barang gagal diarsipkan',
      isError: !archived,
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => ListTile(
    onTap: onTap,
    minTileHeight: 66,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
    leading: Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 20, color: AppPalette.primary),
    ),
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 14.5,
        fontWeight: AppFont.w700,
        color: AppPalette.ink,
      ),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        subtitle,
        style: const TextStyle(fontSize: 11, color: AppPalette.muted),
      ),
    ),
    trailing: const Icon(
      Icons.chevron_right_rounded,
      size: 20,
      color: AppPalette.muted,
    ),
  );
}
