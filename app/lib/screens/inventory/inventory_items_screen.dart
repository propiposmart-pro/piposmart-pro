import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:piposmart_pro/screens/inventory/inventory_item_detail_screen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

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
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final rows = provider.items.where(_matchesFilters).toList();
    if (!_isCategoryScope && _lastEnsuredCategoryID != _categoryID) {
      _ensureActiveChipVisible();
    }
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: provider.categories.isEmpty ? null : _showAddItem,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'TAMBAH BARANG',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Column(
                children: [
                  _header(provider),
                  const SizedBox(height: 14),
                  _search(),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            _isCategoryScope
                ? _availabilityChips(provider)
                : _categoryChips(provider),
            const SizedBox(height: 12),
            Expanded(
              child: provider.isLoading && !provider.hasLoaded
                  ? const InventoryShimmer(itemCount: 6)
                  : rows.isEmpty
                  ? _emptyState(provider)
                  : RefreshIndicator(
                      onRefresh: provider.fetchOverview,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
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
    return Row(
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
        Expanded(
          child: Text(
            _isCategoryScope ? categoryName : 'Semua Barang',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: AppFont.w800),
          ),
        ),
        if (_isCategoryScope)
          IconButton(
            tooltip: 'Arti status stok',
            onPressed: _showStockStatusInfo,
            style: IconButton.styleFrom(
              backgroundColor: AppPalette.primarySoft,
              foregroundColor: AppPalette.primary,
              side: const BorderSide(color: AppPalette.primaryBorder),
            ),
            icon: const Icon(Icons.info_outline_rounded, size: 20),
          )
        else
          IconButton(
            onPressed: _showFilter,
            style: IconButton.styleFrom(
              backgroundColor: _statuses.isEmpty && _categoryID == null
                  ? Colors.transparent
                  : const Color(0xFFFFEEE8),
              side: BorderSide(
                color: _statuses.isEmpty && _categoryID == null
                    ? const Color(0xFFE9EAEC)
                    : AppPalette.primaryBorder,
              ),
            ),
            icon: Badge(
              isLabelVisible: _statuses.isNotEmpty || _categoryID != null,
              smallSize: 7,
              backgroundColor: AppPalette.primary,
              child: Icon(
                Icons.filter_list_rounded,
                color: _statuses.isEmpty && _categoryID == null
                    ? AppPalette.ink
                    : AppPalette.primary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _search() => TextField(
    controller: _searchController,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: 'Cari barang...',
      hintStyle: const TextStyle(fontSize: 14, color: AppPalette.muted),
      prefixIcon: const Icon(Icons.search_rounded, size: 21),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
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

  Widget _categoryChips(InventoryProvider provider) => SizedBox(
    height: 42,
    child: SingleChildScrollView(
      controller: _categoryScrollController,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _chip(null, 'Semua', provider.items.length),
          ...provider.categories.map((category) {
            final id = category['id']?.toString();
            final count = provider.items
                .where((item) => item['category_id']?.toString() == id)
                .length;
            return _chip(id, category['name']?.toString() ?? '-', count);
          }),
        ],
      ),
    ),
  );

  Widget _availabilityChips(InventoryProvider provider) {
    final scopedItems = provider.items
        .where(
          (item) => item['category_id']?.toString() == widget.initialCategoryID,
        )
        .toList();
    final options = <(String?, String)>[
      (null, 'Semua'),
      ('safe', 'Aman'),
      ('low', 'Menipis'),
      ('out', 'Habis'),
    ];
    return SizedBox(
      height: 42,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            ...options.map((option) {
              final selected = option.$1 == null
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
                  onSelected: (_) => setState(() {
                    _statuses = option.$1 == null ? {} : {option.$1!};
                  }),
                  showCheckmark: false,
                  side: BorderSide.none,
                  backgroundColor: Colors.white,
                  selectedColor: AppPalette.primary,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: .22)
                              : AppPalette.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(option.$2),
                    ],
                  ),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppPalette.ink,
                    fontSize: 11,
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
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4E7EB),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Arti Status Stok',
                style: TextStyle(fontSize: 18, fontWeight: AppFont.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Status dihitung dari stok saat ini dan batas minimum barang.',
                style: TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
              const SizedBox(height: 18),
              const _StockStatusExplanation(
                color: Color(0xFF22B573),
                icon: Icons.check_circle_outline_rounded,
                label: 'Aman',
                description: 'Stok masih di atas batas minimum.',
              ),
              const SizedBox(height: 12),
              const _StockStatusExplanation(
                color: AppPalette.warning,
                icon: Icons.warning_amber_rounded,
                label: 'Menipis',
                description:
                    'Stok masih ada, tetapi sudah mencapai atau di bawah batas minimum.',
              ),
              const SizedBox(height: 12),
              const _StockStatusExplanation(
                color: AppPalette.danger,
                icon: Icons.error_outline_rounded,
                label: 'Habis',
                description: 'Jumlah stok sudah 0 atau kurang.',
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _chip(String? id, String label, int count) {
    final selected = _categoryID == id;
    return Padding(
      key: _chipKeys.putIfAbsent(id ?? '__all__', GlobalKey.new),
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) => _selectCategory(id),
        showCheckmark: false,
        side: BorderSide.none,
        backgroundColor: Colors.white,
        selectedColor: AppPalette.primary,
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: .22)
                    : AppPalette.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: AppFont.w700,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(label),
          ],
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppPalette.ink,
          fontSize: 11,
        ),
      ),
    );
  }

  void _selectCategory(String? id) {
    setState(() => _categoryID = id);
    _ensureActiveChipVisible(force: true);
  }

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
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFFFEEE8),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFilteredEmpty
                    ? Icons.search_off_rounded
                    : Icons.inventory_2_outlined,
                size: 32,
                color: AppPalette.primary,
              ),
            ),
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
      _categoryID = null;
      _statuses.clear();
    });
    _ensureActiveChipVisible(force: true);
  }

  bool _matchesFilters(Map<String, dynamic> item) {
    if (_categoryID != null && item['category_id']?.toString() != _categoryID) {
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
    if (stock <= minimum) return ('low', 'MENIPIS', AppPalette.warning);
    return ('safe', 'AMAN', const Color(0xFF22B573));
  }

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

  Future<void> _showFilter() async {
    var category = _categoryID;
    var statuses = {..._statuses};
    final categories = context.read<InventoryProvider>().categories;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final selectedCategory = category == null
                ? 'Semua kategori'
                : categories
                      .firstWhere(
                        (row) => row['id']?.toString() == category,
                        orElse: () => const {'name': 'Semua kategori'},
                      )['name']
                      .toString();
            final statusFilterCount = statuses.length == 3
                ? 0
                : statuses.length;
            final activeCount = (category == null ? 0 : 1) + statusFilterCount;
            return Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE4E7EB),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEE8),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: AppPalette.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Filter Barang',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Tampilkan barang yang lebih spesifik.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: activeCount == 0
                              ? null
                              : () => setSheetState(() {
                                  category = null;
                                  statuses.clear();
                                }),
                          child: const Text('Reset'),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF5F6F8),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Kategori',
                      style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Pilih satu kategori barang.',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted),
                    ),
                    const SizedBox(height: 7),
                    InkWell(
                      onTap: () async {
                        final selected = await _showFilterCategoryPicker(
                          sheetContext,
                          categories,
                          category,
                        );
                        if (selected.didSelect) {
                          setSheetState(() => category = selected.id);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          prefixIcon: const Icon(
                            Icons.category_outlined,
                            size: 20,
                            color: AppPalette.muted,
                          ),
                          suffixIcon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFFAFBFC),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 15,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFE6EAF0),
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          selectedCategory,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Status stok',
                      style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Pilih satu atau beberapa status.',
                      style: TextStyle(fontSize: 11, color: AppPalette.muted),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          [
                                (
                                  'safe',
                                  'Aman',
                                  Icons.check_circle_outline_rounded,
                                  const Color(0xFF22B573),
                                ),
                                (
                                  'low',
                                  'Menipis',
                                  Icons.warning_amber_rounded,
                                  AppPalette.warning,
                                ),
                                (
                                  'out',
                                  'Habis',
                                  Icons.error_outline_rounded,
                                  AppPalette.danger,
                                ),
                              ]
                              .map(
                                (option) => FilterChip(
                                  avatar: Icon(
                                    option.$3,
                                    size: 17,
                                    color: statuses.contains(option.$1)
                                        ? Colors.white
                                        : option.$4,
                                  ),
                                  label: Text(option.$2),
                                  selected: statuses.contains(option.$1),
                                  showCheckmark: false,
                                  selectedColor: option.$4,
                                  backgroundColor: option.$4.withValues(
                                    alpha: .08,
                                  ),
                                  side: BorderSide(
                                    color: statuses.contains(option.$1)
                                        ? option.$4
                                        : option.$4.withValues(alpha: .18),
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: AppFont.w600,
                                    color: statuses.contains(option.$1)
                                        ? Colors.white
                                        : AppPalette.ink,
                                  ),
                                  onSelected: (selected) => setSheetState(() {
                                    selected
                                        ? statuses.add(option.$1)
                                        : statuses.remove(option.$1);
                                  }),
                                ),
                              )
                              .toList(),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F9FB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE9EDF2)),
                      ),
                      child: const Column(
                        children: [
                          _StockStatusExplanation(
                            color: Color(0xFF22B573),
                            icon: Icons.check_circle_outline_rounded,
                            label: 'Aman',
                            description: 'Stok masih di atas batas minimum.',
                          ),
                          SizedBox(height: 9),
                          _StockStatusExplanation(
                            color: AppPalette.warning,
                            icon: Icons.warning_amber_rounded,
                            label: 'Menipis',
                            description:
                                'Stok masih ada, tetapi sudah mencapai atau di bawah batas minimum.',
                          ),
                          SizedBox(height: 9),
                          _StockStatusExplanation(
                            color: AppPalette.danger,
                            icon: Icons.error_outline_rounded,
                            label: 'Habis',
                            description: 'Jumlah stok sudah 0 atau kurang.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _categoryID = category;
                            _statuses = statuses.length == 3 ? {} : statuses;
                          });
                          Navigator.pop(sheetContext);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppPalette.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          activeCount == 0
                              ? 'TAMPILKAN SEMUA BARANG'
                              : 'TERAPKAN FILTER${activeCount > 1 ? ' ($activeCount)' : ''}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (mounted) _ensureActiveChipVisible(force: true);
  }

  Future<({bool didSelect, String? id})> _showFilterCategoryPicker(
    BuildContext parentContext,
    List<Map<String, dynamic>> categories,
    String? selectedID,
  ) async {
    final searchController = TextEditingController();
    var query = '';
    final result = await showModalBottomSheet<String>(
      context: parentContext,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (pickerContext) => StatefulBuilder(
        builder: (context, setPickerState) {
          final visible = categories.where((row) {
            return row['name'].toString().toLowerCase().contains(query);
          }).toList();
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(pickerContext).height * .78,
            ),
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4E7EB),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEE8),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.category_outlined,
                            size: 22,
                            color: AppPalette.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pilih Kategori',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Pilih satu untuk memfilter barang.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(pickerContext),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF5F6F8),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: TextField(
                      controller: searchController,
                      autofocus: categories.length > 8,
                      onChanged: (value) => setPickerState(
                        () => query = value.trim().toLowerCase(),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Cari kategori...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  searchController.clear();
                                  setPickerState(() => query = '');
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                        filled: true,
                        fillColor: const Color(0xFFFAFBFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  Flexible(
                    fit: FlexFit.loose,
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        2,
                        16,
                        MediaQuery.viewPaddingOf(context).bottom + 32,
                      ),
                      itemCount: visible.length + (query.isEmpty ? 1 : 0),
                      itemBuilder: (_, index) {
                        final isAll = query.isEmpty && index == 0;
                        final row = isAll
                            ? null
                            : visible[query.isEmpty ? index - 1 : index];
                        final id = row?['id']?.toString();
                        final selected = id == selectedID;
                        final name =
                            row?['name']?.toString() ?? 'Semua kategori';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () =>
                                Navigator.pop(pickerContext, id ?? '__all__'),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(0xFFFFF1EC)
                                    : const Color(0xFFFAFBFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? AppPalette.primary.withValues(alpha: .4)
                                      : const Color(0xFFEEF0F3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? Colors.white
                                          : const Color(0xFFF1F4F7),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: isAll
                                        ? Icon(
                                            Icons.grid_view_rounded,
                                            size: 19,
                                            color: selected
                                                ? AppPalette.primary
                                                : AppPalette.muted,
                                          )
                                        : Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: Image.asset(
                                              'assets/icons/inventory/category_options/${row?['icon_key']?.toString().isNotEmpty == true ? row!['icon_key'] : 'category_icon_05.webp'}',
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, _, _) => Icon(
                                                Icons.inventory_2_outlined,
                                                size: 19,
                                                color: selected
                                                    ? AppPalette.primary
                                                    : AppPalette.muted,
                                              ),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: selected
                                            ? AppFont.w700
                                            : AppFont.w500,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.chevron_right_rounded,
                                    size: selected ? 22 : 21,
                                    color: selected
                                        ? AppPalette.primary
                                        : AppPalette.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    // Route penutup masih dapat membangun TextField selama animasi keluar.
    // Tunda dispose agar controller tidak dipakai setelah dibuang.
    Future<void>.delayed(
      const Duration(milliseconds: 400),
      searchController.dispose,
    );
    if (result == null) return (didSelect: false, id: selectedID);
    return (didSelect: true, id: result == '__all__' ? null : result);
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
          }) => provider.saveItem(
            id: item?['id']?.toString(),
            name: name,
            categoryID: categoryID,
            unit: unit,
            usageUnit: usageUnit,
            usageConversion: usageConversion,
            minimumStock: minimumStock,
            purchaseTotal: purchaseTotal,
            initialStock: initialStock,
          ),
    );
  }
}

class _StockStatusExplanation extends StatelessWidget {
  const _StockStatusExplanation({
    required this.color,
    required this.icon,
    required this.label,
    required this.description,
  });

  final Color color;
  final IconData icon;
  final String label;
  final String description;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: color),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text.rich(
          TextSpan(
            style: const TextStyle(
              fontSize: 11,
              height: 1.4,
              color: AppPalette.muted,
            ),
            children: [
              TextSpan(
                text: '$label — ',
                style: TextStyle(color: color, fontWeight: AppFont.w700),
              ),
              TextSpan(text: description),
            ],
          ),
          strutStyle: const StrutStyle(
            fontSize: 11,
            height: 1.4,
            forceStrutHeight: true,
          ),
        ),
      ),
    ],
  );
}
