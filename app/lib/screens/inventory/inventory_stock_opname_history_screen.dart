import 'dart:typed_data';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/screens/report/deposit/deposit_period_filter_sheet.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';

class InventoryStockOpnameHistoryScreen extends StatefulWidget {
  const InventoryStockOpnameHistoryScreen({super.key});

  @override
  State<InventoryStockOpnameHistoryScreen> createState() =>
      _InventoryStockOpnameHistoryScreenState();
}

class _InventoryStockOpnameHistoryScreenState
    extends State<InventoryStockOpnameHistoryScreen> {
  bool _loading = true;
  String? _error;
  List<_OpnameSession> _sessions = const [];
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isExporting = false;

  List<_OpnameSession> get _filteredSessions => _sessions.where((session) {
    if (_startDate == null || _endDate == null) return true;
    final date = DateUtils.dateOnly(session.createdAt);
    return !date.isBefore(DateUtils.dateOnly(_startDate!)) &&
        !date.isAfter(DateUtils.dateOnly(_endDate!));
  }).toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final rows = await context
          .read<InventoryProvider>()
          .fetchAdjustmentSessions();
      final sessions = rows.map(_OpnameSession.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (mounted) {
        setState(() {
          _sessions = sessions;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Riwayat penyesuaian stok gagal dimuat.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      InventoryAddonGuard(child: Builder(builder: _buildContent));

  Widget _buildContent(BuildContext context) => AppScaffold(
    backgroundColor: AppPalette.surface,
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
            child: Row(
              children: [
                _back(context),
                const SizedBox(width: 10),
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Riwayat Penyesuaian',
                      maxLines: 1,
                      style: TextStyle(fontSize: 18, fontWeight: AppFont.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Export riwayat',
                  onPressed:
                      _loading || _isExporting || _filteredSessions.isEmpty
                      ? null
                      : _showExportSheet,
                  icon: _isExporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Image.asset(
                          'assets/icons/ic_download.webp',
                          width: 22,
                          height: 22,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.download_rounded, size: 22),
                        ),
                ),
                IconButton(
                  tooltip: 'Filter tanggal',
                  onPressed: _showDateFilter,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(42, 42),
                    backgroundColor: _startDate == null
                        ? Colors.white
                        : AppPalette.primarySoft,
                    side: BorderSide(
                      color: _startDate == null
                          ? const Color(0xFFE9EAEC)
                          : AppPalette.primaryBorder,
                    ),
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
          const Padding(
            padding: EdgeInsets.fromLTRB(70, 0, 18, 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Catatan pemeriksaan dan pencocokan stok fisik',
                style: TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
            ),
          ),
          if (_startDate != null) _activeDateFilter(),
          Expanded(child: _content()),
        ],
      ),
    ),
  );

  Widget _content() {
    if (_loading) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => Container(
          height: 126,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    }
    if (_error != null) {
      return _message(
        Icons.cloud_off_outlined,
        _error!,
        'Periksa koneksi lalu coba kembali.',
        _load,
      );
    }
    final sessions = _filteredSessions;
    if (sessions.isEmpty) {
      return _message(
        _startDate == null
            ? Icons.fact_check_outlined
            : Icons.filter_alt_off_outlined,
        _startDate == null
            ? 'Belum ada penyesuaian stok'
            : 'Riwayat tidak ditemukan',
        _startDate == null
            ? 'Riwayat akan muncul setelah stok fisik disesuaikan.'
            : 'Coba pilih rentang tanggal yang lain.',
        null,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          _summaryPanel(sessions),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Riwayat Pemeriksaan',
                  style: TextStyle(fontSize: 14, fontWeight: AppFont.w800),
                ),
              ),
              Text(
                '${sessions.length} kegiatan',
                style: const TextStyle(fontSize: 11, color: AppPalette.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...sessions.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _sessionCard(session),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryPanel(List<_OpnameSession> sessions) {
    final inspected = sessions.fold<int>(
      0,
      (total, session) => total + session.inspectedCount,
    );
    final adjusted = sessions.fold<int>(
      0,
      (total, session) => total + session.adjustedCount,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Pemeriksaan',
            style: TextStyle(fontSize: 13, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryMetric(
                '${sessions.length}',
                'Kegiatan',
                Icons.event_note_outlined,
              ),
              _summaryDivider(),
              _summaryMetric(
                '$inspected',
                'Barang diperiksa',
                Icons.inventory_2_outlined,
              ),
              _summaryDivider(),
              _summaryMetric('$adjusted', 'Disesuaikan', Icons.tune_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(String value, String label, IconData icon) => Expanded(
    child: Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: AppPalette.primary),
        ),
        const SizedBox(height: 7),
        Text(
          value,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 9, color: AppPalette.muted),
        ),
      ],
    ),
  );

  Widget _summaryDivider() =>
      Container(width: 1, height: 54, color: AppPalette.primaryBorder);

  Widget _sessionCard(_OpnameSession session) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFEDEFF3)),
    ),
    child: InkWell(
      onTap: () => _showDetail(session),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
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
                    Icons.fact_check_outlined,
                    color: AppPalette.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat(
                          'd MMMM yyyy',
                          'id_ID',
                        ).format(session.createdAt),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat('HH:mm').format(session.createdAt)} • ${session.actorName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppPalette.muted,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${session.inspectedCount} barang diperiksa',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppPalette.muted,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: session.adjustedCount > 0
                          ? AppPalette.primarySoft
                          : const Color(0xFFEAF8F2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      session.adjustedCount > 0
                          ? '${session.adjustedCount} disesuaikan'
                          : 'Semua sesuai',
                      style: TextStyle(
                        fontSize: 9,
                        color: session.adjustedCount > 0
                            ? AppPalette.primary
                            : const Color(0xFF16845B),
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  String get _rangeLabel => _startDate != null && _endDate != null
      ? ReportExportBuilder.formatDateRange(_startDate!, _endDate!)
      : 'Semua Periode';

  Widget _activeDateFilter() => Container(
    margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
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
                style: const TextStyle(fontSize: 11, fontWeight: AppFont.w600),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Hapus filter',
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() {
            _startDate = null;
            _endDate = null;
          }),
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ],
    ),
  );

  Future<void> _showDateFilter() async {
    final today = DateTime.now();
    final range = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DepositPeriodFilterSheet(
        initialRange: DateTimeRange(
          start: _startDate ?? today.subtract(const Duration(days: 29)),
          end: _endDate ?? today,
        ),
      ),
    );
    if (range == null || !mounted) return;
    setState(() {
      _startDate = range.start;
      _endDate = range.end;
    });
  }

  Future<void> _showExportSheet() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => ReportDownloadSheet(
      isExporting: _isExporting,
      description:
          'Export riwayat penyesuaian stok untuk $_rangeLabel. Data mengikuti filter yang aktif.',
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
    final sessions = _filteredSessions;
    if (_isExporting || sessions.isEmpty) return;
    setState(() => _isExporting = true);
    try {
      final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
      if (!mounted) return;
      final document = _buildExportDocument(sessions, logo);
      final rangeName = _startDate != null && _endDate != null
          ? '${ReportExportBuilder.formatFileDate(_startDate!)}_sd_${ReportExportBuilder.formatFileDate(_endDate!)}'
          : 'semua_periode';
      final fileName = 'riwayat_penyesuaian_stok_$rangeName';
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: document,
          fileName: '$fileName.pdf',
          shareTitle: 'Riwayat Penyesuaian Stok Piposmart Pro',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: document,
          fileName: '$fileName.xlsx',
          shareTitle: 'Riwayat Penyesuaian Stok Piposmart Pro',
        );
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal export riwayat penyesuaian stok',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildExportDocument(
    List<_OpnameSession> sessions,
    Uint8List? logo,
  ) {
    final inspected = sessions.fold<int>(
      0,
      (total, session) => total + session.inspectedCount,
    );
    final adjusted = sessions.fold<int>(
      0,
      (total, session) => total + session.adjustedCount,
    );
    final rows = <List<String>>[];
    for (final session in sessions) {
      for (final item in session.items) {
        final before = (item['stock_before'] as num?)?.toDouble() ?? 0;
        final after = (item['stock_after'] as num?)?.toDouble() ?? 0;
        final specificReason = item['specific_reason']?.toString().trim() ?? '';
        rows.add([
          DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(session.createdAt),
          ReportExportBuilder.sanitizeText(session.reference),
          ReportExportBuilder.sanitizeText(
            item['item_name']?.toString() ?? '-',
          ),
          '${_qty(before)} ${item['item_unit'] ?? ''}',
          '${_qty(after)} ${item['item_unit'] ?? ''}',
          '${after > before ? '+' : ''}${_qty(after - before)} ${item['item_unit'] ?? ''}',
          ReportExportBuilder.sanitizeText(session.actorName),
          ReportExportBuilder.sanitizeText(
            specificReason.isEmpty ? session.defaultReason : specificReason,
          ),
        ]);
      }
    }
    return ReportPdfDocument(
      title: 'Riwayat Penyesuaian Stok',
      subtitle: 'Hasil pemeriksaan dan pencocokan stok fisik dengan sistem.',
      periodLabel: 'Penyesuaian Stok',
      rangeLabel: _rangeLabel,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: '${sessions.length} Kegiatan',
      primaryCaption: 'Total kegiatan penyesuaian stok',
      metrics: [
        ReportPdfMetric(
          title: 'Barang Diperiksa',
          value: '$inspected',
          background: PdfColor.fromHex('#FFF0EA'),
          accent: PdfColor.fromHex('#FF6334'),
        ),
        ReportPdfMetric(
          title: 'Sesuai',
          value: '${inspected - adjusted}',
          background: PdfColor.fromHex('#F4F6F8'),
          accent: PdfColor.fromHex('#526275'),
        ),
        ReportPdfMetric(
          title: 'Disesuaikan',
          value: '$adjusted',
          background: PdfColor.fromHex('#FFF0EA'),
          accent: PdfColor.fromHex('#FF6334'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Detail Penyesuaian',
          subtitle: '${rows.length} barang diperiksa',
          headers: const [
            'Tanggal',
            'Referensi',
            'Barang',
            'Stok Sistem',
            'Stok Fisik',
            'Selisih',
            'Petugas',
            'Alasan',
          ],
          rows: rows,
        ),
      ],
      logoBytes: logo,
      landscape: true,
    );
  }

  Future<void> _showDetail(_OpnameSession session) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        barrierColor: Colors.black.withValues(alpha: .58),
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => DraggableScrollableSheet(
          initialChildSize: .70,
          minChildSize: .55,
          maxChildSize: .90,
          expand: false,
          builder: (_, controller) => Container(
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .16),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9DDE3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppPalette.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.fact_check_outlined,
                          size: 21,
                          color: AppPalette.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Detail Penyesuaian',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Hasil pencocokan stok fisik',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFEDEFF3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Ringkasan Pemeriksaan',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: AppFont.w800,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppPalette.primarySoft,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${session.adjustedCount} disesuaikan',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: AppPalette.primary,
                                      fontWeight: AppFont.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _detailMeta(
                                    Icons.calendar_today_outlined,
                                    'Tanggal',
                                    DateFormat(
                                      'd MMM yyyy, HH:mm',
                                      'id_ID',
                                    ).format(session.createdAt),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _detailMeta(
                                    Icons.person_outline_rounded,
                                    'Diperiksa oleh',
                                    session.actorName,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              session.reference,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppPalette.muted,
                              ),
                            ),
                            if (session.defaultReason.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppPalette.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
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
                                        'Alasan: ${session.defaultReason}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppPalette.ink,
                                          fontWeight: AppFont.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Barang Diperiksa',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${session.items.length} barang',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...session.items.map(_itemDetail),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _itemDetail(Map<String, dynamic> item) {
    final before = (item['stock_before'] as num?)?.toDouble() ?? 0;
    final after = (item['stock_after'] as num?)?.toDouble() ?? 0;
    final changed = (after - before).abs() > .0005;
    final unit = item['item_unit']?.toString() ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEDEFF3)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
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
                  item['item_name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_qty(before)} → ${_qty(after)} $unit',
                  style: const TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
                if ((item['specific_reason']?.toString().trim() ?? '')
                    .isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Alasan: ${item['specific_reason']}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppPalette.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            changed
                ? '${after > before ? '+' : ''}${_qty(after - before)} $unit'
                : 'Sesuai',
            style: TextStyle(
              fontSize: 10,
              fontWeight: AppFont.w700,
              color: changed ? AppPalette.primary : const Color(0xFF20A66A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailMeta(IconData icon, String label, String value) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(icon, size: 17, color: AppPalette.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 9, color: AppPalette.muted),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontWeight: AppFont.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _message(
    IconData icon,
    String title,
    String description,
    VoidCallback? action,
  ) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 38),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 52, color: AppPalette.primary),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          if (action != null) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: action, child: const Text('Coba Lagi')),
          ],
        ],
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

class _OpnameSession {
  _OpnameSession({
    required this.reference,
    required this.items,
    required this.createdAt,
    required this.actorName,
    required this.inspectedCount,
    required this.adjustedCount,
    required this.defaultReason,
  });

  factory _OpnameSession.fromJson(Map<String, dynamic> json) => _OpnameSession(
    reference: json['reference']?.toString() ?? '-',
    items: List<Map<String, dynamic>>.from(json['items'] ?? const []),
    createdAt:
        DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
    actorName: json['actor_name']?.toString() ?? 'Sistem',
    inspectedCount: (json['inspected_count'] as num?)?.toInt() ?? 0,
    adjustedCount: (json['adjusted_count'] as num?)?.toInt() ?? 0,
    defaultReason: json['default_reason']?.toString() ?? '',
  );

  final String reference;
  final List<Map<String, dynamic>> items;
  final DateTime createdAt;
  final String actorName;
  final int inspectedCount;
  final int adjustedCount;
  final String defaultReason;
  int get matchedCount => inspectedCount - adjustedCount;
}

Widget _back(BuildContext context) => InkWell(
  onTap: () => Navigator.pop(context),
  borderRadius: BorderRadius.circular(22),
  child: Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFE9EAEC)),
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.chevron_left_rounded, size: 26),
  ),
);
