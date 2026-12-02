import 'dart:async';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

class InventoryUpdateStockScreen extends StatefulWidget {
  const InventoryUpdateStockScreen({super.key, this.initialItemID});

  final String? initialItemID;
  @override
  State<InventoryUpdateStockScreen> createState() =>
      _InventoryUpdateStockScreenState();
}

class _InventoryUpdateStockScreenState
    extends State<InventoryUpdateStockScreen> {
  final _search = TextEditingController();
  final Map<String, GlobalKey> _categoryChipKeys = {};
  String? _categoryID;
  bool _openedInitialItem = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<InventoryProvider>();
      await provider.fetchOverview();
      if (!mounted || widget.initialItemID == null || _openedInitialItem) {
        return;
      }
      final matches = provider.items.where(
        (item) => item['id']?.toString() == widget.initialItemID,
      );
      if (matches.isNotEmpty) {
        _openedInitialItem = true;
        await _editDraft(matches.first);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final query = _search.text.trim().toLowerCase();
    final items = provider.items
        .where(
          (item) =>
              (_categoryID == null ||
                  item['category_id']?.toString() == _categoryID) &&
              (query.isEmpty ||
                  item['name'].toString().toLowerCase().contains(query)),
        )
        .toList();
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _showAddItem,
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
                  Row(
                    children: [
                      _back(context),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update Stok',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Catat barang masuk atau stok yang digunakan',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Cari barang...',
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        color: AppPalette.muted,
                      ),
                      prefixIcon: const Icon(Icons.search_rounded, size: 21),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded, size: 19),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: AppBorderSides.card,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: AppBorderSides.card,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(left: 18, right: 8),
                      child: Row(
                        children: [
                          _chip(null, 'Semua', provider.items.length),
                          ...provider.categories.map(
                            (category) => _chip(
                              category['id']?.toString(),
                              category['name']?.toString() ?? '-',
                              provider.items
                                  .where(
                                    (item) =>
                                        item['category_id'] == category['id'],
                                  )
                                  .length,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 18),
                    child: IconButton(
                      tooltip: 'Pilih kategori',
                      onPressed: () => _showCategoryFilter(
                        provider.categories,
                        provider.items,
                      ),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(40, 40),
                        backgroundColor: _categoryID == null
                            ? Colors.white
                            : AppPalette.primarySoft,
                        foregroundColor: _categoryID == null
                            ? AppPalette.ink
                            : AppPalette.primary,
                        side: BorderSide(
                          color: _categoryID == null
                              ? const Color(0xFFE6EAF0)
                              : AppPalette.primaryBorder,
                        ),
                      ),
                      icon: Badge(
                        isLabelVisible: _categoryID != null,
                        smallSize: 7,
                        backgroundColor: AppPalette.primary,
                        child: const Icon(Icons.tune_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Row(
                children: [
                  const Text(
                    'Daftar Barang',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${items.length} barang',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: AppFont.w600,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? _emptyState(query.isNotEmpty)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) => _item(items[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String? id, String label, int count) {
    final active = _categoryID == id;
    return Padding(
      key: _categoryChipKey(id),
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        showCheckmark: false,
        selected: active,
        onSelected: (_) => _selectCategory(id),
        selectedColor: AppPalette.primary,
        backgroundColor: const Color(0xFFF5F7F9),
        side: BorderSide(
          color: active ? AppPalette.primary : const Color(0xFFE9ECF0),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: .2)
                    : Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: AppFont.w800,
                  color: active ? Colors.white : AppPalette.primary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(label),
          ],
        ),
        labelStyle: TextStyle(
          fontSize: 11,
          color: active ? Colors.white : AppPalette.ink,
        ),
      ),
    );
  }

  GlobalKey _categoryChipKey(String? id) =>
      _categoryChipKeys.putIfAbsent(id ?? '__all__', GlobalKey.new);

  void _selectCategory(String? id) {
    setState(() => _categoryID = id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chipContext = _categoryChipKey(id).currentContext;
      if (!mounted || chipContext == null) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: .5,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _showCategoryFilter(
    List<Map<String, dynamic>> categories,
    List<Map<String, dynamic>> items,
  ) async {
    final searchController = TextEditingController();
    var query = '';
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, local) {
          final filtered = categories.where((category) {
            final name = category['name']?.toString().toLowerCase() ?? '';
            return query.isEmpty || name.contains(query);
          }).toList();
          int countFor(String? id) => id == null
              ? items.length
              : items
                    .where((item) => item['category_id']?.toString() == id)
                    .length;

          return SafeArea(
            top: false,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * .78,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E5E9),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pilih Kategori',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.ink,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Temukan barang tanpa harus mengingat namanya.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF5F6F8),
                          ),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: TextField(
                      controller: searchController,
                      autofocus: categories.length > 8,
                      onChanged: (value) =>
                          local(() => query = value.trim().toLowerCase()),
                      decoration: InputDecoration(
                        hintText: 'Cari kategori...',
                        hintStyle: const TextStyle(
                          fontSize: 14,
                          color: AppPalette.muted,
                        ),
                        prefixIcon: const Icon(Icons.search_rounded, size: 21),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: AppBorderSides.card,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: AppBorderSides.card,
                        ),
                      ),
                    ),
                  ),
                  Flexible(
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 42,
                                    color: AppPalette.muted,
                                  ),
                                  SizedBox(height: 10),
                                  Text(
                                    'Kategori tidak ditemukan',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: AppFont.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            children: [
                              if (query.isEmpty)
                                _categoryFilterTile(
                                  label: 'Semua kategori',
                                  count: countFor(null),
                                  allCategories: true,
                                  selected: _categoryID == null,
                                  onTap: () =>
                                      Navigator.pop(sheetContext, '__all__'),
                                ),
                              ...filtered.map((category) {
                                final id = category['id']?.toString() ?? '';
                                return _categoryFilterTile(
                                  label:
                                      category['name']?.toString() ??
                                      'Tanpa nama',
                                  count: countFor(id),
                                  iconKey: category['icon_key']?.toString(),
                                  selected: _categoryID == id,
                                  onTap: () => Navigator.pop(sheetContext, id),
                                );
                              }),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    searchController.dispose();
    if (!mounted || selected == null) return;
    _selectCategory(selected == '__all__' ? null : selected);
  }

  Widget _categoryFilterTile({
    required String label,
    required int count,
    String? iconKey,
    bool allCategories = false,
    required bool selected,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? AppPalette.primarySoft : const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppPalette.primaryBorder
                  : const Color(0xFFEDEFF3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : const Color(0xFFF0F3F6),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: allCategories
                    ? Icon(
                        Icons.grid_view_rounded,
                        size: 19,
                        color: selected ? AppPalette.primary : AppPalette.muted,
                      )
                    : Padding(
                        padding: const EdgeInsets.all(7),
                        child: Image.asset(
                          'assets/icons/inventory/category_options/${iconKey?.isNotEmpty == true ? iconKey : 'category_icon_05.webp'}',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) {
                            final visual = _categoryVisual(label);
                            return Image.asset(
                              'assets/icons/inventory/${visual.$1}',
                              fit: BoxFit.contain,
                            );
                          },
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppPalette.ink,
                    fontWeight: selected ? AppFont.w700 : AppFont.w600,
                  ),
                ),
              ),
              Text(
                '$count barang',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppPalette.muted,
                  fontWeight: AppFont.w600,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                size: 20,
                color: selected ? AppPalette.primary : AppPalette.muted,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _emptyState(bool searching) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppPalette.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              searching ? Icons.search_off_rounded : Icons.inventory_2_outlined,
              size: 30,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            searching ? 'Barang tidak ditemukan' : 'Belum ada barang',
            style: const TextStyle(fontSize: 16, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 5),
          Text(
            searching
                ? 'Coba gunakan kata pencarian atau kategori lain.'
                : 'Tambahkan barang terlebih dahulu untuk memperbarui stok.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppPalette.muted,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _showAddItem() async {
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
          }) async {
            final saved = await provider.saveItem(
              name: name,
              categoryID: categoryID,
              unit: unit,
              usageUnit: usageUnit,
              usageConversion: usageConversion,
              initialStock: initialStock,
              minimumStock: minimumStock,
              purchaseTotal: purchaseTotal,
            );
            if (!saved && mounted) {
              CustomToast.show(
                context,
                message: provider.error ?? 'Barang gagal disimpan',
                isError: true,
              );
            }
            return saved;
          },
    );
  }

  Widget _item(Map<String, dynamic> item) {
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    final statusLabel = stock <= 0
        ? 'HABIS'
        : stock <= minimum
        ? 'MENIPIS'
        : 'AMAN';
    final statusColor = stock <= 0
        ? AppPalette.danger
        : stock <= minimum
        ? const Color(0xFFFFA33A)
        : const Color(0xFF22B573);
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final visual = _categoryVisual(category);
    return InkWell(
      onTap: () => _editDraft(item),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: AppDecorations.card(radius: 14, shadow: const []),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: visual.$2,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Image.asset(
                'assets/icons/inventory/${visual.$1}',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 13),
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
                  const SizedBox(height: 2),
                  Text(
                    category,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: AppFont.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'STOK SAAT INI',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: AppFont.w700,
                    color: AppPalette.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_qty(stock)} ${item['unit'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 17,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  (String, Color) _categoryVisual(String name) {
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

  Future<void> _editDraft(Map<String, dynamic> item) async {
    var type = 'in';
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final unit = item['unit']?.toString() ?? '';
    final normalizedUnit = unit.trim().toLowerCase();
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final visual = _categoryVisual(category);
    final isKilogram = normalizedUnit == 'kg' || normalizedUnit == 'kilogram';
    final isLiter = normalizedUnit == 'l' || normalizedUnit.contains('liter');
    final supportsSubunit = isKilogram || isLiter;
    final subunit = isKilogram ? 'gram' : 'ml';
    final inputUnits = <String>[unit, if (supportsSubunit) subunit];
    var quantity = supportsSubunit ? .1 : 1.0;
    var inputUnit = unit;
    var reviewing = false;
    var saving = false;
    var completed = false;
    final quantityController = TextEditingController(text: _qty(quantity));
    final noteController = TextEditingController();
    final purchaseController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, local) {
          final after = stock + (type == 'in' ? quantity : -quantity);
          final inputFactor = inputUnit == subunit ? 1000.0 : 1.0;
          final displayedQuantity = quantity * inputFactor;
          final step = inputUnit == unit && supportsSubunit ? .1 : 1.0;
          final displayedUnit = inputUnit;
          if (completed) {
            return _buildInlineSuccessSheet(
              item: item,
              type: type,
              displayQuantity: displayedQuantity,
              displayUnit: displayedUnit,
              before: stock,
              after: after,
              onDone: () => Navigator.pop(sheetContext),
            );
          }
          if (reviewing) {
            return _buildInlineConfirmationSheet(
              item: item,
              type: type,
              quantity: quantity,
              displayQuantity: displayedQuantity,
              displayUnit: displayedUnit,
              before: stock,
              after: after,
              note: noteController.text.trim(),
              purchaseTotal: double.tryParse(
                purchaseController.text.replaceAll('.', '').replaceAll(',', ''),
              ),
              saving: saving,
              onBack: () => local(() => reviewing = false),
              onSubmit: () async {
                local(() => saving = true);
                final data = await context
                    .read<InventoryProvider>()
                    .batchUpdateStock([
                      {
                        'item_id': item['id'],
                        'type': type,
                        'quantity': displayedQuantity,
                        'unit': displayedUnit,
                        'note': noteController.text.trim(),
                        if (type == 'in' &&
                            purchaseController.text.trim().isNotEmpty)
                          'purchase_total': double.tryParse(
                            purchaseController.text
                                .replaceAll('.', '')
                                .replaceAll(',', ''),
                          ),
                      },
                    ]);
                if (!sheetContext.mounted) return;
                if (data != null) {
                  local(() {
                    saving = false;
                    completed = true;
                  });
                  unawaited(_playSuccessSound());
                  return;
                }
                local(() => saving = false);
                CustomToast.show(
                  sheetContext,
                  message:
                      context.read<InventoryProvider>().error ??
                      'Perubahan stok gagal disimpan',
                  isError: true,
                );
              },
            );
          }
          final mediaQuery = MediaQuery.of(context);
          final keyboardHeight = mediaQuery.viewInsets.bottom;
          final availableHeight =
              mediaQuery.size.height -
              keyboardHeight -
              mediaQuery.viewPadding.top -
              12;
          return AnimatedPadding(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(bottom: keyboardHeight),
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: availableHeight),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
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
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: visual.$2,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Image.asset(
                                'assets/icons/inventory/${visual.$1}',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['name'].toString(),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: AppFont.w800,
                                    ),
                                  ),
                                  Text(
                                    category,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFFF5F6F8),
                              ),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEDEFF3)),
                          ),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Stok saat ini',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: AppFont.w600,
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ),
                              Text(
                                '${_qty(stock)} $unit',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'JENIS PERUBAHAN',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Container(
                          width: double.infinity,
                          height: 46,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F2F5),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Stack(
                            children: [
                              AnimatedAlign(
                                duration: const Duration(milliseconds: 230),
                                curve: Curves.easeOutCubic,
                                alignment: type == 'in'
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
                                child: FractionallySizedBox(
                                  widthFactor: .5,
                                  heightFactor: 1,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(9),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x12000000),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  _typeOption(
                                    label: '↑ MASUK',
                                    selected: type == 'in',
                                    color: const Color(0xFF22B573),
                                    onTap: () {
                                      FocusScope.of(context).unfocus();
                                      local(() => type = 'in');
                                    },
                                  ),
                                  _typeOption(
                                    label: '↓ KELUAR',
                                    selected: type == 'out',
                                    color: AppPalette.danger,
                                    onTap: () {
                                      FocusScope.of(context).unfocus();
                                      local(() => type = 'out');
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'JUMLAH PERUBAHAN',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: AppFont.w700,
                                  color: AppPalette.muted,
                                ),
                              ),
                            ),
                            if (inputUnits.length > 1)
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F2F5),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: inputUnits.map((option) {
                                    return _inputUnitOption(
                                      option,
                                      selected: inputUnit == option,
                                      onTap: () => local(() {
                                        FocusScope.of(context).unfocus();
                                        inputUnit = option;
                                        final factor = option == subunit
                                            ? 1000.0
                                            : 1.0;
                                        quantityController.text = _qty(
                                          quantity * factor,
                                        );
                                      }),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F8FA),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE8EBEF)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _quantityButton(
                                Icons.remove_rounded,
                                displayedQuantity > step
                                    ? () => local(() {
                                        final next = (displayedQuantity - step)
                                            .clamp(step, double.infinity);
                                        quantity = next / inputFactor;
                                        quantityController.text = _qty(next);
                                      })
                                    : null,
                              ),
                              SizedBox(
                                width: 138,
                                child: TextField(
                                  controller: quantityController,
                                  onTapOutside: (_) =>
                                      FocusScope.of(context).unfocus(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*[\.,]?\d{0,3}'),
                                    ),
                                  ],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: AppFont.w800,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    filled: false,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 8,
                                    ),
                                    border: InputBorder.none,
                                    suffixText: displayedUnit,
                                    suffixStyle: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: AppFont.w700,
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                  onChanged: (value) => local(() {
                                    final input =
                                        double.tryParse(
                                          value.replaceAll(',', '.'),
                                        ) ??
                                        0;
                                    quantity = input / inputFactor;
                                  }),
                                ),
                              ),
                              _quantityButton(
                                Icons.add_rounded,
                                () => local(() {
                                  final next = displayedQuantity + step;
                                  quantity = next / inputFactor;
                                  quantityController.text = _qty(next);
                                }),
                              ),
                            ],
                          ),
                        ),
                        if (inputUnit != unit && quantity > 0) ...[
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.center,
                            child: Text(
                              '${_qty(quantity)} $unit = '
                              '${_qty(displayedQuantity)} $displayedUnit',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppPalette.muted,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        if (type == 'in') ...[
                          const Text(
                            'HARGA PEMBELIAN TOTAL (OPSIONAL)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: AppFont.w700,
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            controller: purchaseController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              hintText: 'Contoh: 120000',
                              prefixText: 'Rp ',
                              prefixIcon: const Icon(
                                Icons.payments_outlined,
                                size: 19,
                                color: AppPalette.muted,
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF7F8FA),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFFE8EBEF),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppPalette.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Isi total harga pembelian, bukan harga per satuan.',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        const Text(
                          'CATATAN (OPSIONAL)',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: AppFont.w700,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 7),
                        TextField(
                          controller: noteController,
                          maxLength: 255,
                          minLines: 1,
                          maxLines: 2,
                          textCapitalization: TextCapitalization.sentences,
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                          decoration: InputDecoration(
                            hintText: 'Contoh: Pemakaian operasional harian',
                            hintStyle: const TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                            counterText: '',
                            prefixIcon: const Icon(
                              Icons.notes_rounded,
                              size: 19,
                              color: AppPalette.muted,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF7F8FA),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFE8EBEF),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppPalette.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: after < 0
                                ? const Color(0xFFFFF0F0)
                                : const Color(0xFFEFFAF4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Text(
                                'Stok setelah update',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: AppFont.w600,
                                  color: AppPalette.ink,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_qty(after)} ${item['unit'] ?? ''}',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: after < 0
                                      ? AppPalette.danger
                                      : const Color(0xFF22B573),
                                  fontWeight: AppFont.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (after < 0) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Jumlah stok keluar melebihi stok yang tersedia.',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: AppFont.w600,
                              color: AppPalette.danger,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: after < 0 || quantity <= 0
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  local(() => reviewing = true);
                                },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            backgroundColor: AppPalette.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('LANJUT KONFIRMASI'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    // The modal route still owns TextFields for a few frames while its closing
    // animation is being removed. Disposing immediately can make those fields
    // rebuild with an already-disposed controller when the provider refreshes.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    quantityController.dispose();
    noteController.dispose();
    purchaseController.dispose();
    if (completed && mounted) {
      if (!mounted) return;
      await context.read<InventoryProvider>().fetchOverview();
    }
  }

  Widget _buildInlineSuccessSheet({
    required Map<String, dynamic> item,
    required String type,
    required double displayQuantity,
    required String displayUnit,
    required double before,
    required double after,
    required VoidCallback onDone,
  }) {
    final isIncoming = type == 'in';
    final unit = item['unit']?.toString() ?? '';
    final accent = isIncoming ? const Color(0xFF22B573) : AppPalette.danger;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE4E7EB),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 66,
              height: 66,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F8EF),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(0xFF22B573),
                  child: Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 13),
            const Text(
              'Update Stok Berhasil',
              style: TextStyle(fontSize: 19, fontWeight: AppFont.w800),
            ),
            const SizedBox(height: 3),
            const Text(
              'Perubahan stok berhasil disimpan.',
              style: TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: AppDecorations.card(radius: 16, shadow: const []),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item['category_name']?.toString() ?? 'Tanpa kategori',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                  ),
                  _confirmationRow('Stok sebelumnya', '${_qty(before)} $unit'),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    isIncoming ? 'Stok masuk' : 'Stok keluar',
                    '${isIncoming ? '+' : '-'}${_qty(displayQuantity)} $displayUnit',
                    valueColor: accent,
                  ),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    'Stok sekarang',
                    '${_qty(after)} $unit',
                    valueColor: accent,
                    emphasized: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onDone,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: const Text('SELESAI'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _playSuccessSound() async {
    final player = AudioPlayer();
    try {
      await player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {},
          ),
          android: AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(1);
      await player.play(AssetSource('sounds/success_warm.wav'));
      await player.onPlayerComplete.first.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } catch (error) {
      debugPrint('Inventory success sound playback failed: $error');
    } finally {
      await player.dispose();
    }
  }

  Widget _buildInlineConfirmationSheet({
    required Map<String, dynamic> item,
    required String type,
    required double quantity,
    required double displayQuantity,
    required String displayUnit,
    required double before,
    required double after,
    required String note,
    required double? purchaseTotal,
    required bool saving,
    required VoidCallback onBack,
    required Future<void> Function() onSubmit,
  }) {
    final isIncoming = type == 'in';
    final unit = item['unit']?.toString() ?? '';
    final accent = isIncoming ? const Color(0xFF22B573) : AppPalette.danger;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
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
                IconButton(
                  onPressed: saving ? null : onBack,
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF5F6F8),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Konfirmasi Update Stok',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Pastikan perubahan berikut sudah benar.',
                        style: TextStyle(fontSize: 11, color: AppPalette.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: AppDecorations.card(radius: 16, shadow: const []),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? '-',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item['category_name']?.toString() ?? 'Tanpa kategori',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                  ),
                  _confirmationRow('Stok saat ini', '${_qty(before)} $unit'),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    isIncoming ? 'Stok masuk' : 'Stok keluar',
                    '${isIncoming ? '+' : '-'}${_qty(displayQuantity)} $displayUnit',
                    valueColor: accent,
                  ),
                  const SizedBox(height: 11),
                  _confirmationRow(
                    'Stok setelah update',
                    '${_qty(after)} $unit',
                    valueColor: accent,
                    emphasized: true,
                  ),
                  if (isIncoming &&
                      purchaseTotal != null &&
                      purchaseTotal > 0) ...[
                    const SizedBox(height: 11),
                    _confirmationRow(
                      'Harga pembelian',
                      'Rp${NumberFormat.decimalPattern('id_ID').format(purchaseTotal)}',
                    ),
                    const SizedBox(height: 11),
                    _confirmationRow(
                      'Harga per $unit',
                      'Rp${NumberFormat.decimalPattern('id_ID').format(purchaseTotal / quantity)}',
                    ),
                  ],
                  if (note.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: Color(0xFFEEF0F3)),
                    ),
                    const Text(
                      'Catatan',
                      style: TextStyle(fontSize: 10, color: AppPalette.muted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      note,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: saving ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(saving ? 'MENYIMPAN...' : 'KONFIRMASI UPDATE STOK'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _confirmationRow(
    String label,
    String value, {
    Color valueColor = AppPalette.ink,
    bool emphasized = false,
  }) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppPalette.muted),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontSize: emphasized ? 16 : 13,
          fontWeight: emphasized ? AppFont.w800 : AppFont.w700,
          color: valueColor,
        ),
      ),
    ],
  );

  Widget _quantityButton(IconData icon, VoidCallback? onPressed) => IconButton(
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: onPressed == null
          ? const Color(0xFFE9ECF0)
          : const Color(0xFFFFE7DE),
      foregroundColor: onPressed == null
          ? AppPalette.muted
          : AppPalette.primary,
      minimumSize: const Size(38, 38),
    ),
    icon: Icon(icon, size: 20),
  );

  Widget _inputUnitOption(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? Colors.white : Colors.transparent,
    borderRadius: BorderRadius.circular(7),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x10000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: selected ? AppPalette.primary : AppPalette.muted,
            fontWeight: selected ? AppFont.w700 : AppFont.w600,
          ),
        ),
      ),
    ),
  );

  Widget _typeOption({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: double.infinity,
        alignment: Alignment.center,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 150),
          style: TextStyle(
            fontSize: 11,
            fontWeight: AppFont.w700,
            color: selected ? color : AppPalette.muted,
          ),
          child: Text(label),
        ),
      ),
    ),
  );

  String _qty(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}

Widget _back(BuildContext context) => InkWell(
  onTap: () => Navigator.pop(context),
  child: Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE9EAEC)),
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.chevron_left_rounded, size: 24),
  ),
);
