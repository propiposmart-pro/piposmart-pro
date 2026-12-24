import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/inventory/inventory_settings_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_archived_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_units_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_categories_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_form_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_export.dart';
import 'package:piposmart_pro/screens/inventory/inventory_global_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_item_detail_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_menu_sheet.dart';
import 'package:piposmart_pro/screens/inventory/inventory_adjust_stock_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_analytics_screen.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_loading_shimmer.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

part 'widgets/inventory_screen_presentational.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _didRequestInitialLoad = false;
  List<Map<String, dynamic>> _todayHistory = const [];
  bool _historyLoading = true;

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    _ensureInitialLoad(inventory);
    final outOfStock = inventory.items
        .where((i) => ((i['stock'] as num?)?.toDouble() ?? 0) <= 0)
        .toList();
    final isInitialLoading = !inventory.hasLoaded || inventory.isLoading;
    final isEmpty =
        inventory.hasLoaded && !inventory.isLoading && inventory.items.isEmpty;
    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: _bottomActions(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _appBar(context),
            Expanded(
              child: RefreshIndicator(
                color: AppPalette.primary,
                onRefresh: _refresh,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final h = c.maxWidth > 650 ? c.maxWidth * .18 : 14.0;
                    return ListView(
                      padding: EdgeInsets.fromLTRB(h, 6, h, 18),
                      children: [
                        _statCards(
                          inventory.outOfStock,
                          inventory.lowStock,
                          inventory.totalItems,
                        ),
                        const SizedBox(height: 12),
                        _allStockBanner(),
                        const SizedBox(height: 12),
                        _manageCard(),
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
                                ? 'Kelola Kategori'
                                : 'Tambah Barang',
                            onAction: inventory.categories.isEmpty
                                ? () => _push(const InventorySettingsScreen())
                                : () => _showItemEditor(),
                          )
                        else ...[
                          if (outOfStock.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            _sectionTitle(
                              'Stok Habis',
                              onSeeAll: () => _push(
                                const InventoryItemsScreen(
                                  initialCriticalOnly: true,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...outOfStock.take(3).map(_outOfStockCard),
                          ],
                          const SizedBox(height: 18),
                          _sectionTitle(
                            'Riwayat Stock Hari ini',
                            subtitle: 'Hanya menampilkan 5 riwayat terbaru',
                            onSeeAll: _openHistory,
                          ),
                          const SizedBox(height: 10),
                          if (_historyLoading)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppPalette.primary,
                                ),
                              ),
                            )
                          else if (_todayHistory.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text(
                                  'Belum ada riwayat hari ini',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ),
                            )
                          else
                            ..._todayHistory.take(5).map(_historyRow),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _ensureInitialLoad(InventoryProvider inventory) {
    if (_didRequestInitialLoad) return;
    _didRequestInitialLoad = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!inventory.hasLoaded) {
        await inventory.fetchOverview();
        try {
          await inventory.fetchSetting();
        } catch (_) {}
      }
      await _loadTodayHistory();
    });
  }

  Future<void> _loadTodayHistory() async {
    final today = DateTime.now();
    try {
      final rows = await context.read<InventoryProvider>().fetchAllMovements(
        startDate: today,
        endDate: today,
      );
      rows.sort(
        (a, b) => (b['created_at']?.toString() ?? '').compareTo(
          a['created_at']?.toString() ?? '',
        ),
      );
      if (mounted) setState(() => _todayHistory = rows);
    } catch (_) {
      if (mounted) setState(() => _todayHistory = const []);
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _refresh() async {
    await context.read<InventoryProvider>().fetchOverview();
    await _loadTodayHistory();
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _refresh();
  }

  void _openHistory() => _push(const InventoryGlobalHistoryScreen());

  Future<void> _openStockForm(String type, {Object? itemID}) async {
    final provider = context.read<InventoryProvider>();
    if (provider.items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Tambahkan barang inventory terlebih dahulu',
        isError: true,
      );
      return;
    }
    final saved = await InventoryStockFormSheet.show(
      context,
      type: type,
      initialItemID: itemID?.toString(),
    );
    if (saved && mounted) await _loadTodayHistory();
  }

  void _onMenu(String value) {
    switch (value) {
      case 'analytics':
        _push(const InventoryAnalyticsScreen());
      case 'adjust':
        _push(const InventoryAdjustStockScreen());
      case 'archived':
        _push(const InventoryArchivedItemsScreen());
      case 'export':
        _showExportSheet();
      case 'settings':
        _push(const InventorySettingsScreen());
    }
  }

  Future<void> _showExportSheet() => blockExportIfExpired(context)
      ? Future<void>.value()
      : showInventoryExportDialog(context);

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
            required supplier,
            required note,
          }) async {
            final ok = await provider.saveItem(
              id: item?['id']?.toString(),
              name: name,
              categoryID: categoryID,
              unit: unit,
              usageUnit: usageUnit,
              usageConversion: usageConversion,
              minimumStock: minimumStock,
              supplier: supplier,
              note: note,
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
    if (mounted) await _loadTodayHistory();
  }

  Future<void> _showItemActions(Map<String, dynamic> item) async {
    final action = await showKelolaItemSheet(context);
    if (!mounted || action == null) return;
    switch (action) {
      case 'adjust':
        final saved = await InventoryStockFormSheet.show(
          context,
          type: 'in',
          initialItemID: item['id']?.toString(),
          adjust: true,
        );
        if (saved && mounted) await _loadTodayHistory();
        return;
      case 'detail':
        await _push(InventoryItemDetailScreen(item: item));
        return;
      case 'edit':
        await _showItemEditor(item: item);
        return;
      case 'delete':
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
}
