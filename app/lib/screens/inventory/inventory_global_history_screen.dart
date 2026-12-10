import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'dart:typed_data';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/inventory_quantity_formatter.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_period_filter_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_content_state.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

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
  bool _searching = false;
  String _query = '';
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
  Widget build(BuildContext context) => Builder(builder: _buildContent);

  Widget _buildContent(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final rows = q.isEmpty
        ? _rows
        : _rows
              .where(
                (r) =>
                    (r['item_name']?.toString().toLowerCase() ?? '').contains(
                      q,
                    ) ||
                    (r['note']?.toString().toLowerCase() ?? '').contains(q),
              )
              .toList();
    return AppScaffold(
      backgroundColor: const Color(0xFFF1F2F4),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
                    color: AppPalette.ink,
                  ),
                  Expanded(
                    child: _searching
                        ? TextField(
                            autofocus: true,
                            onChanged: (v) => setState(() => _query = v),
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppPalette.ink,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Cari nama barang atau keterangan',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: AppPalette.muted,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                            ),
                          )
                        : const Text(
                            'Riwayat Inventori',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                  ),
                  IconButton(
                    tooltip: _searching ? 'Tutup pencarian' : 'Cari',
                    onPressed: () => setState(() {
                      _searching = !_searching;
                      if (!_searching) _query = '';
                    }),
                    icon: Icon(
                      _searching ? Icons.close_rounded : Icons.search_rounded,
                      color: AppPalette.ink,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Filter & export',
                    onPressed: _showOptions,
                    icon: Badge(
                      isLabelVisible: _startDate != null,
                      smallSize: 7,
                      backgroundColor: AppPalette.primary,
                      child: const Icon(
                        Icons.tune_rounded,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 44,
              margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _tab('', 'Semua'),
                  _tab('in', 'Masuk'),
                  _tab('out', 'Keluar'),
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
                  : rows.isEmpty
                  ? _emptyState()
                  : RefreshIndicator(
                      color: AppPalette.primary,
                      onRefresh: () => _load(force: true),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _movement(rows[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.date_range_outlined,
                color: AppPalette.primary,
              ),
              title: const Text('Filter Tanggal'),
              subtitle: Text(_rangeLabel),
              onTap: () => Navigator.pop(ctx, 'date'),
            ),
            ListTile(
              leading: const Icon(
                Icons.file_download_outlined,
                color: AppPalette.primary,
              ),
              title: const Text('Export Riwayat'),
              subtitle: const Text('PDF atau Excel, mengikuti filter aktif'),
              enabled: _rows.isNotEmpty && !_isExporting,
              onTap: () => Navigator.pop(ctx, 'export'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'date') await _showDateFilter();
    if (choice == 'export') await _showExportSheet();
  }

  Widget _tab(String value, String label) {
    final selected = _type == value;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _type = value);
          _load();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFD9DE) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? AppFont.w700 : AppFont.w500,
              color: selected ? AppPalette.primary : AppPalette.muted,
            ),
          ),
        ),
      ),
    );
  }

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

  Widget _movement(Map<String, dynamic> row) {
    final type = row['type']?.toString() ?? '';
    final isOut = type == 'out';
    final isIn = type == 'in' || type == 'initial';
    final color = isOut
        ? AppPalette.danger
        : isIn
        ? const Color(0xFF1E9E4A)
        : AppPalette.warning;
    final note = row['note']?.toString().trim() ?? '';
    final reason = note.isNotEmpty
        ? note
        : switch (type) {
            'in' => 'Stok masuk',
            'out' => 'Stok keluar',
            'initial' => 'Stok awal',
            _ => 'Penyesuaian stok',
          };
    final date = _parseDate(row['created_at']);
    final now = DateTime.now();
    final sameDay =
        date != null &&
        date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final when = date == null
        ? '-'
        : DateFormat(sameDay ? 'HH:mm' : 'dd/MM/yy, HH:mm').format(date);
    return Container(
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
                  row['item_name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                    color: Color(0xFF1F2933),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppPalette.ink),
                ),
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
          Text(
            formatInventoryMovementAmount(
              row,
              fallbackUnit: row['item_unit']?.toString() ?? '',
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
            EmptyArt(icon: Icons.history_rounded),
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
