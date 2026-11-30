import 'dart:typed_data';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_page_bar.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/inventory/widgets/inventory_addon_guard.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

enum _InventoryAnalyticsPeriod { all, today, week, month, year, custom }

class InventoryAnalyticsScreen extends StatefulWidget {
  const InventoryAnalyticsScreen({super.key});

  @override
  State<InventoryAnalyticsScreen> createState() =>
      _InventoryAnalyticsScreenState();
}

class _InventoryAnalyticsScreenState extends State<InventoryAnalyticsScreen> {
  _InventoryAnalyticsPeriod _period = _InventoryAnalyticsPeriod.month;
  DateTimeRange? _customRange;
  Map<String, dynamic> _data = const {};
  bool _loading = true;
  bool _isExporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  DateTimeRange? _rangeFor(_InventoryAnalyticsPeriod period) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (period) {
      _InventoryAnalyticsPeriod.all => null,
      _InventoryAnalyticsPeriod.today => DateTimeRange(
        start: today,
        end: today,
      ),
      _InventoryAnalyticsPeriod.week => DateTimeRange(
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
      _InventoryAnalyticsPeriod.month => DateTimeRange(
        start: DateTime(today.year, today.month, 1),
        end: today,
      ),
      _InventoryAnalyticsPeriod.year => DateTimeRange(
        start: DateTime(today.year, 1, 1),
        end: today,
      ),
      _InventoryAnalyticsPeriod.custom => _customRange,
    };
  }

  String get _periodLabel {
    final formatter = DateFormat('d MMM yyyy', 'id_ID');
    return switch (_period) {
      _InventoryAnalyticsPeriod.all => 'Semua Periode',
      _InventoryAnalyticsPeriod.today => 'Hari Ini',
      _InventoryAnalyticsPeriod.week => '7 Hari Terakhir',
      _InventoryAnalyticsPeriod.month => 'Bulan Ini',
      _InventoryAnalyticsPeriod.year => 'Tahun Ini',
      _InventoryAnalyticsPeriod.custom when _customRange != null =>
        '${formatter.format(_customRange!.start)} – ${formatter.format(_customRange!.end)}',
      _ => 'Periode Custom',
    };
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final range = _rangeFor(_period);
      final data = await context.read<InventoryProvider>().fetchAnalytics(
        startDate: range?.start,
        endDate: range?.end,
      );
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Analitik inventory gagal dimuat.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InventoryAddonGuard(
      child: AppScaffold(
        backgroundColor: AppPalette.surface,
        appBar: AppPageBar(
          title: 'Analitik Inventory',
          actions: [
            IconButton(
              tooltip: 'Export analitik',
              onPressed: _loading || _data.isEmpty || _isExporting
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
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.download_rounded,
                        color: AppPalette.primary,
                      ),
                    ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: _loading && _data.isEmpty
              ? const _AnalyticsSkeleton()
              : _error != null && _data.isEmpty
              ? _errorState()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      18,
                      12,
                      18,
                      MediaQuery.viewPaddingOf(context).bottom + 32,
                    ),
                    children: [
                      if (_loading) ...[
                        const LinearProgressIndicator(
                          minHeight: 2,
                          color: AppPalette.primary,
                          backgroundColor: AppPalette.primaryPale,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _summaryCards(),
                      const SizedBox(height: 12),
                      _periodCard(),
                      const SizedBox(height: 18),
                      _ownerInsights(),
                      const SizedBox(height: 26),
                      _sectionTitle(
                        'Kategori Paling Aktif',
                        'Setiap stok masuk, dipakai, atau disesuaikan dihitung satu kali, termasuk riwayat barang yang sudah diarsipkan.',
                      ),
                      const SizedBox(height: 10),
                      ..._categoryCards(),
                      const SizedBox(height: 24),
                      _sectionTitle(
                        'Barang Paling Sering Dipakai',
                        'Peringkat periode ini. Barang arsip tetap ditampilkan untuk menjaga histori.',
                      ),
                      const SizedBox(height: 10),
                      _topItems(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _periodCard() => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEDEFF3)),
    ),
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
            Icons.calendar_month_rounded,
            size: 21,
            color: AppPalette.primary,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PERIODE ANALITIK',
                style: TextStyle(
                  fontSize: 10,
                  color: AppPalette.primary,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _periodLabel,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppPalette.ink,
                  fontWeight: AppFont.w700,
                ),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: _showPeriodPicker,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          iconAlignment: IconAlignment.end,
          label: const Text('Ubah'),
        ),
      ],
    ),
  );

  Widget _summaryCards() {
    final summary = Map<String, dynamic>.from(_data['summary'] ?? const {});
    final incoming = (summary['incoming'] as num?)?.toInt() ?? 0;
    final outgoing = (summary['outgoing'] as num?)?.toInt() ?? 0;
    final adjustments = (summary['adjustments'] as num?)?.toInt() ?? 0;
    final purchaseTotal = (summary['purchase_total'] as num?)?.toDouble() ?? 0;
    final inventoryValue = (_data['inventory_value'] as num?)?.toDouble() ?? 0;
    final total = incoming + outgoing + adjustments;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.primary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.query_stats_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aktivitas stok',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFFFFD9CD),
                        fontWeight: AppFont.w600,
                      ),
                    ),
                    Text(
                      '$total aktivitas',
                      style: const TextStyle(
                        fontSize: 25,
                        color: Colors.white,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'RINGKASAN',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.white,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ],
          ),
          if (purchaseTotal > 0 || inventoryValue > 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Container(
                height: 1,
                color: Colors.white.withValues(alpha: .2),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _moneyMetric('Pembelian periode ini', purchaseTotal),
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: Colors.white.withValues(alpha: .2),
                ),
                Expanded(
                  child: _moneyMetric('Estimasi nilai stok', inventoryValue),
                ),
              ],
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Container(
              height: 1,
              color: Colors.white.withValues(alpha: .2),
            ),
          ),
          Row(
            children: [
              Expanded(child: _metric('Masuk', incoming, Icons.south_rounded)),
              const SizedBox(width: 8),
              Expanded(
                child: _metric('Pemakaian', outgoing, Icons.north_rounded),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metric(
                  'Penyesuaian',
                  adjustments,
                  Icons.sync_alt_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, dynamic value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontWeight: AppFont.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: Color(0xFFFFE1D8)),
        ),
      ],
    ),
  );

  Widget _moneyMetric(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Color(0xFFFFE1D8)),
        ),
        const SizedBox(height: 3),
        Text(
          'Rp${NumberFormat.decimalPattern('id_ID').format(value.round())}',
          style: const TextStyle(
            fontSize: 15,
            color: Colors.white,
            fontWeight: AppFont.w800,
          ),
        ),
      ],
    ),
  );

  Widget _ownerInsights() {
    final rows = List<Map<String, dynamic>>.from(
      _data['category_units'] ?? const [],
    );
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final key =
          row['category_id']?.toString() ?? row['category_name'].toString();
      grouped.putIfAbsent(key, () => []).add(row);
    }
    final categories = grouped.values.toList()
      ..sort((a, b) => _activityCount(b).compareTo(_activityCount(a)));
    final topCategory = categories.isEmpty
        ? '-'
        : categories.first.first['category_name']?.toString() ?? '-';
    final topItems = List<Map<String, dynamic>>.from(
      _data['top_items'] ?? const [],
    );
    final topItem = topItems.isEmpty
        ? '-'
        : topItems.first['item_name']?.toString() ?? '-';
    final topItemCount = topItems.isEmpty
        ? 0
        : (topItems.first['outgoing_count'] as num?)?.toInt() ?? 0;
    final topItemArchived =
        topItems.isNotEmpty &&
        (topItems.first['item_status'] as num?)?.toInt() != 1;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFEDEFF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sorotan untuk Owner',
            style: TextStyle(fontSize: 15, fontWeight: AppFont.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Informasi utama yang perlu diperhatikan pada periode ini.',
            style: TextStyle(fontSize: 11, color: AppPalette.muted),
          ),
          const SizedBox(height: 14),
          _insightRow(
            Icons.category_outlined,
            'Kategori paling aktif',
            topCategory,
          ),
          const Divider(height: 20, color: Color(0xFFEDEFF3)),
          _insightRow(
            Icons.local_laundry_service_outlined,
            'Barang paling sering dipakai',
            topItemCount == 0
                ? topItem
                : '$topItem • $topItemCount kali${topItemArchived ? ' • Diarsipkan' : ''}',
          ),
        ],
      ),
    );
  }

  Widget _insightRow(IconData icon, String label, String value) => Row(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppPalette.primarySoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: AppPalette.primary),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppPalette.muted),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: AppFont.w700),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _sectionTitle(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: AppFont.w800),
      ),
      const SizedBox(height: 3),
      Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          height: 1.35,
          color: AppPalette.muted,
        ),
      ),
    ],
  );

  List<Widget> _categoryCards() {
    final rows = List<Map<String, dynamic>>.from(
      _data['category_units'] ?? const [],
    );
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final key =
          row['category_id']?.toString() ?? row['category_name'].toString();
      grouped.putIfAbsent(key, () => []).add(row);
    }
    final categories = grouped.values.toList()
      ..sort((a, b) => _activityCount(b).compareTo(_activityCount(a)));
    if (categories.isEmpty) return [_emptyCard('Belum ada aktivitas kategori')];
    return categories.asMap().entries.map((entry) {
      final units = entry.value;
      final name = units.first['category_name']?.toString() ?? 'Tanpa kategori';
      final activityCount = _activityCount(units);
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFECEEF1)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: entry.key == 0
                    ? AppPalette.primary
                    : AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${entry.key + 1}',
                style: TextStyle(
                  fontSize: 15,
                  color: entry.key == 0 ? Colors.white : AppPalette.primary,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$activityCount kali pencatatan stok',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _activityBadge(
                          'Masuk',
                          _categoryCount(units, 'incoming_count'),
                          const Color(0xFF22B573),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _activityBadge(
                          'Dipakai',
                          _categoryCount(units, 'outgoing_count'),
                          AppPalette.danger,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _activityBadge(
                          'Disesuaikan',
                          _categoryCount(units, 'adjustment_count'),
                          AppPalette.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  int _activityCount(List<Map<String, dynamic>> rows) => rows.fold(
    0,
    (total, row) => total + ((row['activity_count'] as num?)?.toInt() ?? 0),
  );

  int _categoryCount(List<Map<String, dynamic>> rows, String key) =>
      rows.fold(0, (total, row) => total + ((row[key] as num?)?.toInt() ?? 0));

  Widget _activityBadge(String label, int value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        Text(
          '$value',
          style: TextStyle(
            fontSize: 14,
            color: color,
            fontWeight: AppFont.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 8, color: AppPalette.muted),
        ),
      ],
    ),
  );

  Widget _topItems() {
    final rows = List<Map<String, dynamic>>.from(
      _data['top_items'] ?? const [],
    );
    if (rows.isEmpty) return _emptyCard('Belum ada pemakaian barang');
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFECEEF1)),
      ),
      child: Column(
        children: rows.asMap().entries.map((entry) {
          final row = entry.value;
          final quantity = (row['outgoing_quantity'] as num?)?.toDouble() ?? 0;
          final isArchived = (row['item_status'] as num?)?.toInt() != 1;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: entry.key == 0
                            ? AppPalette.primary
                            : AppPalette.primarySoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        '${entry.key + 1}',
                        style: TextStyle(
                          color: entry.key == 0
                              ? Colors.white
                              : AppPalette.primary,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  row['item_name']?.toString() ?? '-',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: AppFont.w700,
                                  ),
                                ),
                              ),
                              if (isArchived) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F3F5),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Diarsipkan',
                                    style: TextStyle(
                                      fontSize: 8,
                                      color: AppPalette.muted,
                                      fontWeight: AppFont.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${row['category_name'] ?? '-'} • ${row['outgoing_count'] ?? 0} kali dipakai',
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
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 105),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0F0),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '${formatCompactQuantity(quantity, maxDecimalDigits: 3)} ${row['unit'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.danger,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (entry.key != rows.length - 1)
                const Divider(height: 1, indent: 63, endIndent: 14),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _emptyCard(String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFFECEEF1)),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12, color: AppPalette.muted),
    ),
  );

  Widget _errorState() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_rounded, size: 44, color: AppPalette.muted),
        const SizedBox(height: 10),
        Text(_error!, style: const TextStyle(color: AppPalette.muted)),
        const SizedBox(height: 8),
        TextButton(onPressed: _load, child: const Text('Coba Lagi')),
      ],
    ),
  );

  Future<void> _showExportSheet() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => ReportDownloadSheet(
      isExporting: _isExporting,
      description:
          'Export analitik inventory untuk $_periodLabel. Data mengikuti periode yang aktif.',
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
    if (_isExporting || _data.isEmpty) return;
    setState(() => _isExporting = true);
    try {
      final logo = pdf ? await ReportExportService.loadLogoBytes() : null;
      if (!mounted) return;
      final document = _buildExportDocument(logo);
      final range = _rangeFor(_period);
      final suffix = range == null
          ? 'semua_periode'
          : '${ReportExportBuilder.formatFileDate(range.start)}_sd_${ReportExportBuilder.formatFileDate(range.end)}';
      final fileName = 'analitik_inventory_$suffix';
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: document,
          fileName: '$fileName.pdf',
          shareTitle: 'Analitik Inventory Piposmart Pro',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: document,
          fileName: '$fileName.xlsx',
          shareTitle: 'Analitik Inventory Piposmart Pro',
        );
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal export analitik inventory',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildExportDocument(Uint8List? logo) {
    final summary = Map<String, dynamic>.from(_data['summary'] ?? const {});
    final incoming = (summary['incoming'] as num?)?.toInt() ?? 0;
    final outgoing = (summary['outgoing'] as num?)?.toInt() ?? 0;
    final adjustments = (summary['adjustments'] as num?)?.toInt() ?? 0;
    final total = (summary['total'] as num?)?.toInt() ?? 0;
    final purchaseTotal = (summary['purchase_total'] as num?)?.toDouble() ?? 0;
    final inventoryValue = (_data['inventory_value'] as num?)?.toDouble() ?? 0;
    final categoryRows =
        List<Map<String, dynamic>>.from(_data['category_units'] ?? const [])
            .map(
              (row) => [
                row['category_name']?.toString() ?? '-',
                row['unit']?.toString() ?? '-',
                '${row['activity_count'] ?? 0}',
                '${row['incoming_count'] ?? 0}',
                '${row['outgoing_count'] ?? 0}',
                '${row['adjustment_count'] ?? 0}',
              ],
            )
            .toList();
    final itemRows = List<Map<String, dynamic>>.from(_data['top_items'] ?? const [])
        .map(
          (row) => [
            row['item_name']?.toString() ?? '-',
            (row['item_status'] as num?)?.toInt() == 1 ? 'Aktif' : 'Diarsipkan',
            row['category_name']?.toString() ?? '-',
            '${row['outgoing_count'] ?? 0}',
            '${formatCompactQuantity((row['outgoing_quantity'] as num?)?.toDouble() ?? 0, maxDecimalDigits: 3)} ${row['unit'] ?? ''}',
          ],
        )
        .toList();
    return ReportPdfDocument(
      title: 'Analitik Inventory',
      subtitle:
          'Ringkasan aktivitas dan pemakaian stok outlet, termasuk histori barang arsip.',
      periodLabel: 'Periode Analitik',
      rangeLabel: _periodLabel,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: '$total Aktivitas',
      primaryCaption: 'Total aktivitas stok',
      metrics: [
        ReportPdfMetric(
          title: 'Stok Masuk',
          value: '$incoming',
          background: PdfColor.fromHex('#EAFBF4'),
          accent: PdfColor.fromHex('#22B573'),
        ),
        ReportPdfMetric(
          title: 'Pemakaian',
          value: '$outgoing',
          background: PdfColor.fromHex('#FFF0F0'),
          accent: PdfColor.fromHex('#E34D59'),
        ),
        ReportPdfMetric(
          title: 'Penyesuaian',
          value: '$adjustments',
          background: PdfColor.fromHex('#FFF0EA'),
          accent: PdfColor.fromHex('#FF6334'),
        ),
        ReportPdfMetric(
          title: 'Pembelian Stok',
          value:
              'Rp${NumberFormat.decimalPattern('id_ID').format(purchaseTotal.round())}',
          background: PdfColor.fromHex('#FFF8E8'),
          accent: PdfColor.fromHex('#D88A00'),
        ),
        ReportPdfMetric(
          title: 'Estimasi Nilai Stok',
          value:
              'Rp${NumberFormat.decimalPattern('id_ID').format(inventoryValue.round())}',
          background: PdfColor.fromHex('#EAFBF4'),
          accent: PdfColor.fromHex('#22B573'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Aktivitas per Kategori dan Satuan',
          headers: const [
            'Kategori',
            'Satuan',
            'Aktivitas',
            'Masuk',
            'Dipakai',
            'Disesuaikan',
          ],
          rows: categoryRows,
        ),
        ReportPdfTable(
          title: 'Barang Paling Sering Dipakai',
          headers: const [
            'Barang',
            'Status',
            'Kategori',
            'Frekuensi',
            'Jumlah Dipakai',
          ],
          rows: itemRows,
        ),
      ],
      logoBytes: logo,
      landscape: true,
    );
  }

  Future<void> _applyPeriod(_InventoryAnalyticsPeriod period) async {
    if (period == _InventoryAnalyticsPeriod.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(now.year - 5, 1, 1),
        lastDate: now,
        initialDateRange: _customRange,
        helpText: 'Pilih Periode Analitik Inventory',
        saveText: 'TERAPKAN',
      );
      if (range == null || !mounted) return;
      _customRange = range;
    }
    setState(() => _period = period);
    await _load();
  }

  Future<void> _showPeriodPicker() async {
    final selected = await showModalBottomSheet<_InventoryAnalyticsPeriod>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE1E4E8),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilih Periode Analitik',
                  style: TextStyle(fontSize: 18, fontWeight: AppFont.w800),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Data analitik mengikuti periode yang dipilih.',
                  style: TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _InventoryAnalyticsPeriod.values.length,
                    itemBuilder: (context, index) {
                      final option = _InventoryAnalyticsPeriod.values[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        decoration: BoxDecoration(
                          color: option == _period
                              ? AppPalette.primarySoft
                              : const Color(0xFFFAFBFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: option == _period
                                ? AppPalette.primaryBorder
                                : const Color(0xFFEDEFF3),
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 13,
                          ),
                          title: Text(switch (option) {
                            _InventoryAnalyticsPeriod.all => 'Semua Periode',
                            _InventoryAnalyticsPeriod.today => 'Hari Ini',
                            _InventoryAnalyticsPeriod.week => '7 Hari Terakhir',
                            _InventoryAnalyticsPeriod.month => 'Bulan Ini',
                            _InventoryAnalyticsPeriod.year => 'Tahun Ini',
                            _InventoryAnalyticsPeriod.custom =>
                              'Pilih Rentang Tanggal',
                          }),
                          trailing: option == _period
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppPalette.primary,
                                )
                              : null,
                          onTap: () => Navigator.pop(sheetContext, option),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) await _applyPeriod(selected);
  }
}

class _AnalyticsSkeleton extends StatelessWidget {
  const _AnalyticsSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: const [
      AppShimmer(child: AppSkeletonBox(height: 72, radius: 15)),
      SizedBox(height: 16),
      Row(
        children: [
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
          SizedBox(width: 8),
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
          SizedBox(width: 8),
          Expanded(child: AppShimmer(child: AppSkeletonBox(height: 110))),
        ],
      ),
      SizedBox(height: 24),
      AppShimmer(child: AppSkeletonBox(width: 210, height: 18)),
      SizedBox(height: 12),
      AppShimmer(child: AppSkeletonBox(height: 132, radius: 15)),
      SizedBox(height: 9),
      AppShimmer(child: AppSkeletonBox(height: 132, radius: 15)),
    ],
  );
}
