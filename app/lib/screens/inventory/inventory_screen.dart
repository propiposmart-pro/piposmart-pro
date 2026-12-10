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
import 'package:piposmart_pro/screens/inventory/inventory_settings_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_archived_items_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_units_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_categories_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_form_sheet.dart';
import 'package:piposmart_pro/screens/inventory/inventory_global_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_adjust_stock_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_analytics_screen.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_loading_shimmer.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:provider/provider.dart';

part 'widgets/inventory_screen_presentational.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _isExporting = false;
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
      if (stock <= minimum) return 'Hampir Habis';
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
          title: 'Stok Hampir Habis',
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
    if (mounted) await _loadTodayHistory();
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
        await _openStockForm('in', itemID: item['id']);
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
