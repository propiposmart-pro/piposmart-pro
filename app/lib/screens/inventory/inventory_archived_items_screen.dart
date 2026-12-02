import 'dart:async';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/inventory_item_detail_screen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

class InventoryArchivedItemsScreen extends StatefulWidget {
  const InventoryArchivedItemsScreen({super.key});

  @override
  State<InventoryArchivedItemsScreen> createState() =>
      _InventoryArchivedItemsScreenState();
}

class _InventoryArchivedItemsScreenState
    extends State<InventoryArchivedItemsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  String? _error;
  String? _restoringID;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  int _loadSeq = 0;

  Future<void> _load([String query = '']) async {
    final seq = ++_loadSeq;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await context.read<InventoryProvider>().fetchArchivedItems(
        query: query,
      );
      if (mounted && seq == _loadSeq) setState(() => _items = items);
    } catch (error) {
      if (mounted && seq == _loadSeq) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted && seq == _loadSeq) setState(() => _loading = false);
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () => _load(value));
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) => AppScaffold(
    backgroundColor: AppPalette.surface,
    body: SafeArea(
      child: Column(
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari barang yang diarsipkan...',
                hintStyle: const TextStyle(color: AppPalette.muted),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _debounce?.cancel();
                          _searchController.clear();
                          _load();
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: AppBorderSides.card,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: AppBorderSides.card,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppPalette.primary),
                ),
              ),
            ),
          ),
          Expanded(child: _content()),
        ],
      ),
    ),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            side: AppBorderSides.card,
          ),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Barang Diarsipkan',
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Barang arsip tidak dihitung dalam stok aktif',
                style: TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _content() {
    if (_loading) {
      return const InventoryShimmer(itemCount: 5);
    }
    if (_error != null) {
      return _EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Barang arsip gagal dimuat',
        subtitle: _error!,
        actionLabel: 'Coba Lagi',
        onAction: () => _load(_searchController.text),
      );
    }
    if (_items.isEmpty) {
      final searching = _searchController.text.trim().isNotEmpty;
      return _EmptyState(
        icon: searching ? Icons.search_off_rounded : Icons.inventory_2_outlined,
        title: searching
            ? 'Barang tidak ditemukan'
            : 'Belum ada barang diarsipkan',
        subtitle: searching
            ? 'Coba gunakan nama barang atau kategori lain.'
            : 'Barang yang diarsipkan akan tersimpan aman di halaman ini.',
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
          child: Row(
            children: [
              const Text(
                'Daftar Barang Arsip',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.ink,
                ),
              ),
              const Spacer(),
              Text(
                '${_items.length} barang',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppPalette.muted,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(_searchController.text),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _itemCard(_items[index]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemCard(Map<String, dynamic> item) {
    final id = item['id']?.toString() ?? '';
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final unit = item['unit']?.toString() ?? '';
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final visual = _categoryVisual(category);
    final busy = _restoringID == id;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _openDetail(item),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: AppDecorations.card(radius: 15, shadow: const []),
          child: Column(
            children: [
              Row(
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? '-',
                          style: const TextStyle(
                            color: AppPalette.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppPalette.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F5F7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'ARSIP',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppPalette.muted,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: Color(0xFFEEF0F3)),
              ),
              Row(
                children: [
                  const Text(
                    'Stok terakhir',
                    style: TextStyle(fontSize: 12, color: AppPalette.muted),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '${_number(stock)} $unit',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: busy ? null : () => _confirmRestore(item),
                    style: TextButton.styleFrom(
                      foregroundColor: AppPalette.primary,
                      backgroundColor: AppPalette.primarySoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                    ),
                    icon: busy
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: InventoryShimmerBox(width: 17, height: 17),
                          )
                        : const Icon(Icons.restore_rounded, size: 19),
                    label: const Text(
                      'Pulihkan',
                      style: TextStyle(fontWeight: FontWeight.w700),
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

  Future<void> _openDetail(Map<String, dynamic> item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => InventoryItemDetailScreen(item: item, archived: true),
      ),
    );
    if (changed == true && mounted) await _load(_searchController.text);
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

  String _number(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

  Future<void> _confirmRestore(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pulihkan barang?'),
        content: Text(
          '${item['name'] ?? 'Barang ini'} akan kembali muncul di inventory dan stok aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final id = item['id']?.toString() ?? '';
    setState(() => _restoringID = id);
    final provider = context.read<InventoryProvider>();
    final restored = await provider.restoreItem(id);
    if (!mounted) return;
    setState(() => _restoringID = null);
    if (restored) {
      setState(
        () => _items = _items.where((entry) => entry['id'] != id).toList(),
      );
      CustomToast.show(context, message: '${item['name']} berhasil dipulihkan');
    } else {
      CustomToast.show(
        context,
        message: provider.error ?? 'Barang gagal dipulihkan',
        isError: true,
      );
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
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
            child: Icon(icon, color: AppPalette.primary, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppPalette.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppPalette.muted, height: 1.45),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
