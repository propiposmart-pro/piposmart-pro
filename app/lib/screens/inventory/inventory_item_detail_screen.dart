import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_filter_parts.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_movement_detail_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_stock_form_sheet.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/inventory_quantity_formatter.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_item_editor_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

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
  String _filterType = 'all';
  InventoryDateRange _filterRange = const InventoryDateRange();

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
  Widget build(BuildContext context) => Builder(builder: _buildContent);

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
        ? 'HAMPIR HABIS'
        : 'AMAN';
    final category = item['category_name']?.toString() ?? 'Tanpa kategori';
    final visual = _categoryVisual(category);
    final iconKey = item['category_icon_key']?.toString() ?? '';
    final iconAsset = iconKey.isNotEmpty && iconKey != 'category_icon_22.webp'
        ? 'assets/icons/inventory/category_options/$iconKey'
        : 'assets/icons/inventory/${visual.$1}';
    final unit = item['unit']?.toString() ?? '';
    final photo = ApiClient.resolveUploadUrl(item['photo']?.toString());
    // Harga beli = total pembelian terakhir yang sebenarnya (mis. Rp5.000),
    // bukan harga per satuan. Fallback ke harga satuan kalau total belum ada.
    final lastPurchaseTotal =
        (item['last_purchase_total'] as num?)?.toDouble() ?? 0;
    // Total pembelian terakhir: ambil dari riwayat stok masuk/stok awal yang
    // punya total (sama dengan nominal di pengeluaran), karena field item bisa 0.
    final latestPurchaseTotal = _movements
        .map((row) => (row['purchase_total'] as num?)?.toDouble() ?? 0)
        .firstWhere((v) => v > 0, orElse: () => lastPurchaseTotal);
    final unitPrice =
        (item['last_unit_cost'] as num?)?.toDouble() ??
        (item['average_unit_cost'] as num?)?.toDouble() ??
        0;
    final (statusBg, statusFg, statusLabel, statusHint) = switch (status) {
      'AMAN' => (
        const Color(0xFFE6FCEC),
        const Color(0xFF1E9E4A),
        'Aman',
        'Minimum ${_qty(minimum)} $unit',
      ),
      'HAMPIR HABIS' => (
        const Color(0xFFFFF1E0),
        const Color(0xFFE8590C),
        'Hampir habis',
        'Minimum ${_qty(minimum)} $unit',
      ),
      _ => (
        const Color(0xFFFFE3E6),
        AppPalette.danger,
        'Habis',
        'Segera isi stok',
      ),
    };
    final movements = _movements.where((row) {
      final type = row['type']?.toString() ?? '';
      if (_filterType == 'in' && type != 'in' && type != 'initial') {
        return false;
      }
      if (_filterType == 'out' && type != 'out') return false;
      return _filterRange.contains(
        DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal(),
      );
    }).toList();
    final hasFilter = _filterType != 'all' || !_filterRange.isEmpty;

    Widget infoRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: AppPalette.muted),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: AppFont.w600,
                color: Color(0xFF1F2933),
              ),
            ),
          ),
        ],
      ),
    );

    Widget sectionTitle(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w700,
                color: Color(0xFF1F2933),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );

    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, size: 30),
          color: AppPalette.ink,
        ),
        title: Text(
          widget.archived ? 'Detail Item Arsip' : 'Detail Item',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        actions: [
          if (!widget.archived)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: AppPalette.ink),
              color: Colors.white,
              onSelected: (value) {
                if (value == 'adjust') _updateStock(item);
                if (value == 'edit') _edit(item);
                if (value == 'archive') _delete(item);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'adjust', child: Text('Sesuaikan Stok')),
                PopupMenuItem(value: 'edit', child: Text('Edit Item')),
                PopupMenuItem(value: 'archive', child: Text('Arsipkan Item')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: !widget.archived
          ? null
          : SafeArea(
              top: false,
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Row(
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
                        child: const Text('Hapus Permanen'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _restore(item),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: AppPalette.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Pulihkan'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            14,
            4,
            14,
            24 + MediaQuery.of(context).padding.bottom,
          ),
          children: [
            sectionTitle('Informasi Item'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 120,
                      height: 120,

                      child: photo.isEmpty
                          ? Image.asset(iconAsset, fit: BoxFit.contain)
                          : Image.network(
                              photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Image.asset(iconAsset),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item['name']?.toString() ?? '-',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF1F2933),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    category,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFEDEFF2)),
                  const SizedBox(height: 4),
                  infoRow(
                    'Harga Beli/Satuan',
                    unitPrice > 0 ? _rupiah(unitPrice) : '',
                  ),
                  infoRow(
                    'Total Pembelian Terakhir',
                    latestPurchaseTotal > 0 ? _rupiah(latestPurchaseTotal) : '',
                  ),
                  infoRow('Satuan', unit),
                  infoRow('Stok Minimum', '${_qty(minimum)} $unit'),
                  infoRow('Supplier', item['supplier']?.toString() ?? ''),
                  infoRow('Diperbarui', _dateTime(item['updated_at'])),
                  infoRow('Keterangan', item['note']?.toString() ?? ''),
                ],
              ),
            ),
            sectionTitle('Stok Saat Ini'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusFg.withValues(alpha: .25)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: statusFg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${_qty(stock)} $unit',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: AppFont.w700,
                        color: statusFg,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          Icon(
                            status == 'AMAN'
                                ? Icons.check_circle_outline_rounded
                                : Icons.error_outline_rounded,
                            size: 15,
                            color: statusFg,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: AppFont.w700,
                              color: statusFg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusHint,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            sectionTitle(
              'Riwayat Stok',
              trailing: IconButton(
                tooltip: 'Filter riwayat',
                visualDensity: VisualDensity.compact,
                onPressed: _showHistoryFilter,
                icon: Badge(
                  isLabelVisible: hasFilter,
                  smallSize: 8,
                  backgroundColor: AppPalette.primary,
                  child: const Icon(
                    Icons.tune_rounded,
                    size: 21,
                    color: AppPalette.ink,
                  ),
                ),
              ),
            ),
            if (_isLoadingMovements)
              _movementSkeleton()
            else if (_movementError != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Center(child: Text(_movementError!)),
              )
            else if (movements.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    hasFilter
                        ? 'Tidak ada riwayat untuk filter ini'
                        : 'Belum ada riwayat',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppPalette.muted,
                    ),
                  ),
                ),
              )
            else
              for (final row in movements)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showMovementDetail(row, item),
                  child: _movement(row, item),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _showHistoryFilter() async {
    var type = _filterType;
    var range = _filterRange;
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final hasFilter = type != 'all' || !range.isEmpty;
          Widget radio(String value, String label) => InkWell(
            onTap: () => setLocal(() => type = value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    type == value
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 20,
                    color: type == value
                        ? AppPalette.primary
                        : AppPalette.muted,
                  ),
                  const SizedBox(width: 8),
                  Text(label, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          );
          return Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          child: Text(
                            'Filter',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                        ),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(ctx),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE9ECEF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded, size: 16),
                          ),
                        ),
                      ],
                    ),
                    inventoryFilterLabel('Pilihan Aktivitas Stok'),
                    radio('all', 'Semua'),
                    radio('in', 'Masuk'),
                    radio('out', 'Keluar'),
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
                          type = 'all';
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
        _filterType = type;
        _filterRange = range;
      });
    }
  }

  /// Detail tambahan tiap riwayat: jumlah input, harga beli, harga per satuan,
  /// supplier, dan perubahan stok (sebelum -> sesudah).
  List<String> _movementDetails(
    Map<String, dynamic> row,
    Map<String, dynamic> item,
  ) {
    final unit = item['unit']?.toString() ?? '';
    final lines = <String>[];
    final inputQty = (row['input_quantity'] as num?)?.toDouble() ?? 0;
    final inputUnit = row['input_unit']?.toString() ?? '';
    if (inputQty > 0 && inputUnit.isNotEmpty) {
      lines.add('Jumlah input: ${_qty(inputQty)} $inputUnit');
    }
    final purchase = (row['purchase_total'] as num?)?.toDouble() ?? 0;
    if (purchase > 0) {
      lines.add('Harga beli: ${_rupiah(purchase)}');
    }
    final unitCost = (row['unit_cost'] as num?)?.toDouble() ?? 0;
    if (unitCost > 0) {
      lines.add(
        'Harga/satuan: ${_rupiah(unitCost)}${unit.isEmpty ? '' : ' / $unit'}',
      );
    }
    final supplier = row['supplier']?.toString().trim() ?? '';
    if (supplier.isNotEmpty) lines.add('Supplier: $supplier');
    final before = (row['stock_before'] as num?)?.toDouble();
    final after = (row['stock_after'] as num?)?.toDouble();
    if (before != null && after != null) {
      lines.add('Stok ${_qty(before)} → ${_qty(after)} ${unit.trim()}'.trim());
    }
    return lines;
  }

  Widget _movement(Map<String, dynamic> row, Map<String, dynamic> item) {
    final type = row['type']?.toString() ?? '';
    final isOut = type == 'out';
    final isIn = type == 'in' || type == 'initial';
    final color = isOut
        ? AppPalette.danger
        : isIn
        ? const Color(0xFF1E9E4A)
        : AppPalette.warning;
    final title = switch (type) {
      'initial' => 'Stok Awal',
      'in' => 'Stok Masuk',
      'out' => 'Stok Keluar',
      _ => 'Penyesuaian Stok',
    };
    final note = row['note']?.toString().trim() ?? '';
    final purchase = (row['purchase_total'] as num?)?.toDouble() ?? 0;
    final reason = note.isNotEmpty
        ? note
        : purchase > 0
        ? 'Pembelian ${_rupiah(purchase)}'
        : switch (type) {
            'in' => 'Pembelian barang baru',
            'out' => 'Pemakaian operasional',
            'initial' => 'Stok awal barang',
            _ => 'Penyesuaian stok',
          };
    final created = DateTime.tryParse(
      row['created_at']?.toString() ?? '',
    )?.toLocal();
    final now = DateTime.now();
    final sameDay =
        created != null &&
        created.year == now.year &&
        created.month == now.month &&
        created.day == now.day;
    final when = created == null
        ? '-'
        : DateFormat(
            sameDay ? 'HH:mm' : 'dd MMM yy, HH:mm',
            'id_ID',
          ).format(created);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
              isOut
                  ? Icons.north_rounded
                  : isIn
                  ? Icons.south_rounded
                  : Icons.sync_alt_rounded,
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
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppPalette.ink),
                ),
                for (final detail in _movementDetails(row, item)) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  '$when · ${_actorName(row)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppPalette.muted,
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

  Future<void> _showMovementDetail(
    Map<String, dynamic> row,
    Map<String, dynamic> item,
  ) => showInventoryMovementDetail(
    context,
    row,
    unit: item['unit']?.toString() ?? '',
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
            required supplier,
            required note,
          }) => provider.saveItem(
            id: item['id'].toString(),
            name: name,
            categoryID: categoryID,
            unit: unit,
            usageUnit: usageUnit,
            usageConversion: usageConversion,
            minimumStock: minimumStock,
            supplier: supplier,
            note: note,
          ),
    );
  }

  Future<void> _updateStock(Map<String, dynamic> item) async {
    final saved = await InventoryStockFormSheet.show(
      context,
      type: 'in',
      initialItemID: item['id']?.toString(),
      adjust: true,
    );
    if (saved && mounted) await _load();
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
