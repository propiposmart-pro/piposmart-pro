import 'dart:typed_data';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/inventory_quantity_formatter.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_period_filter_sheet.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

class InventoryGlobalHistoryScreen extends StatefulWidget {
  const InventoryGlobalHistoryScreen({super.key, this.initialType = ''});

  final String initialType;

  @override
  State<InventoryGlobalHistoryScreen> createState() =>
      _InventoryGlobalHistoryScreenState();
}

class _InventoryGlobalHistoryScreenState
    extends State<InventoryGlobalHistoryScreen> {
  List<Map<String, dynamic>> _rows = const [];
  final Map<String, List<Map<String, dynamic>>> _tabCache = {};
  final Set<String> _collapsed = {};
  late String _type;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _loading = true;
  bool _isExporting = false;
  String? _error;
  int _requestID = 0;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool force = false}) async {
    final requestedType = _type;
    final requestID = ++_requestID;
    if (!force && _tabCache.containsKey(requestedType)) {
      setState(() {
        _rows = _tabCache[requestedType]!;
        _loading = false;
        _error = null;
      });
      return;
    }
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await context.read<InventoryProvider>().fetchAllMovements(
        type: requestedType,
        startDate: _startDate,
        endDate: _endDate,
      );
      _tabCache[requestedType] = rows;
      if (mounted && requestedType == _type) {
        setState(() {
          _rows = rows;
        });
      }
    } catch (_) {
      if (mounted && requestID == _requestID) {
        setState(() => _error = 'Riwayat gagal dimuat.');
      }
    } finally {
      if (mounted && requestID == _requestID) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in _rows) {
      final date = _parseDate(row['created_at']);
      final key = date == null ? '-' : DateFormat('yyyy-MM-dd').format(date);
      groups.putIfAbsent(key, () => []).add(row);
    }
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: Row(
                children: [
                  _back(),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Riwayat',
                      style: TextStyle(fontSize: 21, fontWeight: AppFont.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Export riwayat',
                    onPressed: _loading || _isExporting || _rows.isEmpty
                        ? null
                        : _showExportSheet,
                    icon: _isExporting
                        ? const ReportExportIconSkeleton()
                        : Image.asset(
                            'assets/icons/ic_download.webp',
                            width: 22,
                            height: 22,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.download_rounded,
                              size: 22,
                              color: Colors.black87,
                            ),
                          ),
                  ),
                  IconButton(
                    tooltip: 'Filter tanggal',
                    onPressed: _showDateFilter,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(42, 42),
                      side: BorderSide(
                        color: _startDate == null
                            ? const Color(0xFFE9EAEC)
                            : AppPalette.primaryBorder,
                      ),
                      backgroundColor: _startDate == null
                          ? Colors.white
                          : const Color(0xFFFFEEE8),
                      shape: const CircleBorder(),
                    ),
                    icon: Badge(
                      isLabelVisible: _startDate != null,
                      smallSize: 7,
                      backgroundColor: AppPalette.primary,
                      child: Icon(
                        Icons.filter_list_rounded,
                        size: 21,
                        color: _startDate == null
                            ? AppPalette.ink
                            : AppPalette.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.all(4),
              decoration: AppDecorations.card(radius: 12, shadow: const []),
              child: Row(
                children: [
                  _tab('', 'Semua'),
                  _tab('in', 'Masuk'),
                  _tab('out', 'Keluar'),
                  _tab('adjustment', 'Penyesuaian'),
                ],
              ),
            ),
            if (_startDate != null && _endDate != null) _activeDateFilter(),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const InventoryShimmer(itemCount: 6)
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 42,
                            color: AppPalette.muted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: const TextStyle(color: AppPalette.muted),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    )
                  : groups.isEmpty
                  ? _emptyState()
                  : RefreshIndicator(
                      onRefresh: () => _load(force: true),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                        children: groups.entries.map(_dateGroup).toList(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _back() => InkWell(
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

  Widget _tab(String value, String label) => Expanded(
    child: InkWell(
      onTap: () {
        setState(() => _type = value);
        _load();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _type == value ? const Color(0xFFFFEEE8) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: FittedBox(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: _type == value ? AppFont.w700 : AppFont.w500,
              color: _type == value ? AppPalette.primary : AppPalette.muted,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _activeDateFilter() => Container(
    margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
    decoration: BoxDecoration(
      color: AppPalette.primarySoft,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: AppPalette.primaryBorder),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.date_range_outlined,
          size: 18,
          color: AppPalette.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'FILTER TANGGAL AKTIF',
                style: TextStyle(
                  fontSize: 9,
                  color: AppPalette.primary,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _rangeLabel,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppPalette.ink,
                  fontWeight: AppFont.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Hapus filter tanggal',
          visualDensity: VisualDensity.compact,
          onPressed: _clearDateFilter,
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ],
    ),
  );

  Future<void> _clearDateFilter() async {
    setState(() {
      _startDate = null;
      _endDate = null;
      _tabCache.clear();
    });
    await _load(force: true);
  }

  Widget _dateGroup(MapEntry<String, List<Map<String, dynamic>>> entry) {
    final date = DateTime.tryParse(entry.key);
    final collapsed = _collapsed.contains(entry.key);
    return Column(
      children: [
        InkWell(
          onTap: () => setState(() {
            collapsed
                ? _collapsed.remove(entry.key)
                : _collapsed.add(entry.key);
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Icon(
                  collapsed
                      ? Icons.keyboard_arrow_right_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                ),
                Text(
                  date == null
                      ? '-'
                      : DateFormat('d MMMM yyyy', 'id_ID').format(date),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entry.value.length} aktivitas',
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ],
            ),
          ),
        ),
        if (!collapsed)
          Container(
            decoration: AppDecorations.card(radius: 14, shadow: const []),
            child: Column(
              children: entry.value.asMap().entries.map((row) {
                return Column(
                  children: [
                    _movement(row.value),
                    if (row.key != entry.value.length - 1)
                      const Divider(
                        height: 1,
                        indent: 50,
                        color: Color(0xFFEEF0F3),
                      ),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _movement(Map<String, dynamic> row) {
    final type = row['type']?.toString() ?? '';
    final isInitial = type == 'initial';
    final isIn = type == 'in';
    final isOut = type == 'out';
    final color = isInitial
        ? AppPalette.info
        : isIn
        ? const Color(0xFF22B573)
        : isOut
        ? AppPalette.danger
        : const Color(0xFF4385F5);
    final title = isInitial
        ? 'Stok Awal'
        : isIn
        ? 'Stok Masuk'
        : isOut
        ? 'Stok Keluar'
        : 'Sesuaikan Stok';
    final date = _parseDate(row['created_at']);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withValues(alpha: .12),
        child: Icon(
          isInitial
              ? Icons.inventory_2_outlined
              : isIn
              ? Icons.arrow_downward_rounded
              : isOut
              ? Icons.arrow_upward_rounded
              : Icons.sync_alt_rounded,
          size: 17,
          color: color,
        ),
      ),
      title: Text(
        row['item_name']?.toString() ?? '-',
        style: const TextStyle(fontSize: 14, fontWeight: AppFont.w700),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title • ${date == null ? '-' : DateFormat('EEEE, HH:mm', 'id_ID').format(date)}',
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
      trailing: Text(
        formatInventoryMovementAmount(
          row,
          fallbackUnit: row['item_unit']?.toString() ?? '',
        ),
        style: TextStyle(fontSize: 12, fontWeight: AppFont.w800, color: color),
      ),
    );
  }

  String _actorName(Map<String, dynamic> row) {
    final name = row['actor_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Sistem' : name;
  }

  String _rupiah(double value) =>
      'Rp${NumberFormat.decimalPattern('id_ID').format(value.round())}';

  String get _typeLabel => switch (_type) {
    'in' => 'Stok Masuk',
    'out' => 'Stok Keluar',
    'adjustment' => 'Penyesuaian Stok',
    _ => 'Semua Aktivitas',
  };

  String get _rangeLabel => _startDate != null && _endDate != null
      ? ReportExportBuilder.formatDateRange(_startDate!, _endDate!)
      : 'Semua Periode';

  Future<void> _showExportSheet() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => ReportDownloadSheet(
      isExporting: _isExporting,
      description:
          'Export $_typeLabel untuk $_rangeLabel. Data mengikuti filter yang sedang aktif.',
      onExportPdf: () {
        Navigator.pop(sheetContext);
        _export(pdf: true);
      },
      onExportExcel: () {
        Navigator.pop(sheetContext);
        _export(pdf: false);
      },
    ),
  );

  Future<void> _export({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final rows = await context.read<InventoryProvider>().fetchAllMovements(
        type: _type,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!mounted) return;
      if (rows.isEmpty) {
        CustomToast.show(
          context,
          message: 'Tidak ada riwayat untuk diexport',
          isError: true,
        );
        return;
      }
      final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
      if (!mounted) return;
      final document = _buildExportDocument(rows, logo);
      final typeName = _type.isEmpty ? 'semua' : _type;
      final rangeName = _startDate != null && _endDate != null
          ? '${ReportExportBuilder.formatFileDate(_startDate!)}_sd_${ReportExportBuilder.formatFileDate(_endDate!)}'
          : 'semua_periode';
      final fileName = 'riwayat_inventory_${typeName}_$rangeName';
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: document,
          fileName: '$fileName.pdf',
          shareTitle: 'Riwayat Inventory Piposmart Pro',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: document,
          fileName: '$fileName.xlsx',
          shareTitle: 'Riwayat Inventory Piposmart Pro',
        );
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal export riwayat inventory',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildExportDocument(
    List<Map<String, dynamic>> rows,
    Uint8List? logo,
  ) {
    String activity(Map<String, dynamic> row) => switch (row['type']) {
      'initial' => 'Stok Awal',
      'in' => 'Stok Masuk',
      'out' => 'Stok Keluar',
      'opname' => 'Sesuaikan Stok',
      _ => 'Penyesuaian Stok',
    };

    String stock(dynamic value, Map<String, dynamic> row) {
      final quantity = (value as num?)?.toDouble() ?? 0;
      return '${formatCompactQuantity(quantity, maxDecimalDigits: 3)} ${row['item_unit'] ?? ''}';
    }

    final tableRows = rows.map((row) {
      final date = _parseDate(row['created_at']);
      return [
        date == null
            ? '-'
            : DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(date),
        ReportExportBuilder.sanitizeText(row['item_name']?.toString() ?? '-'),
        ReportExportBuilder.sanitizeText(
          row['category_name']?.toString() ?? 'Tanpa kategori',
        ),
        activity(row),
        stock(row['stock_before'], row),
        formatInventoryMovementAmount(
          row,
          fallbackUnit: row['item_unit']?.toString() ?? '',
        ),
        stock(row['stock_after'], row),
        ((row['purchase_total'] as num?)?.toDouble() ?? 0) > 0
            ? _rupiah((row['purchase_total'] as num).toDouble())
            : '-',
        ReportExportBuilder.sanitizeText(_actorName(row)),
        ReportExportBuilder.sanitizeText(row['note']?.toString() ?? '-'),
      ];
    }).toList();

    final incoming = rows
        .where((row) => row['type'] == 'in' || row['type'] == 'initial')
        .length;
    final outgoing = rows.where((row) => row['type'] == 'out').length;
    final adjustments = rows.length - incoming - outgoing;
    return ReportPdfDocument(
      title: 'Riwayat Inventory',
      subtitle: 'Daftar aktivitas perubahan stok inventory outlet.',
      periodLabel: _typeLabel,
      rangeLabel: _rangeLabel,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: '${rows.length} Aktivitas',
      primaryCaption: 'Total aktivitas sesuai filter',
      metrics: [
        ReportPdfMetric(
          title: 'Stok Masuk',
          value: '$incoming',
          background: PdfColor.fromHex('#EAFBF4'),
          accent: PdfColor.fromHex('#22B573'),
        ),
        ReportPdfMetric(
          title: 'Stok Keluar',
          value: '$outgoing',
          background: PdfColor.fromHex('#FFF0F0'),
          accent: PdfColor.fromHex('#E03131'),
        ),
        ReportPdfMetric(
          title: 'Penyesuaian',
          value: '$adjustments',
          background: PdfColor.fromHex('#EDF4FF'),
          accent: PdfColor.fromHex('#4385F5'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Aktivitas Stok',
          subtitle: '${rows.length} aktivitas diexport',
          headers: const [
            'Tanggal',
            'Barang',
            'Kategori',
            'Aktivitas',
            'Stok Sebelum',
            'Perubahan',
            'Stok Sesudah',
            'Harga Pembelian',
            'Petugas',
            'Catatan',
          ],
          rows: tableRows,
        ),
      ],
      logoBytes: logo,
      landscape: true,
    );
  }

  Widget _emptyState() {
    final filtered = _type.isNotEmpty || _startDate != null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 38),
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
                filtered
                    ? Icons.filter_alt_off_outlined
                    : Icons.history_rounded,
                color: AppPalette.primary,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              filtered
                  ? 'Riwayat tidak ditemukan'
                  : 'Belum ada aktivitas inventory',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              filtered
                  ? 'Coba pilih tipe atau rentang tanggal yang lain.'
                  : 'Perubahan stok akan tampil di halaman ini.',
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
  }

  Future<void> _showDateFilter() async {
    final today = DateTime.now();
    final initialRange = DateTimeRange(
      start: _startDate ?? today.subtract(const Duration(days: 6)),
      end: _endDate ?? today,
    );
    final range = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DepositPeriodFilterSheet(initialRange: initialRange),
    );
    if (range == null || !mounted) return;
    setState(() {
      _startDate = range.start;
      _endDate = range.end;
      _tabCache.clear();
    });
    await _load(force: true);
  }

  DateTime? _parseDate(dynamic raw) =>
      DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
}
