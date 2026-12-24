import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_form_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_menu_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_export.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:piposmart_pro/screens/inventory/inventory_item_detail_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_archived_items_screen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

part 'widgets/inventory_items_presentational.dart';

class InventoryItemsScreen extends StatefulWidget {
  const InventoryItemsScreen({
    super.key,
    this.initialCategoryID,
    this.initialCategoryName,
    this.initialCriticalOnly = false,
  });

  final String? initialCategoryID;
  final String? initialCategoryName;
  final bool initialCriticalOnly;

  @override
  State<InventoryItemsScreen> createState() => _InventoryItemsScreenState();
}

class _InventoryItemsScreenState extends State<InventoryItemsScreen> {
  final _searchController = TextEditingController();
  final _categoryScrollController = ScrollController();
  final Map<String, GlobalKey> _chipKeys = {};
  String? _categoryID;
  String? _lastEnsuredCategoryID;
  Set<String> _statuses = {};
  String? _unitFilter;
  InventoryDateRange _dateRange = const InventoryDateRange();

  bool get _isCategoryScope => widget.initialCategoryID != null;

  @override
  void initState() {
    super.initState();
    _categoryID = widget.initialCategoryID;
    if (widget.initialCriticalOnly) _statuses = {'low', 'out'};
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InventoryProvider>().fetchOverview();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _categoryScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Builder(builder: _buildContent);

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final rows = provider.items.where(_matchesFilters).toList();
    if (!_isCategoryScope && _lastEnsuredCategoryID != _categoryID) {
      _ensureActiveChipVisible();
    }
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
          child: SizedBox(
            height: 46,
            child: FilledButton.icon(
              onPressed: provider.categories.isEmpty ? null : _showAddItem,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1E9E4A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: const Text(
                'Tambah Item Baru',
                style: TextStyle(fontSize: 14, fontWeight: AppFont.w700),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _header(provider),
            const SizedBox(height: 12),
            _availabilityChips(provider),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: _search(),
            ),
            Expanded(
              child: provider.isLoading && !provider.hasLoaded
                  ? const InventoryShimmer(itemCount: 6)
                  : rows.isEmpty
                  ? _emptyState(provider)
                  : RefreshIndicator(
                      onRefresh: provider.fetchOverview,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) => _itemRow(rows[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(InventoryProvider provider) {
    final categoryName =
        widget.initialCategoryName ??
        provider.categories
            .cast<Map<String, dynamic>?>()
            .firstWhere(
              (row) => row?['id']?.toString() == widget.initialCategoryID,
              orElse: () => null,
            )?['name']
            ?.toString() ??
        'Kategori Barang';
    final filtered =
        (!_isCategoryScope && _categoryID != null) ||
        _unitFilter != null ||
        !_dateRange.isEmpty;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.chevron_left, size: 30),
            color: AppPalette.ink,
          ),
          Expanded(
            child: Text(
              _isCategoryScope ? categoryName : 'Semua Item',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
          ),
          if (!_isCategoryScope)
            IconButton(
              tooltip: 'Filter',
              onPressed: _showFilter,
              icon: Badge(
                isLabelVisible: filtered,
                smallSize: 7,
                backgroundColor: AppPalette.primary,
                child: const Icon(Icons.tune_rounded, color: AppPalette.ink),
              ),
            ),
          IconButton(
            tooltip: 'Export laporan',
            onPressed: () => showInventoryExportDialog(context),
            icon: const Icon(
              Icons.file_download_outlined,
              color: AppPalette.ink,
            ),
          ),
          IconButton(
            tooltip: 'Arti status stok',
            onPressed: _showStockStatusInfo,
            icon: const Icon(Icons.info_outline_rounded, color: AppPalette.ink),
          ),
        ],
      ),
    );
  }

  Widget _search() => TextField(
    controller: _searchController,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: 'Cari item',
      hintStyle: const TextStyle(fontSize: 13, color: AppPalette.muted),
      prefixIcon: const Icon(Icons.search_rounded, size: 19),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE9EAEC)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE9EAEC)),
      ),
    ),
  );

  Widget _availabilityChips(InventoryProvider provider) {
    final scopeID = _isCategoryScope ? widget.initialCategoryID : _categoryID;
    final scopedItems = scopeID == null
        ? provider.items
        : provider.items
              .where((item) => item['category_id']?.toString() == scopeID)
              .toList();
    final options = <(String?, String)>[
      (null, 'Semua'),
      ('out', 'Habis'),
      ('low', 'Hampir Habis'),
      ('safe', 'Aman'),
      ('archived', 'Dihapus'),
    ];
    return SizedBox(
      height: 42,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            ...options.map((option) {
              final isArchived = option.$1 == 'archived';
              final selected = isArchived
                  ? false
                  : option.$1 == null
                  ? _statuses.isEmpty
                  : _statuses.length == 1 && _statuses.contains(option.$1);
              final count = option.$1 == null
                  ? scopedItems.length
                  : scopedItems
                        .where((item) => _status(item).$1 == option.$1)
                        .length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: selected,
                  onSelected: (_) {
                    if (isArchived) {
                      // Barang yang dihapus punya layar sendiri (dengan riwayat stoknya).
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const InventoryArchivedItemsScreen(),
                        ),
                      );
                      return;
                    }
                    setState(() {
                      _statuses = option.$1 == null ? {} : {option.$1!};
                    });
                  },
                  showCheckmark: false,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  backgroundColor: Colors.white,
                  selectedColor: AppPalette.primary,
                  labelPadding: const EdgeInsets.only(left: 4),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(option.$2),
                      if (!isArchived) ...[
                        const SizedBox(width: 6),
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 18,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFE9ECEF),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            style: TextStyle(
                              color: selected
                                  ? AppPalette.primary
                                  : AppPalette.muted,
                              fontSize: 10,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppPalette.ink,
                    fontSize: 12,
                    fontWeight: selected ? AppFont.w700 : AppFont.w500,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _showStockStatusInfo() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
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
            const SizedBox(height: 16),
            const Text(
              'Status Stok',
              style: TextStyle(
                fontSize: 17,
                fontWeight: AppFont.w700,
                color: Color(0xFF1F2933),
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Dihitung dari stok saat ini dan batas minimum barang.',
              style: TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
            const SizedBox(height: 16),
            const _StockStatusExplanation(
              bg: Color(0xFFD3F9E0),
              color: Color(0xFF1E9E4A),
              label: 'Aman',
              description: 'Stok masih di atas batas minimum.',
            ),
            const SizedBox(height: 12),
            const _StockStatusExplanation(
              bg: Color(0xFFFFE8CC),
              color: Color(0xFFD9480F),
              label: 'Hampir Habis',
              description:
                  'Stok masih ada, tetapi sudah mencapai atau di bawah batas minimum.',
            ),
            const SizedBox(height: 12),
            const _StockStatusExplanation(
              bg: Color(0xFFFFD9DE),
              color: AppPalette.danger,
              label: 'Habis',
              description: 'Jumlah stok sudah 0 dan perlu diisi ulang.',
            ),
          ],
        ),
      ),
    ),
  );

  void _ensureActiveChipVisible({bool force = false}) {
    final categoryID = _categoryID;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipContext = _chipKeys[categoryID ?? '__all__']?.currentContext;
      if (chipContext == null) return;
      if (!force && _lastEnsuredCategoryID == categoryID) return;
      _lastEnsuredCategoryID = categoryID;
      Scrollable.ensureVisible(
        chipContext,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: .5,
      );
    });
  }

  Widget _emptyState(InventoryProvider provider) {
    final hasSearch = _searchController.text.trim().isNotEmpty;
    final hasStatusFilter = _statuses.isNotEmpty;
    final category = _categoryID == null
        ? null
        : provider.categories.cast<Map<String, dynamic>?>().firstWhere(
            (row) => row?['id']?.toString() == _categoryID,
            orElse: () => null,
          );
    final categoryName = category?['name']?.toString();
    final isFilteredEmpty = hasSearch || hasStatusFilter;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyArt(icon: Icons.inventory_2_outlined),
            const SizedBox(height: 18),
            Text(
              isFilteredEmpty
                  ? 'Barang tidak ditemukan'
                  : categoryName != null
                  ? 'Belum ada barang di $categoryName'
                  : 'Belum ada barang inventory',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              isFilteredEmpty
                  ? 'Coba ubah kata pencarian atau filter yang sedang digunakan.'
                  : categoryName != null
                  ? 'Tambahkan barang pertama untuk kategori ini.'
                  : 'Tambahkan barang pertama agar stok dapat mulai dipantau.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppPalette.muted,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: isFilteredEmpty ? _resetFilters : _showAddItem,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.primary,
                side: const BorderSide(color: AppPalette.primary),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                isFilteredEmpty ? Icons.refresh_rounded : Icons.add_rounded,
                size: 19,
              ),
              label: Text(
                isFilteredEmpty
                    ? 'RESET PENCARIAN & FILTER'
                    : categoryName != null
                    ? 'TAMBAH DI $categoryName'.toUpperCase()
                    : 'TAMBAH BARANG',
                style: const TextStyle(fontSize: 12, fontWeight: AppFont.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _categoryID = widget.initialCategoryID;
      _statuses.clear();
      _unitFilter = null;
      _dateRange = const InventoryDateRange();
    });
    _ensureActiveChipVisible(force: true);
  }

  bool _matchesFilters(Map<String, dynamic> item) {
    if (_categoryID != null && item['category_id']?.toString() != _categoryID) {
      return false;
    }
    if (_unitFilter != null &&
        item['unit']?.toString().toLowerCase() != _unitFilter!.toLowerCase()) {
      return false;
    }
    if (!_dateRange.isEmpty &&
        !_dateRange.contains(
          DateTime.tryParse(item['updated_at']?.toString() ?? '')?.toLocal(),
        )) {
      return false;
    }
    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty &&
        !item['name'].toString().toLowerCase().contains(query) &&
        !item['category_name'].toString().toLowerCase().contains(query)) {
      return false;
    }
    if (_statuses.isEmpty) return true;
    return _statuses.contains(_status(item).$1);
  }

  (String, String, Color) _status(Map<String, dynamic> item) {
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    if (stock <= 0) return ('out', 'HABIS', const Color(0xFFF52F55));
    if (stock <= minimum) return ('low', 'HAMPIR HABIS', AppPalette.warning);
    return ('safe', 'AMAN', const Color(0xFF22B573));
  }

  /// Urutan satuan: KG, PCS, M² lebih dulu, sisanya sesuai abjad.
  static int _compareUnit(String a, String b) {
    const order = ['KG', 'PCS', 'M²'];
    int rank(String u) {
      final i = order.indexOf(u.toUpperCase());
      return i >= 0 ? i : order.length;
    }

    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0 ? byRank : a.compareTo(b);
  }

  Future<void> _showFilter() async {
    final provider = context.read<InventoryProvider>();
    if (provider.units.isEmpty) provider.fetchUnits();
    var category = _categoryID;
    var unit = _unitFilter;
    var range = _dateRange;
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final categories = ctx.watch<InventoryProvider>().categories;
          final units = {
            for (final u in ctx.watch<InventoryProvider>().units)
              u['name'].toString(),
            for (final i in ctx.watch<InventoryProvider>().items)
              if ((i['unit']?.toString() ?? '').isNotEmpty)
                i['unit'].toString(),
          }.toList()..sort(_compareUnit);
          final hasFilter =
              (!_isCategoryScope && category != null) ||
              unit != null ||
              !range.isEmpty;
          InputDecoration deco() => InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFD5DAE0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppPalette.primary),
            ),
          );
          return Dialog(
            alignment: Alignment.topCenter,
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.fromLTRB(14, 120, 14, 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_isCategoryScope) ...[
                      inventoryFilterLabel('Pilihan Kategori'),
                      DropdownButtonFormField<String?>(
                        initialValue: category,
                        isExpanded: true,
                        dropdownColor: Colors.white,
                        decoration: deco(),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Semua'),
                          ),
                          for (final c in categories)
                            DropdownMenuItem(
                              value: c['id']?.toString(),
                              child: Text(c['name']?.toString() ?? '-'),
                            ),
                        ],
                        onChanged: (v) => setLocal(() => category = v),
                      ),
                    ],
                    inventoryFilterLabel('Pilih Satuan'),
                    DropdownButtonFormField<String?>(
                      initialValue: units.contains(unit) ? unit : null,
                      isExpanded: true,
                      dropdownColor: Colors.white,
                      decoration: deco(),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Semua'),
                        ),
                        for (final u in units)
                          DropdownMenuItem(value: u, child: Text(u)),
                      ],
                      onChanged: (v) => setLocal(() => unit = v),
                    ),
                    InventoryDateRangeFields(
                      value: range,
                      onChanged: (v) => setLocal(() => range = v),
                    ),
                    inventoryFilterActions(
                      hasFilter: hasFilter,
                      onReset: () {
                        if (!hasFilter) {
                          Navigator.pop(ctx);
                          return;
                        }
                        setLocal(() {
                          if (!_isCategoryScope) category = null;
                          unit = null;
                          range = const InventoryDateRange();
                        });
                      },
                      onApply: () => Navigator.pop(ctx, true),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _categoryID = category;
        _unitFilter = unit;
        _dateRange = range;
      });
    }
  }

  Future<void> _showAddItem() => _showItemEditor();

  Future<void> _showEditItem(Map<String, dynamic> item) =>
      _showItemEditor(item: item);

  Future<void> _showItemDetail(Map<String, dynamic> item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => InventoryItemDetailScreen(item: item)),
    );
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text('${item['name']} akan diarsipkan dari inventory.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      final provider = context.read<InventoryProvider>();
      final deleted = await provider.deleteItem(item['id'].toString());
      if (!deleted && mounted) {
        CustomToast.show(
          context,
          message: provider.error ?? 'Barang gagal diarsipkan',
          isError: true,
        );
      }
    }
  }

  Future<void> _showItemEditor({Map<String, dynamic>? item}) async {
    final provider = context.read<InventoryProvider>();
    await InventoryItemEditorSheet.show(
      context,
      categories: provider.categories,
      item: item,
      initialCategoryID: _categoryID,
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
          }) => provider.saveItem(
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
          ),
    );
  }
}

class _StockStatusExplanation extends StatelessWidget {
  const _StockStatusExplanation({
    required this.bg,
    required this.color,
    required this.label,
    required this.description,
  });

  final Color bg;
  final Color color;
  final String label;
  final String description;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: AppFont.w700,
            color: color,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          description,
          style: const TextStyle(
            fontSize: 11.5,
            height: 1.35,
            color: AppPalette.ink,
          ),
        ),
      ),
    ],
  );
}
