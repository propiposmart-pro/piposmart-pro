import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_skeleton.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/core/utils/payment_icon_helper.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'widgets/pendapatan_hero_card.dart';
import 'widgets/pendapatan_common.dart';
import 'widgets/pendapatan_day_tile.dart';
import 'widgets/pendapatan_breakdown_item.dart';
import 'widgets/pendapatan_filter_sheet.dart';
import 'widgets/pendapatan_filter.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LaporanPendapatanScreen extends StatefulWidget {
  const LaporanPendapatanScreen({super.key});

  @override
  State<LaporanPendapatanScreen> createState() =>
      _LaporanPendapatanScreenState();
}

class _LaporanPendapatanScreenState extends State<LaporanPendapatanScreen> {
  static const Color kPrimary = AppPalette.primary; // Piposmart Pro Orange
  static const Color kBg = Color(0xFFF6F7FB);

  PendapatanFilter _activeFilter = PendapatanFilter(
    filterBerdasarkan: 'Hari Ini',
    startDate: DateTime.now(),
    endDate: DateTime.now(),
  );
  DateTime _selectedMonth = DateTime.now().subtract(const Duration(days: 6));
  final ScrollController _scrollController = ScrollController();
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.extentAfter < 240) {
        context.read<LaporanProvider>().loadMoreIncomeReport();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthProvider>().canReadReportAction('read_pendapatan')) {
        _fetchData();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String get _startDate {
    if (_activeFilter.filterBerdasarkan == 'Hari Ini') {
      return DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
    if (_activeFilter.filterBerdasarkan == 'Minggu Ini') {
      return DateFormat(
        'yyyy-MM-dd',
      ).format(DateTime.now().subtract(const Duration(days: 6)));
    }
    if (_activeFilter.filterBerdasarkan == 'Custom' &&
        _activeFilter.startDate != null) {
      return DateFormat('yyyy-MM-dd').format(_activeFilter.startDate!);
    }
    if (_activeFilter.filterBerdasarkan == 'Tahunan' &&
        _activeFilter.tahun != null) {
      return DateFormat(
        'yyyy-MM-dd',
      ).format(DateTime(_activeFilter.tahun!, 1, 1));
    }
    return DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime(_selectedMonth.year, _selectedMonth.month, 1));
  }

  String get _endDate {
    if (_activeFilter.filterBerdasarkan == 'Hari Ini') {
      return DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
    if (_activeFilter.filterBerdasarkan == 'Minggu Ini') {
      return DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
    if (_activeFilter.filterBerdasarkan == 'Custom' &&
        _activeFilter.endDate != null) {
      return DateFormat('yyyy-MM-dd').format(_activeFilter.endDate!);
    }
    if (_activeFilter.filterBerdasarkan == 'Tahunan' &&
        _activeFilter.tahun != null) {
      return DateFormat(
        'yyyy-MM-dd',
      ).format(DateTime(_activeFilter.tahun!, 12, 31));
    }
    return DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0));
  }

  bool get _isFilterActive =>
      _activeFilter.metodePembayaran != null ||
      _activeFilter.filterBerdasarkan != 'Hari Ini';

  String get _periodLabel {
    switch (_activeFilter.filterBerdasarkan) {
      case 'Hari Ini':
        return DateFormat('d MMM yyyy', 'id_ID').format(DateTime.now());
      case 'Minggu Ini':
        final fmt = DateFormat('d MMM', 'id_ID');
        final start = DateTime.now().subtract(const Duration(days: 6));
        final end = DateTime.now();
        return '${fmt.format(start)} s/d ${DateFormat('d MMM yyyy', 'id_ID').format(end)}';
      case 'Tahunan':
        final tahun = _activeFilter.tahun ?? _selectedMonth.year;
        return 'Tahun $tahun';
      case 'Custom':
        if (_activeFilter.startDate != null && _activeFilter.endDate != null) {
          final fmt = DateFormat('dd MMM yyyy', 'id_ID');
          return '${fmt.format(_activeFilter.startDate!)} s/d ${fmt.format(_activeFilter.endDate!)}';
        }
        return 'Custom';
      default:
        return DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth);
    }
  }

  String get _exportPeriodLabel {
    switch (_activeFilter.filterBerdasarkan) {
      case 'Hari Ini':
        return 'Hari Ini';
      case 'Minggu Ini':
        return 'Minggu Ini';
      case 'Tahunan':
        return 'Tahun ${_activeFilter.tahun ?? _selectedMonth.year}';
      case 'Custom':
        return 'Custom';
      default:
        return DateFormat('MMMM yyyy', 'id_ID').format(_selectedMonth);
    }
  }

  Future<void> _fetchData() async {
    final token = context.read<AuthProvider>().token ?? '';
    await context.read<LaporanProvider>().fetchIncomeReport(
      token,
      startDate: _startDate,
      endDate: _endDate,
      metodePembayaran: _activeFilter.metodePembayaran,
    );
  }

  Future<void> _showFilter() async {
    final result = await Navigator.push<PendapatanFilter>(
      context,
      MaterialPageRoute(
        builder: (_) => PendapatanFilterSheet(initialFilter: _activeFilter),
      ),
    );

    if (result != null) {
      setState(() {
        _activeFilter = result;
        if (result.filterBerdasarkan == 'Bulanan' &&
            result.bulan != null &&
            result.tahun != null) {
          _selectedMonth = DateTime(result.tahun!, result.bulan!);
        } else if (result.filterBerdasarkan == 'Tahunan' &&
            result.tahun != null) {
          _selectedMonth = DateTime(result.tahun!, 1);
        }
      });
      _fetchData();
    }
  }

  Future<void> _showExportSheet() async {
    final provider = context.read<LaporanProvider>();
    if (provider.incomeReport.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data pendapatan untuk diunduh',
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
            'Download laporan pendapatan dengan branding Piposmart Pro.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportIncomePdf();
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportIncomeExcel();
        },
      ),
    );
  }

  ReportPdfDocument _buildExportDocument(
    LaporanProvider provider,
    Uint8List? logoBytes,
  ) {
    return ReportPdfDocument(
      title: 'Laporan Pendapatan',
      subtitle:
          'Ringkasan uang masuk berdasarkan periode dan metode pembayaran yang sedang aktif.',
      periodLabel: _exportPeriodLabel,
      rangeLabel: ReportExportBuilder.formatDateRange(_startDate, _endDate),
      filterLabel: _activeFilter.metodePembayaran?.trim().isNotEmpty == true
          ? _activeFilter.metodePembayaran!
          : 'Semua Metode',
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: ReportExportBuilder.formatRupiah(provider.totalIncome),
      primaryCaption: 'Total pendapatan periode ini',
      metrics: [
        ReportPdfMetric(
          title: 'Hari Dengan Data',
          value: '${provider.incomeTotalDays} hari',
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Rata-rata Harian',
          value: ReportExportBuilder.formatRupiah(
            provider.incomeTotalDays == 0
                ? 0
                : provider.totalIncome / provider.incomeTotalDays,
          ),
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
        ReportPdfMetric(
          title: 'Mode Laporan',
          value: _activeFilter.metodePembayaran?.trim().isNotEmpty == true
              ? _activeFilter.metodePembayaran!
              : 'Semua Metode',
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Detail Uang Masuk',
          subtitle:
              'Breakdown harian dan metode pembayaran yang tampil di aplikasi.',
          headers: const [
            'Tanggal',
            'Metode Pembayaran',
            'Nominal Metode',
            'Total Harian',
          ],
          rows: provider.incomeReport.expand((report) {
            final formattedDate = pendapatanDayLabel(report.tanggal);
            if (report.breakdown.isEmpty) {
              return [
                [
                  ReportExportBuilder.formatTableDate(formattedDate),
                  '-',
                  ReportExportBuilder.formatRupiah(0),
                  ReportExportBuilder.formatRupiah(report.totalHarian),
                ],
              ];
            }
            return report.breakdown.map(
              (item) => [
                ReportExportBuilder.formatTableDate(formattedDate),
                item.nama,
                ReportExportBuilder.formatRupiah(item.nominal),
                ReportExportBuilder.formatRupiah(report.totalHarian),
              ],
            );
          }).toList(),
        ),
      ],
      logoBytes: logoBytes,
    );
  }

  Future<void> _exportIncomePdf() async {
    if (_isExporting) return;
    final provider = context.read<LaporanProvider>();

    setState(() => _isExporting = true);

    try {
      await _loadAllIncomePages(provider);
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(provider, logoBytes);

      if (!mounted) return;

      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'laporan_pendapatan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.pdf',
        shareTitle: 'Laporan Pendapatan $_periodLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _exportIncomeExcel() async {
    if (_isExporting) return;
    final provider = context.read<LaporanProvider>();
    setState(() => _isExporting = true);
    try {
      await _loadAllIncomePages(provider);
      final document = _buildExportDocument(provider, null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'laporan_pendapatan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.xlsx',
        shareTitle: 'Laporan Pendapatan $_periodLabel',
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

  Future<void> _loadAllIncomePages(LaporanProvider provider) async {
    await provider.completeExportPages('pendapatan');
  }

  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_pendapatan',
    );
    final provider = context.watch<LaporanProvider>();
    final incomeReport = provider.incomeReport;

    return AppScaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppPalette.ink,
            size: 22,
          ),
        ),
        title: const Text(
          'Laporan Pendapatan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isExporting ? null : _showExportSheet,
            icon: _isExporting
                ? const ReportExportIconSkeleton()
                : const Icon(
                    Icons.description_outlined,
                    color: AppPalette.primary,
                  ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: canRead
          ? FloatingActionButton(
              heroTag: 'pendapatan_filter_fab',
              onPressed: _showFilter,
              backgroundColor: AppPalette.primary,
              foregroundColor: Colors.white,
              child: Badge(
                isLabelVisible: _isFilterActive,
                backgroundColor: Colors.white,
                smallSize: 9,
                child: const Icon(Icons.tune_rounded),
              ),
            )
          : null,
      body: !canRead
          ? const SafeArea(
              child: SingleChildScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(top: 12),
                child: ReportAccessPlaceholder(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Laporan Pendapatan Terkunci',
                  message:
                      'Akun ini belum punya izin untuk melihat data pendapatan.',
                  compact: true,
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchData,
              color: kPrimary,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PendapatanHeroCard(
                            total: provider.totalIncome,
                            periodLabel: _periodLabel,
                            dayCount: incomeReport.length,
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Detail Uang Masuk',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: AppFont.w800,
                              color: AppPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),

                  if (provider.isLoading && incomeReport.isEmpty)
                    const SliverFillRemaining(
                      child: LaporanPendapatanSkeleton(),
                    )
                  else if (!provider.isLoading && incomeReport.isEmpty)
                    const SliverFillRemaining(
                      child: Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: EmptyStateWidget.laporan(
                          icon: Icons.trending_up_rounded,
                          title: 'Belum ada data pendapatan',
                          message: 'Coba ubah periode atau filter',
                          imageWidth: 170,
                        ),
                      ),
                    )
                  else ...[
                    // "No Data Today" Notice
                    SliverToBoxAdapter(
                      child: Builder(
                        builder: (context) {
                          final todayStr = DateFormat(
                            'yyyy-MM-dd',
                          ).format(DateTime.now());
                          final bool isTodayMissing = !incomeReport.any(
                            (item) => item.tanggal.startsWith(todayStr),
                          );

                          if (!isTodayMissing) return const SizedBox.shrink();

                          return Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0F1B2A4A),
                                    blurRadius: 18,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: kPrimary.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.info_outline_rounded,
                                      size: 14,
                                      color: kPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Belum ada pendapatan hari ini',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: AppFont.w800,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        Text(
                                          'Data akan muncul setelah pembayaran tercatat pada periode ini.',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: AppFont.w600,
                                            color: Colors.black.withValues(
                                              alpha: 0.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final report = incomeReport[index];
                          return PendapatanDayTile(report);
                        }, childCount: incomeReport.length),
                      ),
                    ),
                    if (provider.isLoadingMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 32),
                          child: Column(
                            children: [
                              ReportLoadMoreTileSkeleton(),
                              ReportLoadMoreTileSkeleton(),
                            ],
                          ),
                        ),
                      )
                    else
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                ],
              ),
            ),
    );
  }
}
