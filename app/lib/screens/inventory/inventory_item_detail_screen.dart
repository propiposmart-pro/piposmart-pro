import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/inventory_quantity_formatter.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/inventory_history_screen.dart';
import 'package:piposmart_pro/screens/inventory/inventory_update_stock_screen.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

class InventoryItemDetailScreen extends StatefulWidget {
  const InventoryItemDetailScreen({
    super.key,
    required this.item,
    this.archived = false,
  });
  final Map<String, dynamic> item;
  final bool archived;

  @override
  State<InventoryItemDetailScreen> createState() =>
      _InventoryItemDetailScreenState();
}

class _InventoryItemDetailScreenState extends State<InventoryItemDetailScreen> {
  List<Map<String, dynamic>> _movements = const [];
  String? _movementError;
  bool _isLoadingMovements = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _isLoadingMovements = true;
        _movementError = null;
      });
    }
    try {
      final rows = await context.read<InventoryProvider>().fetchMovements(
        widget.item['id'].toString(),
      );
      if (mounted) {
        setState(() {
          _movements = rows;
          _movementError = null;
          _isLoadingMovements = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _movementError = 'Riwayat gagal dimuat.';
          _isLoadingMovements = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final item = provider.items.firstWhere(
      (row) => row['id'] == widget.item['id'],
      orElse: () => widget.item,
    );
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final minimum = (item['minimum_stock'] as num?)?.toDouble() ?? 0;
    final status = stock <= 0
        ? 'HABIS'
        : stock <= minimum
        ? 'MENIPIS'
        : 'AMAN';
    final color = status == 'AMAN'
        ? const Color(0xFF22B573)
        : status == 'MENIPIS'
        ? AppPalette.warning
        : AppPalette.danger;
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final visual = _categoryVisual(category);
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        maintainBottomViewPadding: true,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: widget.archived
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _permanentlyDelete(item),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          foregroundColor: AppPalette.danger,
                          side: const BorderSide(color: AppPalette.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('HAPUS PERMANEN'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _restore(item),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: AppPalette.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('PULIHKAN'),
                      ),
                    ),
                  ],
                )
              : ElevatedButton(
                  onPressed: () => _updateStock(item),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'UPDATE STOK',
                    style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                  ),
                ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _back(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.archived ? 'Detail Barang Arsip' : 'Inventory',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  if (!widget.archived)
                    TextButton(
                      onPressed: () => _edit(item),
                      style: TextButton.styleFrom(
                        foregroundColor: AppPalette.primary,
                        backgroundColor: AppPalette.primarySoft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                      ),
                      child: const Text(
                        'EDIT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: visual.$2,
                      borderRadius: BorderRadius.circular(14),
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
                          category.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                            fontWeight: AppFont.w600,
                            letterSpacing: .5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item['name']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 25,
                            height: 1.1,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _section(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'STOK SAAT INI',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                        const Spacer(),
                        _badge(status, color),
                      ],
                    ),
                    if (((item['average_unit_cost'] as num?)?.toDouble() ?? 0) >
                        0) ...[
                      const Divider(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: _info(
                              'HARGA BELI TERAKHIR',
                              _rupiah(
                                (item['last_purchase_total'] as num?)
                                        ?.toDouble() ??
                                    0,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _info(
                              'RATA-RATA / ${item['unit'] ?? ''}'.toUpperCase(),
                              _rupiah(
                                (item['average_unit_cost'] as num?)
                                        ?.toDouble() ??
                                    0,
                              ),
                              alignment: CrossAxisAlignment.end,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _info(
                        'ESTIMASI NILAI STOK',
                        _rupiah(
                          stock *
                              ((item['average_unit_cost'] as num?)
                                      ?.toDouble() ??
                                  0),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '${_qty(stock)} ${item['unit'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 34,
                        color: AppPalette.primary,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    const Divider(height: 26),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Batas Minimum Penyimpanan',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppPalette.muted,
                            ),
                          ),
                        ),
                        Text(
                          '${_qty(minimum)} ${item['unit'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _section(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'INFORMASI BARANG',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: AppFont.w700,
                        color: AppPalette.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _info(
                            'SATUAN BARANG',
                            item['unit']?.toString() ?? '-',
                          ),
                        ),
                        Expanded(
                          child: _info(
                            'DIBUAT',
                            _date(item['created_at']),
                            alignment: CrossAxisAlignment.end,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _section(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'AKTIVITAS TERBARU',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: AppFont.w700,
                              color: AppPalette.muted,
                              letterSpacing: .4,
                            ),
                          ),
                        ),
                        if (!_isLoadingMovements && _movements.isNotEmpty)
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    InventoryHistoryScreen(item: item),
                              ),
                            ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            child: const Text(
                              'LIHAT SEMUA',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: AppFont.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_isLoadingMovements)
                      _movementSkeleton()
                    else if (_movementError != null)
                      Center(
                        child: TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(_movementError!),
                        ),
                      )
                    else if (_movements.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: InventoryEmptyState(
                          icon: Icons.history_toggle_off_rounded,
                          title: 'Belum ada aktivitas stok',
                          subtitle:
                              'Riwayat masuk, keluar, dan penyesuaian barang akan tampil di sini.',
                        ),
                      )
                    else
                      ..._movements.take(3).map((row) => _movement(row, item)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (!widget.archived)
                OutlinedButton.icon(
                  onPressed: () => _delete(item),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Arsipkan Barang',
                        style: TextStyle(fontWeight: AppFont.w700),
                      ),
                      Text(
                        'Barang akan diarsipkan dari inventory',
                        style: TextStyle(fontSize: 11, color: AppPalette.muted),
                      ),
                    ],
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    foregroundColor: AppPalette.danger,
                    side: const BorderSide(color: Color(0xFFFFB9B9)),
                    backgroundColor: const Color(0xFFFFF7F7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: AppDecorations.card(radius: 14, shadow: const []),
    child: child,
  );
  Widget _back() => InkWell(
    onTap: () => Navigator.pop(context),
    child: Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE9EAEC)),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.chevron_left_rounded, size: 26),
    ),
  );
  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 10, color: color, fontWeight: AppFont.w700),
    ),
  );
  Widget _info(
    String label,
    String value, {
    CrossAxisAlignment alignment = CrossAxisAlignment.start,
    TextAlign textAlign = TextAlign.left,
  }) => Column(
    crossAxisAlignment: alignment,
    children: [
      Text(
        label,
        textAlign: textAlign,
        style: const TextStyle(fontSize: 11, color: AppPalette.muted),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        textAlign: textAlign,
        style: const TextStyle(fontSize: 14, fontWeight: AppFont.w700),
      ),
    ],
  );

  Widget _movement(Map<String, dynamic> row, Map<String, dynamic> item) {
    final before = (row['stock_before'] as num?)?.toDouble() ?? 0;
    final after = (row['stock_after'] as num?)?.toDouble() ?? 0;
    final delta = after - before;
    final type = row['type']?.toString() ?? '';
    final title = type == 'initial'
        ? 'Stok Awal'
        : type == 'in'
        ? 'Stok Masuk'
        : type == 'out'
        ? 'Stok Keluar'
        : 'Sesuaikan Stok';
    final isInitial = type == 'initial';
    final isAdjustment = type != 'in' && type != 'initial' && type != 'out';
    final color = isInitial
        ? AppPalette.info
        : isAdjustment
        ? const Color(0xFF4385F5)
        : delta >= 0
        ? AppPalette.success
        : AppPalette.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isInitial
                  ? Icons.inventory_2_outlined
                  : isAdjustment
                  ? Icons.sync_alt_rounded
                  : delta >= 0
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              size: 20,
              color: color,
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
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _dateTime(row['created_at']),
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
                Text(
                  'Oleh ${_actorName(row)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.muted,
                    fontWeight: AppFont.w600,
                  ),
                ),
                if (((row['purchase_total'] as num?)?.toDouble() ?? 0) > 0)
                  Text(
                    'Pembelian ${_rupiah((row['purchase_total'] as num).toDouble())}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.primary,
                      fontWeight: AppFont.w600,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatInventoryMovementAmount(
              row,
              fallbackUnit: item['unit']?.toString() ?? '',
            ),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              color: color,
              fontWeight: AppFont.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _movementSkeleton() => Column(
    children: List.generate(
      3,
      (_) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            InventoryShimmerBox(width: 42, height: 42),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InventoryShimmerBox(width: 105, height: 13),
                  SizedBox(height: 7),
                  InventoryShimmerBox(width: 132, height: 10),
                  SizedBox(height: 5),
                  InventoryShimmerBox(width: 92, height: 10),
                ],
              ),
            ),
            SizedBox(width: 8),
            InventoryShimmerBox(width: 58, height: 13),
          ],
        ),
      ),
    ),
  );

  String _actorName(Map<String, dynamic> row) {
    final name = row['actor_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Sistem' : name;
  }

  String _rupiah(double value) =>
      'Rp${NumberFormat.decimalPattern('id_ID').format(value.round())}';

  Future<void> _edit(Map<String, dynamic> item) async {
    final provider = context.read<InventoryProvider>();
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
          }) => provider.saveItem(
            id: item['id'].toString(),
            name: name,
            categoryID: categoryID,
            unit: unit,
            usageUnit: usageUnit,
            usageConversion: usageConversion,
            minimumStock: minimumStock,
          ),
    );
  }

  Future<void> _updateStock(Map<String, dynamic> item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            InventoryUpdateStockScreen(initialItemID: item['id']?.toString()),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan barang?'),
        content: Text(
          '${item['name']} tidak akan dihitung sebagai stok aktif, tetapi masih dapat dipulihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Arsipkan',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      final ok = await context.read<InventoryProvider>().deleteItem(
        item['id'].toString(),
      );
      if (ok && mounted) {
        Navigator.pop(context);
      } else if (mounted) {
        final error = context.read<InventoryProvider>().error;
        CustomToast.show(
          context,
          message: error ?? 'Barang gagal diarsipkan',
          isError: true,
        );
      }
    }
  }

  Future<void> _restore(Map<String, dynamic> item) async {
    final ok = await context.read<InventoryProvider>().restoreItem(
      item['id'].toString(),
    );
    if (!mounted) return;
    if (ok) {
      CustomToast.show(context, message: '${item['name']} berhasil dipulihkan');
      Navigator.pop(context, true);
    } else {
      CustomToast.show(
        context,
        message:
            context.read<InventoryProvider>().error ??
            'Barang gagal dipulihkan',
        isError: true,
      );
    }
  }

  Future<void> _permanentlyDelete(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus barang permanen?'),
        content: Text(
          '${item['name']} beserta seluruh riwayat stoknya akan dihapus dan tidak dapat dipulihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppPalette.danger),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await context.read<InventoryProvider>().permanentlyDeleteItem(
      item['id'].toString(),
    );
    if (!mounted) return;
    if (ok) {
      CustomToast.show(context, message: '${item['name']} dihapus permanen');
      Navigator.pop(context, true);
    } else {
      CustomToast.show(
        context,
        message:
            context.read<InventoryProvider>().error ??
            'Barang gagal dihapus permanen',
        isError: true,
      );
    }
  }

  String _date(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    return value == null
        ? '-'
        : DateFormat('d MMM yyyy', 'id_ID').format(value);
  }

  String _dateTime(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    return value == null
        ? '-'
        : DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(value);
  }

  String _qty(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');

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
}
