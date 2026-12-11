import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/laba&rugi/filter_laporan_labarugi.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/utils/payment_colors.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'widgets/metode_pembayaran_tile.dart';
import 'widgets/pengeluaran_kategori_tile.dart';
import 'widgets/laba_rugi_common.dart';
import 'widgets/laba_rugi_tabs.dart';
import 'widgets/laba_rugi_hero_card.dart';
import 'widgets/laba_rugi_day_card.dart';
import 'widgets/laba_rugi_daily_chart.dart';
import 'widgets/laba_rugi_payment_section.dart';
import 'widgets/laba_rugi_expense_section.dart';
import 'laba_rugi_export_data.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LaporanLabaRugiScreen extends StatefulWidget {
  final String token;

  const LaporanLabaRugiScreen({super.key, required this.token});

  @override
  State<LaporanLabaRugiScreen> createState() => _LaporanLabaRugiScreenState();
}

class _LaporanLabaRugiScreenState extends State<LaporanLabaRugiScreen> {
  static const Color _kPrimary = AppPalette.danger;
  static const Color _kBg = Color(0xFFF6F7FB);

  int _selectedTab = 0;

  late DateTime _startDate;
  late DateTime _endDate;

  LaporanRugiFilter _filter = const LaporanRugiFilter();
  bool _isExporting = false;
  bool _lastCanRead = false;

  @override
  void initState() {
    super.initState();

    final today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    _startDate = today;
    _endDate = today;

    _filter = LaporanRugiFilter(
      filterBerdasarkan: 'Hari Ini',
      startDate: _startDate,
      endDate: _endDate,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_profit_loss',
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
    final provider = context.read<LaporanProvider>();
    await provider.fetchAllLabaRugiData(
      widget.token,
      startDate: labaRugiFmt(_startDate),
      endDate: labaRugiFmt(_endDate),
    );
  }

  Future<void> _openFilter() async {
    final result = await Navigator.of(context).push<LaporanRugiFilter>(
      MaterialPageRoute(
        builder: (_) => LabaRugiFilterSheet(initialFilter: _filter),
      ),
    );

    if (result != null) {
      await _onFilterApply(result);
    }
  }

  Future<void> _onFilterApply(LaporanRugiFilter result) async {
    final now = DateTime.now();
    final tahun = result.tahun ?? now.year;
    final bulan = result.bulan ?? now.month;

    late DateTime start;
    late DateTime end;

    if (result.filterBerdasarkan == 'Hari Ini') {
      start = result.startDate ?? DateTime(now.year, now.month, now.day);
      end = result.endDate ?? start;
    } else if (result.filterBerdasarkan == 'Custom') {
      start = result.startDate ?? DateTime(tahun, bulan, 1);
      end = result.endDate ?? DateTime(tahun, bulan + 1, 0);
    } else if (result.filterBerdasarkan == 'Tahunan') {
      start = DateTime(tahun, 1, 1);
      end = DateTime(tahun, 12, 31);
    } else if (result.filterBerdasarkan == 'Minggu Ini') {
      start = result.startDate ?? now.subtract(const Duration(days: 6));
      end = result.endDate ?? now;
    } else {
      start = DateTime(tahun, bulan, 1);
      end = DateTime(tahun, bulan + 1, 0);
    }

    setState(() {
      _filter = result;
      _startDate = start;
      _endDate = end;
    });

    await _fetchData();
  }

  String get _periodLabel {
    if (_filter.filterBerdasarkan == 'Custom' ||
        _filter.filterBerdasarkan == 'Hari Ini' ||
        _filter.filterBerdasarkan == 'Minggu Ini') {
      return '${DateFormat('dd MMM yyyy', 'id_ID').format(_startDate)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(_endDate)}';
    }
    if (_filter.filterBerdasarkan == 'Tahunan') {
      return 'Tahun ${_startDate.year}';
    }
    return DateFormat('MMMM yyyy', 'id_ID').format(_startDate);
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

  String get _tabLabel => switch (_selectedTab) {
    0 => 'Pendapatan',
    1 => 'Pembayaran',
    _ => 'Pengeluaran',
  };

  Future<void> _showExportSheet(LaporanProvider provider) async {
    final report = provider.profitLossReport;
    if (report == null) {
      CustomToast.show(
        context,
        message: 'Belum ada data laba rugi untuk diunduh',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description: 'Download laporan laba rugi sesuai tab yang sedang aktif.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf(provider);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel(provider);
        },
      ),
    );
  }

  Future<void> _exportPdf(LaporanProvider provider) async {
    if (_isExporting) return;
    final report = provider.profitLossReport;
    if (report == null) return;

    setState(() => _isExporting = true);
    try {
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = labaRugiExportDocument(
        provider,
        report,
        logoBytes,
        tab: _selectedTab,
        tabLabel: _tabLabel,
        exportPeriodLabel: _exportPeriodLabel,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'laporan_laba_rugi_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}_${_tabLabel.toLowerCase()}.pdf',
        shareTitle: 'Laporan Laba & Rugi $_tabLabel',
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

  Future<void> _exportExcel(LaporanProvider provider) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final report = provider.profitLossReport;
      if (report == null) {
        throw Exception('Data laba rugi belum tersedia');
      }
      final document = labaRugiExportDocument(
        provider,
        report,
        null,
        tab: _selectedTab,
        tabLabel: _tabLabel,
        exportPeriodLabel: _exportPeriodLabel,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'laporan_laba_rugi_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}_${_tabLabel.toLowerCase()}.xlsx',
        shareTitle: 'Laporan Laba & Rugi $_periodLabel',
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

  // ---------------------------------------------------------------- tabs

  // ---------------------------------------------------------------- hero

  // ----------------------------------------------------------- tab content
  Widget _buildTabContent(LaporanProvider provider) => switch (_selectedTab) {
    0 => _buildDetailPendapatan(provider),
    1 => LabaRugiPaymentSection(
      report: provider.profitLossReport,
      token: widget.token,
      startDate: _startDate,
      endDate: _endDate,
    ),
    _ => LabaRugiExpenseSection(
      report: provider.profitLossReport,
      token: widget.token,
      startDate: _startDate,
      endDate: _endDate,
    ),
  };

  Widget _buildDetailPendapatan(LaporanProvider provider) {
    final report = provider.profitLossReport;
    if (report == null || report.detailHarian.isEmpty) {
      return const LabaRugiEmptyCard(
        title: 'Belum ada pendapatan',
        message: 'Belum ada pemasukan pada periode ini. Coba ubah periode.',
      );
    }
    final rows = report.detailHarian
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Column(
      children: [
        for (final row in rows) LabaRugiDayCard(row: row, token: widget.token),
      ],
    );
  }

  // ----------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_profit_loss',
    );
    return Consumer<LaporanProvider>(
      builder: (context, provider, _) {
        final report = provider.profitLossReport;
        return AppScaffold(
          backgroundColor: _kBg,
          appBar: AppBar(
            backgroundColor: _kBg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppPalette.ink,
                size: 20,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Laporan Laba & Rugi',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 16,
                fontWeight: AppFont.w800,
              ),
            ),
            actions: [
              IconButton(
                onPressed: _isExporting
                    ? null
                    : () => _showExportSheet(provider),
                icon: _isExporting
                    ? const ReportExportIconSkeleton()
                    : const Icon(
                        Icons.description_outlined,
                        size: 24,
                        color: AppPalette.primary,
                      ),
              ),
            ],
          ),
          floatingActionButton: canRead
              ? ReportFilterFab(
                  heroTag: 'laba_rugi_filter_fab',
                  onPressed: _openFilter,
                  active: _filter.hasActiveFilter,
                )
              : null,
          body: !canRead
              ? const SafeArea(
                  child: SingleChildScrollView(
                    physics: AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(top: 12),
                    child: ReportAccessPlaceholder(
                      icon: Icons.query_stats_outlined,
                      title: 'Laporan Laba & Rugi Terkunci',
                      message:
                          'Akun ini belum punya izin untuk melihat data laba rugi.',
                      compact: true,
                    ),
                  ),
                )
              : _buildBody(provider, report),
        );
      },
    );
  }

  Widget _buildBody(LaporanProvider provider, ProfitLossReport? report) {
    if (provider.isLoading) return _buildLoading();
    if (provider.errorMessage != null) {
      return ReportErrorView(
        message: provider.errorMessage!,
        onRetry: _fetchData,
        color: _kPrimary,
      );
    }
    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _fetchData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabaRugiHeroCard(report: report, periodLabel: _periodLabel),
            if (report != null && report.detailHarian.isNotEmpty) ...[
              const SizedBox(height: 14),
              LabaRugiDailyChart(
                rows: report.detailHarian
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList(),
              ),
            ] else
              const SizedBox(height: 6),
            const SizedBox(height: 14),
            labaRugiSectionHeader(
              Icons.bar_chart_rounded,
              'Ringkasan Laba & Rugi',
            ),
            const SizedBox(height: 12),
            LabaRugiTabs(
              selected: _selectedTab,
              onChanged: (i) => setState(() => _selectedTab = i),
            ),
            const SizedBox(height: 14),
            _buildTabContent(provider),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(children: [box(200), box(64), box(48), box(110), box(110)]),
    );
  }
}
