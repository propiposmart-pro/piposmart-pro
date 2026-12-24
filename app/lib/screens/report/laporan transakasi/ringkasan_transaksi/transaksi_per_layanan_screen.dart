import 'package:fl_chart/fl_chart.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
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
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

part 'widgets/transaksi_per_layanan_ui.dart';
part 'widgets/transaksi_per_layanan_export.dart';

class TransaksiPerLayananScreen extends StatefulWidget {
  const TransaksiPerLayananScreen({super.key});

  @override
  State<TransaksiPerLayananScreen> createState() =>
      _TransaksiPerLayananScreenState();
}

class _TransaksiPerLayananScreenState extends State<TransaksiPerLayananScreen> {
  String _statusMode = 'include';

  TransaksiFilter _filter = TransaksiFilter(
    filterBerdasarkan: 'Hari Ini',
    startDate: DateTime.now(),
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
    _startDate = DateTime.now();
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
      statusOrder: _statusMode,
    );
  }

  static const _statusOptions = <String, String>{
    'include': 'Semua Include Batal',
    'exclude': 'Semua Exclude Batal',
    'batal': 'Batal',
  };

  Future<void> _openStatusFilter() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Pilih Filter Status Transaksi',
          style: TextStyle(fontSize: 15, fontWeight: AppFont.w700),
        ),
        children: [
          for (final entry in _statusOptions.entries)
            RadioListTile<String>(
              value: entry.key,
              groupValue: _statusMode,
              activeColor: AppPalette.primary,
              title: Text(entry.value, style: const TextStyle(fontSize: 14)),
              onChanged: (v) => Navigator.pop(ctx, v),
            ),
        ],
      ),
    );
    if (picked == null || picked == _statusMode || !mounted) return;
    setState(() => _statusMode = picked);
    await _applyFilter(_filter);
  }

  Widget _statusRowCard() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _openStatusFilter,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F1B2A4A),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _statusOptions[_statusMode] ?? '',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w600,
                    color: AppPalette.ink,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppPalette.muted),
            ],
          ),
        ),
      ),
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
    } else if (filter.filterBerdasarkan == 'Hari Ini') {
      start = DateTime.now();
      end = DateTime.now();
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
        statusOrder: _statusMode,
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
      case 'Hari Ini':
        return 'Hari Ini';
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

      if (unit.contains('koin') || unit.contains('coin')) {
        totalKoin += value;
      } else if (unit.contains('kg')) {
        totalKg += value;
      } else if (unit.contains('pc')) {
        totalPcs += value;
      } else if (unit.contains('m') && !unit.contains('km')) {
        totalM += value;
      }
    }

    return {
      'kg': totalKg,
      'pcs': double.parse(totalPcs.toStringAsFixed(0)),
      'm': totalM,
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
          appBar: _buildAppBar(canRead),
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
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: KeyedSubtree(
                    key: ValueKey(
                      provider.isLoading
                          ? 'loading'
                          : provider.errorMessage != null
                          ? 'error'
                          : 'data',
                    ),
                    child: _buildBody(provider, header, rankedItems),
                  ),
                ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool canRead) {
    return AppBar(
      backgroundColor: _kBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'Transaksi Per Layanan',
        style: TextStyle(
          color: AppPalette.ink,
          fontSize: 16,
          fontWeight: AppFont.w800,
        ),
      ),
      actions: [
        if (canRead)
          ReportFilterAction(
            onPressed: _openFilter,
            active: _filter.filterBerdasarkan != 'Hari Ini',
          ),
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
            LayananHeroCard(
              header: header,
              loading: false,
              dateLabel: _dateLabel,
            ),
            const SizedBox(height: 14),
            LayananSummaryCard(header: header),
            const SizedBox(height: 14),
            _statusRowCard(),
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
