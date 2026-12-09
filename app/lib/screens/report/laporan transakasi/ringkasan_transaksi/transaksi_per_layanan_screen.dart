import 'package:fl_chart/fl_chart.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/report/laporan%20transakasi/data_transaksi/widgets/filter_transaksi_page.dart';
import 'package:piposmart_pro/screens/report/laporan%20transakasi/ringkasan_transaksi/transaksi_per_layanan_skeleton.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'dart:typed_data';
import 'widgets/layanan_empty_state.dart';
import 'widgets/layanan_period_filter_sheet.dart';
import 'widgets/layanan_overview_widgets.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class TransaksiPerLayananScreen extends StatefulWidget {
  const TransaksiPerLayananScreen({super.key});

  @override
  State<TransaksiPerLayananScreen> createState() =>
      _TransaksiPerLayananScreenState();
}

class _TransaksiPerLayananScreenState extends State<TransaksiPerLayananScreen> {
  TransaksiFilter _filter = TransaksiFilter(
    filterBerdasarkan: 'Minggu Ini',
    startDate: DateTime.now().subtract(const Duration(days: 6)),
    endDate: DateTime.now(),
  );
  late DateTime _startDate;
  late DateTime _endDate;
  bool _isExporting = false;
  bool _lastCanRead = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _startDate = DateTime.now().subtract(const Duration(days: 6));
    _endDate = DateTime.now();
    _scrollController.addListener(() {
      if (_scrollController.position.extentAfter < 240) {
        context.read<LaporanProvider>().loadMoreTransaksiPerLayanan();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_service_summary',
    );

    if (canRead && !_lastCanRead) {
      _lastCanRead = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetchData();
      });
    } else if (!canRead) {
      _lastCanRead = false;
    }
  }

  Future<void> _fetchData() async {
    final token = context.read<AuthProvider>().token;
    if (token == null || token.isEmpty) return;

    final fmt = DateFormat('yyyy-MM-dd');

    await context.read<LaporanProvider>().fetchTransaksiPerLayanan(
      token,
      startDate: fmt.format(_startDate),
      endDate: fmt.format(_endDate),
    );
  }

  Future<void> _openFilter() async {
    final result = await showModalBottomSheet<TransaksiFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LayananPeriodFilterSheet(initialFilter: _filter),
    );

    if (result != null) {
      setState(() => _filter = result);
      await _applyFilter(result);
    }
  }

  Future<void> _applyFilter(TransaksiFilter filter) async {
    final token = context.read<AuthProvider>().token;
    if (token == null || token.isEmpty) return;

    final fmt = DateFormat('yyyy-MM-dd');
    DateTime start;
    DateTime end;

    if (filter.filterBerdasarkan == 'Custom' &&
        filter.startDate != null &&
        filter.endDate != null) {
      start = filter.startDate!;
      end = filter.endDate!;
    } else if (filter.filterBerdasarkan == 'Tahunan') {
      final tahun = filter.tahun ?? DateTime.now().year;
      start = DateTime(tahun, 1, 1);
      end = DateTime(tahun, 12, 31);
    } else if (filter.filterBerdasarkan == 'Minggu Ini') {
      start = DateTime.now().subtract(const Duration(days: 6));
      end = DateTime.now();
    } else {
      final bulan = filter.bulan ?? DateTime.now().month;
      final tahun = filter.tahun ?? DateTime.now().year;
      start = DateTime(tahun, bulan, 1);
      end = DateTime(tahun, bulan + 1, 0);
    }

    setState(() {
      _startDate = start;
      _endDate = end;
    });

    await (() async {
      await context.read<LaporanProvider>().fetchTransaksiPerLayanan(
        token,
        startDate: fmt.format(start),
        endDate: fmt.format(end),
      );
    })();
  }

  String get _dateLabel {
    final fmt = DateFormat('MMM yyyy', 'id_ID');

    if (_startDate.month == _endDate.month &&
        _startDate.year == _endDate.year) {
      return fmt.format(_startDate);
    }

    return '${DateFormat('d MMM', 'id_ID').format(_startDate)} s/d '
        '${DateFormat('d MMM yyyy', 'id_ID').format(_endDate)}';
  }

  String get _exportPeriodLabel {
    switch (_filter.filterBerdasarkan) {
      case 'Minggu Ini':
        return 'Minggu Ini';
      case 'Custom':
        return 'Custom';
      case 'Tahunan':
        return 'Tahun ${_startDate.year}';
      default:
        return DateFormat('MMMM yyyy', 'id_ID').format(_startDate);
    }
  }

  Map<String, double> _calculateTotalQuantity(
    List<TransaksiLayananItem> items,
  ) {
    double totalKg = 0;
    double totalPcs = 0;
    double totalM = 0;
    double totalKoin = 0;

    for (final item in items) {
      final rawQty = item.totalQty.trim().toLowerCase();

      final match = RegExp(
        r'([\d.,]+)\s*([a-z]+)',
        caseSensitive: false,
      ).firstMatch(rawQty);
      if (match == null) continue;

      final valueText = match.group(1)?.replaceAll(',', '.') ?? '0';
      final unit = (match.group(2) ?? '').trim();
      final value = double.tryParse(valueText) ?? 0.0;

      if (unit.contains('kg')) {
        totalKg += value;
      } else if (unit.contains('pc')) {
        totalPcs += value;
      } else if (unit.contains('koin')) {
        totalKoin += value;
      } else if (unit.contains('m') && !unit.contains('km')) {
        totalM += value;
      }
    }

    return {
      'kg': double.parse(totalKg.toStringAsFixed(2)),
      'pcs': double.parse(totalPcs.toStringAsFixed(0)),
      'm': double.parse(totalM.toStringAsFixed(2)),
      'koin': double.parse(totalKoin.toStringAsFixed(0)),
    };
  }

  TransaksiPerLayananHeader _buildHeader(
    LaporanProvider provider,
    List<TransaksiLayananItem> items,
  ) {
    final providerHeader = provider.transaksiPerLayananHeader;

    if (providerHeader != null) return providerHeader;

    final totalQty = _calculateTotalQuantity(items);

    return TransaksiPerLayananHeader(
      totalLayanan: items.length,
      totalPesanan: items.fold(0, (sum, e) => sum + e.totalPesanan),
      totalHarga: items.fold(0.0, (sum, e) => sum + e.totalHarga),
      totalQuantity: totalQty,
    );
  }

  List<TransaksiLayananItem> _buildRankedItems(
    List<TransaksiLayananItem> items,
  ) {
    final ranked = List<TransaksiLayananItem>.from(items);
    ranked.sort((a, b) {
      final compareRevenue = b.totalHarga.compareTo(a.totalHarga);
      if (compareRevenue != 0) return compareRevenue;
      return b.totalPesanan.compareTo(a.totalPesanan);
    });
    return ranked;
  }

  String _buildInsightText(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) {
    if (items.isEmpty) {
      return 'Belum ada transaksi layanan pada periode ini.';
    }

    final topRevenue = items.first;
    final topOrder = items.reduce(
      (a, b) => a.totalPesanan >= b.totalPesanan ? a : b,
    );
    final contribution = header.totalHarga > 0
        ? (topRevenue.totalHarga / header.totalHarga) * 100
        : 0;

    if (topRevenue.namaLayanan == topOrder.namaLayanan) {
      return 'Layanan ${topRevenue.namaLayanan} menjadi kontributor utama dengan ${topOrder.totalPesanan} pesanan '
          'dan sekitar ${contribution.toStringAsFixed(0)}% dari total penjualan periode ini.';
    }

    return 'Penjualan terbesar datang dari ${topRevenue.namaLayanan}, sementara volume pesanan tertinggi ada pada '
        '${topOrder.namaLayanan}. Ini menandakan layanan populer dan layanan bernilai tinggi belum tentu sama.';
  }

  Future<void> _showExportSheet(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data layanan untuk diunduh',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description:
            'Download laporan transaksi per layanan dengan branding Piposmart Pro.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf(items, header);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel(items, header);
        },
      ),
    );
  }

  ReportPdfDocument _buildExportDocument(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
    Uint8List? logoBytes,
  ) {
    return ReportPdfDocument(
      title: 'Transaksi Per Layanan',
      subtitle:
          'Analisa performa layanan berdasarkan jumlah pesanan, kuantitas, dan kontribusi penjualan.',
      periodLabel: _exportPeriodLabel,
      rangeLabel: ReportExportBuilder.formatDateRange(_startDate, _endDate),
      filterLabel: _filter.filterBerdasarkan,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: ReportExportBuilder.formatRupiah(header.totalHarga),
      primaryCaption: 'Total penjualan layanan periode ini',
      metrics: [
        ReportPdfMetric(
          title: 'Total Layanan',
          value: '${header.totalLayanan} layanan',
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Total Pesanan',
          value: '${header.totalPesanan} pesanan',
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
        ReportPdfMetric(
          title: 'Total Quantity',
          value: header.totalQuantityText,
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Tabel Layanan',
          subtitle: 'Urut dari kontribusi penjualan terbesar.',
          headers: const ['Layanan', 'Kategori', 'Pesanan', 'Qty', 'Harga'],
          rows: items
              .map(
                (item) => [
                  item.namaLayanan,
                  item.subLabel,
                  '${item.totalPesanan}',
                  item.totalQty,
                  ReportExportBuilder.formatRupiah(item.totalHarga),
                ],
              )
              .toList(),
        ),
      ],
      logoBytes: logoBytes,
    );
  }

  Future<void> _exportPdf(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = context.read<LaporanProvider>();
      await provider.completeExportPages('layanan');
      final exportItems = _buildRankedItems(provider.transaksiPerLayanan);
      final exportHeader = _buildHeader(provider, exportItems);
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(
        exportItems,
        exportHeader,
        logoBytes,
      );
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'transaksi_per_layanan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.pdf',
        shareTitle: 'Transaksi Per Layanan $_dateLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = context.read<LaporanProvider>();
      await provider.completeExportPages('layanan');
      final exportItems = _buildRankedItems(provider.transaksiPerLayanan);
      final exportHeader = _buildHeader(provider, exportItems);
      final document = _buildExportDocument(exportItems, exportHeader, null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'transaksi_per_layanan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.xlsx',
        shareTitle: 'Transaksi Per Layanan $_dateLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  static const Color _kBg = Color(0xFFF6F7FB);
  static const Color _kGreen = Color(0xFF16A34A);
  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ];

  BoxDecoration get _card => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    boxShadow: _shadow,
  );

  Widget _iconChip(IconData icon, {Color color = AppPalette.primary}) =>
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 16, color: color),
      );

  Widget _sectionHeader(IconData icon, String title) => Row(
    children: [
      _iconChip(icon),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppPalette.ink,
        ),
      ),
    ],
  );

  // ---------------------------------------------------------- service row
  Widget _serviceCard(TransaksiLayananItem item, int rank, double share) {
    final isTop = rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isTop ? AppPalette.primary : AppPalette.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isTop ? Colors.white : AppPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.namaLayanan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (item.subLabel.isNotEmpty)
                      Text(
                        item.subLabel,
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Pendapatan',
                    style: TextStyle(fontSize: 10, color: AppPalette.muted),
                  ),
                  Text(
                    ReportExportBuilder.formatRupiah(item.totalHarga),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Dari total pendapatan',
                  style: TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ),
              Text(
                '${(share * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: const Color(0xFFF1F2F6),
              valueColor: const AlwaysStoppedAnimation(AppPalette.primary),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _miniStat('Jumlah pesanan', '${item.totalPesanan}'),
                ),
                _miniDivider(),
                Expanded(
                  child: _miniStat('Total barang', item.totalQty, end: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, {bool end = false}) {
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppPalette.muted),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: end ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniDivider() => Container(
    width: 1,
    height: 28,
    margin: const EdgeInsets.symmetric(horizontal: 10),
    color: const Color(0xFFE5E7EB),
  );

  Widget _insightCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            size: 18,
            color: AppPalette.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppPalette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shareCard(List<TransaksiLayananItem> items, double total) {
    const palette = [
      AppPalette.primary,
      Color(0xFF2563EB),
      Color(0xFF16A34A),
      Color(0xFFEA580C),
      Color(0xFFF59E0B),
      Color(0xFF9CA3AF),
    ];
    final parts = <MapEntry<String, double>>[
      for (final e in items.take(5)) MapEntry(e.namaLayanan, e.totalHarga),
    ];
    final rest = items.skip(5).fold<double>(0, (s, e) => s + e.totalHarga);
    if (rest > 0) parts.add(MapEntry('Lainnya', rest));

    final sections = [
      for (var i = 0; i < parts.length; i++)
        PieChartSectionData(
          value: parts[i].value <= 0 ? 0.0001 : parts[i].value,
          color: palette[i],
          radius: 16,
          showTitle: false,
        ),
    ];

    return Row(
      children: [
        SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 38,
                  sections: sections,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${items.length}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const Text(
                    'layanan',
                    style: TextStyle(fontSize: 10.5, color: AppPalette.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < parts.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette[i],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          parts[i].key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        total > 0
                            ? '${(parts[i].value / total * 100).toStringAsFixed(0)}%'
                            : '0%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _analysisCard(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _shareCard(items, header.totalHarga),
          const Divider(height: 24, color: Color(0xFFF1F2F6)),
          _quickMetrics(items, header),
        ],
      ),
    );
  }

  Widget _metricRow(IconData icon, Color color, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          _iconChip(icon, color: color),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppPalette.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickMetrics(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) {
    final avg = header.totalPesanan > 0
        ? header.totalHarga / header.totalPesanan
        : 0.0;
    final topOrder = items.reduce(
      (a, b) => a.totalPesanan >= b.totalPesanan ? a : b,
    );
    final topRevenue = items.first;
    final share = header.totalHarga > 0
        ? topRevenue.totalHarga / header.totalHarga * 100
        : 0.0;

    return Column(
      children: [
        _metricRow(
          Icons.payments_rounded,
          AppPalette.primary,
          'Rata-rata per pesanan',
          ReportExportBuilder.formatRupiah(avg),
        ),
        const Divider(height: 1, color: Color(0xFFF1F2F6)),
        _metricRow(
          Icons.local_fire_department_rounded,
          const Color(0xFFEA580C),
          'Paling sering dipesan',
          '${topOrder.namaLayanan} (${topOrder.totalPesanan})',
        ),
        const Divider(height: 1, color: Color(0xFFF1F2F6)),
        _metricRow(
          Icons.workspace_premium_rounded,
          _kGreen,
          'Kontributor utama',
          '${topRevenue.namaLayanan} · ${share.toStringAsFixed(0)}%',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_service_summary',
    );
    return Consumer<LaporanProvider>(
      builder: (context, provider, _) {
        final rankedItems = _buildRankedItems(provider.transaksiPerLayanan);
        final header = _buildHeader(provider, rankedItems);

        return AppScaffold(
          backgroundColor: _kBg,
          appBar: _buildAppBar(),
          floatingActionButton: canRead
              ? ReportFilterFab(
                  heroTag: 'layanan_filter_fab',
                  onPressed: _openFilter,
                  active: _filter.filterBerdasarkan != 'Minggu Ini',
                )
              : null,
          body: !canRead
              ? const SafeArea(
                  child: SingleChildScrollView(
                    physics: AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(top: 12),
                    child: ReportAccessPlaceholder(
                      icon: Icons.category_outlined,
                      title: 'Transaksi Per Layanan Terkunci',
                      message:
                          'Akun ini belum punya izin untuk melihat ringkasan transaksi per layanan.',
                      compact: true,
                    ),
                  ),
                )
              : _buildBody(provider, header, rankedItems),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 20,
          color: AppPalette.ink,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'Transaksi Per Layanan',
        style: TextStyle(
          color: AppPalette.ink,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      actions: [
        Consumer<LaporanProvider>(
          builder: (context, provider, _) {
            final items = _buildRankedItems(provider.transaksiPerLayanan);
            final header = _buildHeader(provider, items);

            return IconButton(
              onPressed: _isExporting
                  ? null
                  : () => _showExportSheet(items, header),
              icon: _isExporting
                  ? const ReportExportIconSkeleton()
                  : const Icon(
                      Icons.description_outlined,
                      size: 24,
                      color: AppPalette.primary,
                    ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBody(
    LaporanProvider provider,
    TransaksiPerLayananHeader header,
    List<TransaksiLayananItem> items,
  ) {
    if (provider.isLoading) {
      return const TransaksiPerLayananSkeleton();
    }
    if (provider.errorMessage != null) {
      return _ErrorState(message: provider.errorMessage!, onRetry: _fetchData);
    }

    final totalHarga = header.totalHarga;

    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _fetchData,
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          96 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayananHeroCard(header: header, loading: false, dateLabel: _dateLabel),
            const SizedBox(height: 14),
            LayananSummaryCard(header: header),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 22),
              _sectionHeader(Icons.insights_rounded, 'Analisis'),
              const SizedBox(height: 12),
              _analysisCard(items, header),
            ],
            const SizedBox(height: 22),
            if (items.isEmpty)
              const LayananEmptyState()
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _sectionHeader(
                      Icons.leaderboard_rounded,
                      'Rincian Layanan',
                    ),
                  ),
                  Text(
                    'Urut kontribusi',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < items.length; i++)
                _serviceCard(
                  items[i],
                  i + 1,
                  totalHarga > 0 ? items[i].totalHarga / totalHarga : 0,
                ),
              const SizedBox(height: 4),
              _insightCard(_buildInsightText(items, header)),
              if (provider.isLoadingMore)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Column(
                    children: [
                      ReportLoadMoreTileSkeleton(),
                      ReportLoadMoreTileSkeleton(),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ReportErrorView(message: message, onRetry: onRetry);
  }
}

class _DateTile extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateTile({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Pilih tanggal'
        : DateFormat('d MMMM yyyy', 'id_ID').format(value!);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF0E3DD)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: AppPalette.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF8A7D77),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                      color: Color(0xFF221816),
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Color(0xFF9E908B),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
