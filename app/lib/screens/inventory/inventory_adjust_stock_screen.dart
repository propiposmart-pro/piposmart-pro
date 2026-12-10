import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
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

part 'widgets/inventory_adjust_confirmation.dart';
part 'widgets/inventory_adjust_success.dart';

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
  Widget build(BuildContext context) => Builder(builder: _buildContent);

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
          EmptyArt(icon: Icons.inventory_2_outlined),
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
