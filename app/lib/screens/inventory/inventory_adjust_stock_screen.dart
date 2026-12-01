import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/inventory/inventory_stock_opname_history_screen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

double _stockDifference(double physical, double system) =>
    double.parse((physical - system).toStringAsFixed(3));

class InventoryAdjustStockScreen extends StatefulWidget {
  const InventoryAdjustStockScreen({super.key});

  @override
  State<InventoryAdjustStockScreen> createState() =>
      _InventoryAdjustStockScreenState();
}

class _InventoryAdjustStockScreenState
    extends State<InventoryAdjustStockScreen> {
  final _search = TextEditingController();
  final Map<String, TextEditingController> _physicalStocks = {};
  String? _categoryID;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<InventoryProvider>().fetchOverview();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    for (final controller in _physicalStocks.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final query = _search.text.trim().toLowerCase();
    final items = provider.items.where((item) {
      final categoryMatches =
          _categoryID == null || item['category_id']?.toString() == _categoryID;
      final searchMatches =
          query.isEmpty ||
          item['name'].toString().toLowerCase().contains(query);
      return categoryMatches && searchMatches;
    }).toList();
    final changes = _changes(provider.items);
    final inspected = _inspected(provider.items);

    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: ElevatedButton(
            onPressed: inspected.isEmpty
                ? null
                : () => _confirm(changes, inspected),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: AppPalette.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFE4E6E9),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: inspected.isEmpty
                ? const Text(
                    'LANJUT REVIEW',
                    style: TextStyle(fontSize: 14, fontWeight: AppFont.w700),
                  )
                : Row(
                    children: [
                      Text(
                        '${inspected.length} diperiksa',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        'Lanjut Review',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
                  ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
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
                              'Sesuaikan Stok',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Cocokkan stok fisik dengan data sistem',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cara sesuaikan stok',
                        onPressed: _showAdjustmentInfo,
                        style: IconButton.styleFrom(
                          backgroundColor: AppPalette.primarySoft,
                          foregroundColor: AppPalette.primary,
                          side: const BorderSide(
                            color: AppPalette.primaryBorder,
                          ),
                        ),
                        icon: const Icon(Icons.info_outline_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  _chip(null, 'Semua', provider.items.length),
                  ...provider.categories.map(
                    (category) => _chip(
                      category['id']?.toString(),
                      category['name']?.toString() ?? '-',
                      provider.items
                          .where(
                            (item) => item['category_id'] == category['id'],
                          )
                          .length,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
              child: _inspectionProgress(
                inspected: inspected.length,
                differences: changes.length,
                total: provider.items.length,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jumlah Stok Saat Ini',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Masukkan total barang yang benar-benar ada sekarang, bukan jumlah tambah atau kurang.',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${items.length} barang',
                    style: const TextStyle(
                      fontSize: 11,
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
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, index) => _item(items[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inspectionProgress({
    required int inspected,
    required int differences,
    required int total,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE9EDF2)),
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.fact_check_outlined,
            size: 18,
            color: AppPalette.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$inspected dari $total barang diperiksa',
                style: const TextStyle(fontSize: 12, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 2),
              Text(
                inspected == 0
                    ? 'Mulai dari barang yang sudah dihitung.'
                    : differences == 0
                    ? 'Semua barang yang diperiksa sudah sesuai.'
                    : '$differences barang perlu diperbarui.',
                style: TextStyle(
                  fontSize: 10,
                  color: differences > 0 ? AppPalette.danger : AppPalette.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _showAdjustmentInfo() => showModalBottomSheet<void>(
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
                'Cara Sesuaikan Stok',
                style: TextStyle(fontSize: 18, fontWeight: AppFont.w800),
              ),
              const SizedBox(height: 16),
              const _AdjustmentStep(
                number: '1',
                title: 'Hitung stok fisik',
                description: 'Periksa jumlah barang yang benar-benar tersedia.',
              ),
              const _AdjustmentStep(
                number: '2',
                title: 'Isi hasil pemeriksaan',
                description:
                    'Masukkan total barang yang ada sekarang, bukan jumlah yang ingin ditambah atau dikurangi.',
              ),
              const _AdjustmentStep(
                number: '3',
                title: 'Review dan simpan',
                description: 'Periksa selisih sebelum stok sistem diperbarui.',
                isLast: true,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _chip(String? id, String label, int count) {
    final active = _categoryID == id;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        showCheckmark: false,
        selected: active,
        onSelected: (_) => setState(() => _categoryID = id),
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
              color: AppPalette.primary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            searching ? 'Barang tidak ditemukan' : 'Belum ada barang',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 5),
          Text(
            searching
                ? 'Coba gunakan kata pencarian atau kategori lain.'
                : 'Tambahkan barang terlebih dahulu sebelum menyesuaikan stok.',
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

  Widget _item(Map<String, dynamic> item) {
    final id = item['id'].toString();
    final stock = (item['stock'] as num?)?.toDouble() ?? 0;
    final controller = _physicalStocks.putIfAbsent(
      id,
      () => TextEditingController(),
    );
    final physical = double.tryParse(controller.text.replaceAll(',', '.'));
    final difference = physical == null
        ? null
        : _stockDifference(physical, stock);
    final unit = item['unit']?.toString() ?? '';
    final hasDifference = difference != null && difference != 0;
    final isInspected = physical != null;
    final isInvalid = physical != null && physical < 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isInvalid
              ? AppPalette.danger.withValues(alpha: .55)
              : hasDifference
              ? AppPalette.primary.withValues(alpha: .35)
              : isInspected
              ? const Color(0xFF22B573).withValues(alpha: .35)
              : const Color(0xFFEEF0F3),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 19,
                backgroundColor: Color(0xFFE0F6FF),
                child: Icon(
                  Icons.inventory_2_rounded,
                  color: Color(0xFF35BCEB),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name']?.toString() ?? '-',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: AppFont.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item['category_name']?.toString() ?? 'Tanpa kategori',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Stok Sistem',
                    style: TextStyle(fontSize: 9, color: AppPalette.muted),
                  ),
                  Text(
                    '${_qty(stock)} $unit',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                'Jumlah yang ada sekarang',
                style: TextStyle(fontSize: 11, fontWeight: AppFont.w700),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  controller.text = _qty(stock);
                  setState(() {});
                },
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.check_rounded, size: 15),
                label: const Text(
                  'Sama dengan sistem',
                  style: TextStyle(fontSize: 10, fontWeight: AppFont.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Masukkan jumlah',
                      suffixText: unit,
                      suffixStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: AppFont.w700,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8F9FA),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE8EBEF)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppPalette.primary),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: physical == null
                        ? const Color(0xFFF8F9FA)
                        : hasDifference
                        ? const Color(0xFFFFF0F2)
                        : const Color(0xFFEFFAF4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Text(
                        difference == null
                            ? 'Perubahan:'
                            : difference > 0
                            ? 'Tambah:'
                            : difference < 0
                            ? 'Kurangi:'
                            : 'Status:',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppPalette.muted,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        difference == null
                            ? '-'
                            : difference == 0
                            ? 'Sesuai'
                            : '${_qty(difference.abs())} $unit',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: AppFont.w800,
                          color: difference == null
                              ? AppPalette.muted
                              : difference == 0
                              ? const Color(0xFF22B573)
                              : difference > 0
                              ? const Color(0xFF22B573)
                              : AppPalette.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (isInvalid) ...[
            const SizedBox(height: 6),
            const Text(
              'Stok fisik tidak boleh kurang dari 0.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w600,
                color: AppPalette.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<_AdjustmentDraft> _changes(List<Map<String, dynamic>> items) {
    final changes = <_AdjustmentDraft>[];
    for (final item in items) {
      final controller = _physicalStocks[item['id']?.toString()];
      final physical = double.tryParse(
        controller?.text.trim().replaceAll(',', '.') ?? '',
      );
      final current = (item['stock'] as num?)?.toDouble() ?? 0;
      if (physical != null &&
          physical >= 0 &&
          _stockDifference(physical, current) != 0) {
        changes.add(_AdjustmentDraft(item, physical));
      }
    }
    return changes;
  }

  List<_AdjustmentDraft> _inspected(List<Map<String, dynamic>> items) {
    final inspected = <_AdjustmentDraft>[];
    for (final item in items) {
      final physical = double.tryParse(
        _physicalStocks[item['id']?.toString()]?.text.trim().replaceAll(
              ',',
              '.',
            ) ??
            '',
      );
      if (physical != null && physical >= 0) {
        inspected.add(_AdjustmentDraft(item, physical));
      }
    }
    return inspected;
  }

  void _confirm(
    List<_AdjustmentDraft> changes,
    List<_AdjustmentDraft> inspected,
  ) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => _InventoryAdjustmentConfirmationScreen(
        changes: changes,
        inspected: inspected,
        inspectedCount: inspected.length,
        matchedCount: inspected.length - changes.length,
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

class _AdjustmentStep extends StatelessWidget {
  const _AdjustmentStep({
    required this.number,
    required this.title,
    required this.description,
    this.isLast = false,
  });

  final String number;
  final String title;
  final String description;
  final bool isLast;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppPalette.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
            if (!isLast)
              Expanded(
                child: Container(width: 1, color: const Color(0xFFE6EAF0)),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _InventoryAdjustmentConfirmationScreen extends StatefulWidget {
  const _InventoryAdjustmentConfirmationScreen({
    required this.changes,
    required this.inspected,
    required this.inspectedCount,
    required this.matchedCount,
  });
  final List<_AdjustmentDraft> changes;
  final List<_AdjustmentDraft> inspected;
  final int inspectedCount;
  final int matchedCount;

  @override
  State<_InventoryAdjustmentConfirmationScreen> createState() =>
      _InventoryAdjustmentConfirmationScreenState();
}

class _InventoryAdjustmentConfirmationScreenState
    extends State<_InventoryAdjustmentConfirmationScreen> {
  bool _loading = false;
  String? _defaultReason;
  final Map<String, String> _reasons = {};

  @override
  Widget build(BuildContext context) {
    final employee = context.watch<AppProvider>().userName ?? '-';
    final missingReasonCount = _defaultReason == null
        ? widget.changes.length - _reasonsFilledCount()
        : 0;
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _loading ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: AppPalette.ink,
                    side: const BorderSide(color: Color(0xFFD9DDE3)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text('BATAL'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    _loading
                        ? 'MENYIMPAN...'
                        : missingReasonCount > 0
                        ? 'ISI ALASAN'
                        : 'SESUAIKAN STOK',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: Row(
                children: [
                  _back(context),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review Penyesuaian',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pastikan perubahan stok sudah benar',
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
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ringkasan Pemeriksaan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _summaryCard(
                        'Diperiksa',
                        widget.inspectedCount,
                        Icons.fact_check_outlined,
                        AppPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      _summaryCard(
                        'Sesuai',
                        widget.matchedCount,
                        Icons.check_circle_outline_rounded,
                        AppPalette.primary,
                      ),
                      const SizedBox(width: 8),
                      _summaryCard(
                        'Perlu diubah',
                        widget.changes.length,
                        Icons.compare_arrows_rounded,
                        AppPalette.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFEEF0F3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 18,
                          color: AppPalette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Diperiksa oleh',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: AppPalette.muted,
                                ),
                              ),
                              Text(
                                employee,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: AppFont.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          DateFormat(
                            'd MMM yyyy',
                            'id_ID',
                          ).format(DateTime.now()),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.changes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      child: InkWell(
                        onTap: () => _pickReason('', applyToAll: true),
                        borderRadius: BorderRadius.circular(13),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _defaultReason == null
                                ? Colors.white
                                : AppPalette.primarySoft,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: _defaultReason == null
                                  ? const Color(0xFFE6EAF0)
                                  : AppPalette.primaryBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: _defaultReason == null
                                      ? const Color(0xFFF3F5F7)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.done_all_rounded,
                                  size: 19,
                                  color: AppPalette.primary,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Alasan umum',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _defaultReason ??
                                          'Pilih sekali untuk seluruh barang yang perlu diubah',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _defaultReason == null
                                            ? AppPalette.muted
                                            : AppPalette.primary,
                                        fontWeight: _defaultReason == null
                                            ? AppFont.w500
                                            : AppFont.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppPalette.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: widget.changes.isEmpty
                        ? const _AllStockMatchedState()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                            itemCount: widget.changes.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, index) =>
                                _change(widget.changes[index]),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(String label, int value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppPalette.primaryBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(height: 7),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                  color: AppPalette.primary,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: AppPalette.muted),
              ),
            ],
          ),
        ),
      );

  Widget _change(_AdjustmentDraft draft) {
    final before = (draft.item['stock'] as num?)?.toDouble() ?? 0;
    final difference = _stockDifference(draft.physicalStock, before);
    final positive = difference > 0;
    final id = draft.item['id'].toString();
    final unit = draft.item['unit']?.toString() ?? '';
    final overrideReason = _reasons[id];
    final reason = overrideReason ?? _defaultReason;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0F0F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  size: 20,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  draft.item['name']?.toString() ?? '-',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Stok sistem ${_q(before)} $unit • Hasil hitung ${_q(draft.physicalStock)} $unit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (positive ? AppPalette.primary : AppPalette.danger)
                          .withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${positive ? 'Tambah' : 'Kurangi'} ${_q(difference.abs())} $unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w800,
                        color: positive
                            ? AppPalette.primary
                            : AppPalette.danger,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Alasan khusus (opsional)',
            style: TextStyle(fontSize: 11, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pickReason(id),
            borderRadius: BorderRadius.circular(10),
            child: InputDecorator(
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF7F8FA),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                suffixIcon: overrideReason == null
                    ? const Icon(Icons.keyboard_arrow_down_rounded, size: 20)
                    : IconButton(
                        tooltip: 'Gunakan alasan umum',
                        onPressed: () => setState(() => _reasons.remove(id)),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE8EBEF)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE8EBEF)),
                ),
              ),
              child: Text(
                overrideReason ??
                    (_defaultReason != null
                        ? 'Mengikuti: $_defaultReason'
                        : 'Pilih alasan khusus'),
                style: TextStyle(
                  fontSize: 12,
                  color: reason == null ? AppPalette.muted : AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _reasonsFilledCount() => widget.changes
      .where((draft) => _reasons[draft.item['id'].toString()] != null)
      .length;

  Future<void> _pickReason(String itemID, {bool applyToAll = false}) async {
    const reasons = [
      'Tumpah',
      'Penyusutan cairan',
      'Takaran berlebih saat mencuci',
      'Barang rusak',
      'Kesalahan pencatatan',
      'Lainnya',
    ];
    final currentReason = applyToAll ? _defaultReason : _reasons[itemID];
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              10,
              18,
              MediaQuery.viewPaddingOf(sheetContext).bottom + 16,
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
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.assignment_outlined,
                        size: 21,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            applyToAll ? 'Alasan Umum' : 'Alasan Khusus',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: AppFont.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            applyToAll
                                ? 'Berlaku untuk seluruh barang yang perlu diubah.'
                                : 'Hanya berlaku untuk barang ini.',
                            style: const TextStyle(
                              fontSize: 11,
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
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ...reasons.map((reason) {
                  final active = reason == 'Lainnya'
                      ? currentReason != null &&
                            !reasons
                                .take(reasons.length - 1)
                                .contains(currentReason)
                      : currentReason == reason;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext, reason),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppPalette.primarySoft
                              : const Color(0xFFFAFBFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? AppPalette.primaryBorder
                                : const Color(0xFFE9EDF2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : const Color(0xFFF1F4F7),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                _reasonIcon(reason),
                                size: 17,
                                color: active
                                    ? AppPalette.primary
                                    : AppPalette.muted,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                reason,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: active
                                      ? AppFont.w700
                                      : AppFont.w500,
                                ),
                              ),
                            ),
                            Icon(
                              active
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: active
                                  ? AppPalette.primary
                                  : AppPalette.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      var resolvedReason = selected;
      if (selected == 'Lainnya') {
        // Wait until the picker route is fully removed before presenting the
        // custom input sheet. Two modal transitions in one frame can leave
        // inherited-widget dependents attached while Flutter unmounts it.
        await WidgetsBinding.instance.endOfFrame;
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        final isCurrentCustom =
            currentReason != null &&
            !reasons.take(reasons.length - 1).contains(currentReason);
        final customReason = await _inputCustomReason(
          initialValue: isCurrentCustom ? currentReason : null,
          applyToAll: applyToAll,
        );
        if (customReason == null || !mounted) return;
        resolvedReason = customReason;
      }
      setState(() {
        if (applyToAll) {
          _defaultReason = resolvedReason;
        } else {
          _reasons[itemID] = resolvedReason;
        }
      });
    }
  }

  Future<String?> _inputCustomReason({
    required bool applyToAll,
    String? initialValue,
  }) => showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: _CustomReasonSheet(
        applyToAll: applyToAll,
        initialValue: initialValue,
      ),
    ),
  );

  IconData _reasonIcon(String reason) => switch (reason) {
    'Tumpah' => Icons.water_drop_outlined,
    'Penyusutan cairan' => Icons.opacity_rounded,
    'Takaran berlebih saat mencuci' => Icons.local_laundry_service_outlined,
    'Barang rusak' => Icons.broken_image_outlined,
    'Kesalahan pencatatan' => Icons.edit_note_rounded,
    _ => Icons.more_horiz_rounded,
  };

  Future<void> _submit() async {
    final missingReasons = widget.changes.where(
      (draft) =>
          _reasons[draft.item['id'].toString()] == null &&
          _defaultReason == null,
    );
    if (missingReasons.isNotEmpty) {
      CustomToast.show(
        context,
        message:
            'Lengkapi alasan untuk ${missingReasons.length} barang yang perlu diubah.',
        isError: true,
      );
      return;
    }
    setState(() => _loading = true);
    final result = await context.read<InventoryProvider>().reconcileStock(
      widget.inspected
          .map(
            (draft) => {
              'item_id': draft.item['id'],
              'physical_stock': draft.physicalStock,
              if (_reasons[draft.item['id'].toString()] != null &&
                  _reasons[draft.item['id'].toString()] != _defaultReason)
                'note': _reasons[draft.item['id'].toString()],
            },
          )
          .toList(),
      defaultReason: _defaultReason ?? 'Sesuaikan Stok',
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (result == null) {
      CustomToast.show(
        context,
        message:
            context.read<InventoryProvider>().error ??
            'Sesuaikan Stok gagal disimpan',
        isError: true,
      );
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _InventoryAdjustmentSuccessScreen(
          data: result,
          inspectedCount: widget.inspectedCount,
          matchedCount: widget.matchedCount,
          defaultReason: _defaultReason,
          reasons: Map.unmodifiable({
            for (final draft in widget.changes)
              draft.item['id'].toString():
                  _reasons[draft.item['id'].toString()] ?? _defaultReason!,
          }),
        ),
      ),
    );
  }

  String _q(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(3);
}

class _CustomReasonSheet extends StatefulWidget {
  const _CustomReasonSheet({required this.applyToAll, this.initialValue});

  final bool applyToAll;
  final String? initialValue;

  @override
  State<_CustomReasonSheet> createState() => _CustomReasonSheetState();
}

class _CustomReasonSheetState extends State<_CustomReasonSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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
          Text(
            widget.applyToAll ? 'Alasan Umum Lainnya' : 'Alasan Khusus Lainnya',
            style: const TextStyle(fontSize: 18, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 4),
          Text(
            widget.applyToAll
                ? 'Alasan ini berlaku untuk seluruh barang yang perlu diubah.'
                : 'Alasan ini hanya berlaku untuk barang tersebut.',
            style: const TextStyle(fontSize: 11, color: AppPalette.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 120,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Tulis alasan penyesuaian stok...',
              filled: true,
              fillColor: const Color(0xFFF8F9FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppPalette.primary,
                  width: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) => SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: value.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(context, value.text.trim()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'GUNAKAN ALASAN',
                  style: TextStyle(fontWeight: AppFont.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AllStockMatchedState extends StatelessWidget {
  const _AllStockMatchedState();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: Color(0xFFE8F8EF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              size: 34,
              color: Color(0xFF22B573),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Semua stok sudah sesuai',
            style: TextStyle(fontSize: 16, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 5),
          const Text(
            'Tidak ada stok yang perlu diubah. Pemeriksaan tetap dapat diselesaikan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppPalette.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _InventoryAdjustmentSuccessScreen extends StatelessWidget {
  const _InventoryAdjustmentSuccessScreen({
    required this.data,
    required this.inspectedCount,
    required this.matchedCount,
    required this.defaultReason,
    required this.reasons,
  });
  final Map<String, dynamic> data;
  final int inspectedCount;
  final int matchedCount;
  final String? defaultReason;
  final Map<String, String> reasons;

  @override
  Widget build(BuildContext context) {
    final items = List<Map<String, dynamic>>.from(data['items'] ?? const []);
    final adjustedItems = items
        .where(
          (item) =>
              _stockDifference(
                (item['stock_after'] as num?)?.toDouble() ?? 0,
                (item['stock_before'] as num?)?.toDouble() ?? 0,
              ) !=
              0,
        )
        .toList();
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const InventoryStockOpnameHistoryScreen(),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  foregroundColor: AppPalette.primary,
                  side: const BorderSide(color: AppPalette.primaryBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text(
                  'LIHAT RIWAYAT PENYESUAIAN',
                  style: TextStyle(fontSize: 12, fontWeight: AppFont.w700),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _finishToInventory(context),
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
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F8EF),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22B573),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Penyesuaian Stok Berhasil',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: AppFont.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Stok sistem sudah diperbarui sesuai hasil pemeriksaan fisik.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    data['reference']?.toString() ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              decoration: BoxDecoration(
                color: AppPalette.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _resultMetric(
                    'Diperiksa',
                    inspectedCount,
                    Icons.fact_check_outlined,
                  ),
                  _resultDivider(),
                  _resultMetric(
                    'Sesuai',
                    matchedCount,
                    Icons.check_circle_outline_rounded,
                  ),
                  _resultDivider(),
                  _resultMetric(
                    'Disesuaikan',
                    adjustedItems.length,
                    Icons.tune_rounded,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Barang yang Disesuaikan',
                    style: TextStyle(fontSize: 16, fontWeight: AppFont.w800),
                  ),
                ),
                Text(
                  '${adjustedItems.length} barang',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
            if (defaultReason != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notes_rounded,
                      size: 17,
                      color: AppPalette.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Alasan: $defaultReason',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            ...List.generate(adjustedItems.length, (index) {
              final item = adjustedItems[index];
              final difference = (item['difference'] as num?)?.toDouble() ?? 0;
              final reason = reasons[item['item_id']?.toString()];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEEF0F3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        size: 20,
                        color: AppPalette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['name']?.toString() ?? '-',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: AppFont.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_displayQuantity(item['stock_before'])} menjadi ${_displayQuantity(item['stock_after'])} ${item['unit']}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppPalette.muted,
                            ),
                          ),
                          if (reason != null && reason != defaultReason) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Alasan: $reason',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppPalette.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: difference > 0
                              ? const Color(0xFFE8F8EF)
                              : const Color(0xFFFFEDEE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${difference > 0 ? '+' : ''}${_displayQuantity(difference)} ${item['unit']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: difference > 0
                                ? const Color(0xFF20A66A)
                                : AppPalette.danger,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _resultMetric(String label, int value, IconData icon) => Expanded(
    child: Column(
      children: [
        Icon(icon, size: 19, color: Colors.white.withValues(alpha: .88)),
        const SizedBox(height: 6),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 21,
            color: Colors.white,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withValues(alpha: .82),
          ),
        ),
      ],
    ),
  );

  Widget _resultDivider() => Container(
    width: 1,
    height: 54,
    color: Colors.white.withValues(alpha: .25),
  );

  void _finishToInventory(BuildContext context) {
    var routesToClose = 2;
    Navigator.popUntil(context, (_) => routesToClose-- <= 0);
  }

  String _displayQuantity(dynamic raw) {
    final value = (raw as num?)?.toDouble() ?? 0;
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value
              .toStringAsFixed(3)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
  }
}

class _AdjustmentDraft {
  const _AdjustmentDraft(this.item, this.physicalStock);
  final Map<String, dynamic> item;
  final double physicalStock;
}

Widget _back(BuildContext context) => InkWell(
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
);
