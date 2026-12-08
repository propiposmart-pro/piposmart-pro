import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'dart:async';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'widgets/piutang_card.dart';
import 'widgets/piutang_filter_page.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LaporanPiutangScreen extends StatefulWidget {
  final String token;

  const LaporanPiutangScreen({super.key, required this.token});

  @override
  State<LaporanPiutangScreen> createState() => _LaporanPiutangScreenState();
}

class _LaporanPiutangScreenState extends State<LaporanPiutangScreen> {
  final DateTime _startDate = DateTime.now().subtract(const Duration(days: 6));
  final DateTime _endDate = DateTime.now();
  PiutangTab _activeTab = PiutangTab.jatuhTempo;
  late PiutangFilter _activeFilter = PiutangFilter(
    filterBerdasarkan: 'Minggu Ini',
    tanggalMulai: DateTime.now().subtract(const Duration(days: 6)),
    tanggalSelesai: DateTime.now(),
  );
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  final ScrollController _scrollController = ScrollController();
  bool _isExporting = false;
  bool _lastCanRead = false;
  bool _isSwitchingTab = false;
  Map<String, String> _genderByName = const {};
  final Map<PiutangTab, List<PiutangReport>> _tabCache = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.extentAfter < 240) {
        context.read<LaporanProvider>().loadMorePiutang();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_debt',
    );

    if (canRead && !_lastCanRead) {
      _lastCanRead = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _fetchData();
          _loadGenders();
        }
      });
    } else if (!canRead) {
      _lastCanRead = false;
    }
  }

  Future<void> _loadGenders() async {
    try {
      final list = await context
          .read<LaporanProvider>()
          .fetchAllCustomerDetails(
            widget.token,
            startDate: '2000-01-01',
            endDate: _toDateStr(DateTime.now()),
            activityStatus: 'active',
          );
      if (!mounted) return;
      setState(() {
        _genderByName = {
          for (final c in list) c.nama.trim().toLowerCase(): c.jenisKelamin,
        };
      });
    } catch (_) {
      // Avatar kembali ke inisial bila gender tidak tersedia.
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _toDateStr(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Provider menolak request baru selagi sibuk, jadi coba lagi nanti.
      if (context.read<LaporanProvider>().isFetching) {
        _scheduleSearch();
        return;
      }
      _fetchData();
    });
  }

  Future<void> _fetchData({bool switchingTab = false}) async {
    final provider = context.read<LaporanProvider>();

    final startDate = _activeFilter.tanggalMulai != null
        ? _toDateStr(_activeFilter.tanggalMulai!)
        : _toDateStr(_startDate);
    final endDate = _activeFilter.tanggalSelesai != null
        ? _toDateStr(_activeFilter.tanggalSelesai!)
        : _toDateStr(_endDate);

    await provider.fetchPiutangReport(
      widget.token,
      startDate: startDate,
      endDate: endDate,
      search:
          _activeFilter.namaPelanggan ??
          (_searchController.text.trim().isEmpty
              ? null
              : _searchController.text.trim()),
      status: _activeTab == PiutangTab.jatuhTempo
          ? 'jatuh_tempo'
          : 'belum_jatuh_tempo',
      showInitialLoading: !switchingTab,
    );

    if (!mounted) return;
    if (provider.errorMessage == null) {
      _tabCache[_activeTab] = List<PiutangReport>.from(provider.piutangReport);
    }
    if (switchingTab) {
      setState(() => _isSwitchingTab = false);
    }
  }

  Future<void> _changeTab(PiutangTab tab) async {
    if (tab == _activeTab || _isSwitchingTab) return;
    setState(() {
      _activeTab = tab;
      _isSwitchingTab = true;
    });
    await _fetchData(switchingTab: true);
  }

  bool _isJatuhTempo(PiutangReport e) => e.isJatuhTempo;

  double _totalJatuhTempo(List<PiutangReport> items) =>
      items.where(_isJatuhTempo).fold(0.0, (s, e) => s + e.sisaPiutang);

  double _totalBelumJatuhTempo(List<PiutangReport> items) => items
      .where((e) => !_isJatuhTempo(e))
      .fold(0.0, (s, e) => s + e.sisaPiutang);

  // ✅ FIX 1: Hitung pelanggan UNIK, bukan jumlah transaksi
  int _jumlahJatuhTempo(List<PiutangReport> items) => items
      .where(_isJatuhTempo)
      .map((e) => e.namaPelanggan.trim())
      .toSet()
      .length;

  int _jumlahBelumJatuhTempo(List<PiutangReport> items) => items
      .where((e) => !_isJatuhTempo(e))
      .map((e) => e.namaPelanggan.trim())
      .toSet()
      .length;

  List<PiutangReport> _filteredItems(List<PiutangReport> items) {
    return items.where((item) {
      final matchTab = _activeTab == PiutangTab.jatuhTempo
          ? _isJatuhTempo(item)
          : !_isJatuhTempo(item);
      final matchPelanggan =
          _activeFilter.namaPelanggan == null ||
          item.namaPelanggan.trim() == _activeFilter.namaPelanggan;
      final hasSisa = item.sisaPiutang > 0;
      return matchTab && matchPelanggan && hasSisa;
    }).toList();
  }

  // ✅ FIX 2: Method khusus untuk summary card (tidak filter by tab)
  List<PiutangReport> _filteredForSummary(List<PiutangReport> items) {
    return items.where((item) {
      final matchPelanggan =
          _activeFilter.namaPelanggan == null ||
          item.namaPelanggan.trim() == _activeFilter.namaPelanggan;
      final hasSisa = item.sisaPiutang > 0;
      return matchPelanggan && hasSisa;
    }).toList();
  }

  List<String> _pelangganList(List<PiutangReport> items) =>
      items.map((e) => e.namaPelanggan.trim()).toSet().toList();

  bool get _hasActiveFilter =>
      _activeFilter.namaPelanggan != null ||
      _activeFilter.filterBerdasarkan != 'Minggu Ini';

  Future<void> _openFilterPage(List<PiutangReport> allItems) async {
    final result = await Navigator.of(context).push<PiutangFilterResult>(
      MaterialPageRoute(
        builder: (_) => PiutangFilterPage(
          initialFilter: _activeFilter,
          initialTab: _activeTab,
          pelangganList: _pelangganList(allItems),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _activeFilter = result.filter;
      _activeTab = result.tab;
      _tabCache.clear();
    });
    _fetchData();
  }

  Future<void> _showExportSheet(List<PiutangReport> items) async {
    if (items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data piutang untuk diunduh',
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
            'Download laporan piutang pelanggan dengan branding Piposmart Pro.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf(items);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel(items);
        },
      ),
    );
  }

  Future<List<PiutangReport>> _allVisiblePiutangForExport() async {
    final provider = context.read<LaporanProvider>();
    await provider.completeExportPages('piutang');
    return _filteredItems(provider.piutangReport);
  }

  ReportPdfDocument _buildExportDocument(
    List<PiutangReport> items,
    Uint8List? logoBytes,
  ) {
    final totalPiutang = items.fold<double>(
      0,
      (sum, item) => sum + item.sisaPiutang,
    );

    ReportPdfTable buildTable(List<PiutangReport> rows) {
      return ReportPdfTable(
        title: 'Detail Piutang Pelanggan',
        subtitle: 'Status piutang pelanggan pada periode aktif.',
        headers: const [
          'Pelanggan',
          'Nota',
          'Piutang',
          'Masuk',
          'Estimasi',
          'Sisa Piutang',
        ],
        rows: rows
            .map(
              (item) => [
                ReportExportBuilder.sanitizeText(
                  item.namaPelanggan,
                  fallback: 'Tanpa Nama',
                ),
                item.nomorNota,
                _isJatuhTempo(item) ? 'Tempo' : 'Aktif',
                ReportExportBuilder.formatTableDate(item.tanggalMasuk),
                ReportExportBuilder.formatTableDate(item.tanggalEstimasi),
                ReportExportBuilder.formatRupiah(item.sisaPiutang),
              ],
            )
            .toList(),
      );
    }

    return ReportPdfDocument(
      title: 'Laporan Piutang Pelanggan',
      subtitle:
          'Ringkasan sisa tagihan pelanggan berdasarkan periode, mencakup piutang jatuh tempo dan belum jatuh tempo.',
      periodLabel: _activeFilter.filterBerdasarkan,
      rangeLabel: ReportExportBuilder.formatDateRange(
        _activeFilter.tanggalMulai ?? _startDate,
        _activeFilter.tanggalSelesai ?? _endDate,
      ),
      filterLabel: _activeFilter.namaPelanggan ?? 'Semua Status Piutang',
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: ReportExportBuilder.formatRupiah(totalPiutang),
      primaryCaption: 'Total sisa piutang semua status',
      metrics: [
        ReportPdfMetric(
          title: 'Jumlah Pelanggan',
          value:
              '${items.map((e) => e.namaPelanggan.trim()).toSet().length} pelanggan',
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Jumlah Transaksi',
          value: '${items.length} transaksi',
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
        ReportPdfMetric(
          title: 'Jatuh Tempo',
          value: ReportExportBuilder.formatRupiah(_totalJatuhTempo(items)),
          background: PdfColor.fromHex('#FFF7ED'),
          accent: PdfColor.fromHex('#F97316'),
        ),
        ReportPdfMetric(
          title: 'Belum Jatuh Tempo',
          value: ReportExportBuilder.formatRupiah(_totalBelumJatuhTempo(items)),
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
      ],
      tables: [buildTable(items)],
      logoBytes: logoBytes,
    );
  }

  Future<void> _exportPdf(List<PiutangReport> items) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      items = await _allVisiblePiutangForExport();
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(items, logoBytes);
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'laporan_piutang_${ReportExportBuilder.formatFileDate(_activeFilter.tanggalMulai ?? _startDate)}_sd_${ReportExportBuilder.formatFileDate(_activeFilter.tanggalSelesai ?? _endDate)}.pdf',
        shareTitle: 'Laporan Piutang Pelanggan',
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

  Future<void> _exportExcel(List<PiutangReport> items) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      items = await _allVisiblePiutangForExport();
      final document = _buildExportDocument(items, null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'laporan_piutang_${ReportExportBuilder.formatFileDate(_activeFilter.tanggalMulai ?? _startDate)}_sd_${ReportExportBuilder.formatFileDate(_activeFilter.tanggalSelesai ?? _endDate)}.xlsx',
        shareTitle: 'Laporan Piutang Pelanggan',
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

  static final NumberFormat _rp = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static const Color _bg = Color(0xFFF6F7FB);
  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ];

  String get _periodLabel {
    final f = DateFormat('dd-MM-yy');
    return '${f.format(_activeFilter.tanggalMulai ?? _startDate)} sampai '
        '${f.format(_activeFilter.tanggalSelesai ?? _endDate)}';
  }

  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_debt',
    );
    return AppScaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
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
          'Laporan Piutang Pelanggan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          Consumer<LaporanProvider>(
            builder: (context, provider, _) {
              final items = _filteredForSummary(provider.piutangReport);
              return IconButton(
                onPressed: _isExporting ? null : () => _showExportSheet(items),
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
      ),
      floatingActionButton: canRead
          ? ReportFilterFab(
              heroTag: 'piutang_filter_fab',
              onPressed: () => _openFilterPage(
                context.read<LaporanProvider>().piutangReport,
              ),
              active: _hasActiveFilter,
            )
          : null,
      body: !canRead
          ? const SafeArea(
              child: SingleChildScrollView(
                physics: AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(top: 12),
                child: ReportAccessPlaceholder(
                  icon: Icons.person_search_outlined,
                  title: 'Laporan Piutang Terkunci',
                  message:
                      'Akun ini belum punya izin untuk melihat data piutang pelanggan.',
                  compact: true,
                ),
              ),
            )
          : Consumer<LaporanProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) return _buildLoading();
                if (provider.errorMessage != null) {
                  return ReportErrorView(
                    message: provider.errorMessage!,
                    onRetry: _fetchData,
                  );
                }
                final allItems = _isSwitchingTab
                    ? (_tabCache[_activeTab] ?? const <PiutangReport>[])
                    : provider.piutangReport;
                final summary = provider.piutangSummary;
                final summaryItems = _filteredForSummary(allItems);
                final items = _filteredItems(allItems);

                final tempoTotal =
                    summary?.totalJatuhTempo ?? _totalJatuhTempo(summaryItems);
                final belumTotal =
                    summary?.totalBelumJatuhTempo ??
                    _totalBelumJatuhTempo(summaryItems);
                final tempoCount =
                    summary?.countJatuhTempo ?? _jumlahJatuhTempo(summaryItems);
                final belumCount =
                    summary?.countBelumJatuhTempo ??
                    _jumlahBelumJatuhTempo(summaryItems);

                return RefreshIndicator(
                  color: AppPalette.primary,
                  onRefresh: _fetchData,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _hero(
                                tempoTotal,
                                belumTotal,
                                tempoCount + belumCount,
                              ),
                              const SizedBox(height: 12),
                              _periodBar(),
                              const SizedBox(height: 14),
                              _rincian(
                                tempoTotal,
                                belumTotal,
                                tempoCount,
                                belumCount,
                              ),
                              const SizedBox(height: 20),
                              _sectionTitle(),
                              const SizedBox(height: 12),
                              _searchField(),
                              const SizedBox(height: 12),
                              _tabs(tempoCount, belumCount),
                              if (_activeFilter.namaPelanggan != null) ...[
                                const SizedBox(height: 10),
                                _customerChip(_activeFilter.namaPelanggan!),
                              ],
                              const SizedBox(height: 14),
                            ],
                          ),
                        ),
                      ),
                      if (_isSwitchingTab && items.isEmpty)
                        const ReportTransactionSliverSkeleton(
                          itemCount: 3,
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 96),
                        )
                      else if (items.isEmpty)
                        SliverToBoxAdapter(child: _buildEmpty())
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, i) => PiutangCard(
                                item: items[i],
                                gender:
                                    _genderByName[items[i].namaPelanggan
                                        .trim()
                                        .toLowerCase()],
                              ),
                              childCount: items.length,
                            ),
                          ),
                        ),
                      if (provider.isLoadingMore)
                        const SliverToBoxAdapter(
                          child: ReportLoadMoreTileSkeleton(),
                        ),
                    ],
                  ),
                );
              },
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
    return CustomScrollView(
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate([box(44), box(200), box(210)]),
          ),
        ),
        const ReportTransactionSliverSkeleton(
          itemCount: 2,
          padding: EdgeInsets.fromLTRB(16, 0, 16, 42),
        ),
      ],
    );
  }

  Widget _periodBar() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: _shadow,
    ),
    child: Row(
      children: [
        const Icon(
          Icons.calendar_month_rounded,
          size: 18,
          color: AppPalette.primary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'Periode : ',
                  style: TextStyle(color: AppPalette.muted),
                ),
                TextSpan(
                  text: _periodLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppPalette.ink,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 12.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );

  Widget _hero(double tempo, double belum, int pelanggan) {
    final total = tempo + belum;
    final tempoFlex = total <= 0 ? 1 : (tempo / total * 1000).round();
    final belumFlex = total <= 0 ? 1 : 1000 - tempoFlex;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.primaryDeep, AppPalette.primary],
        ),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Total Piutang Pelanggan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$pelanggan Pelanggan',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: total),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _rp.format(v),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.update_rounded, size: 13, color: Colors.white70),
              const SizedBox(width: 5),
              Text(
                'Data diperbarui hari ini',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  Expanded(
                    flex: tempoFlex,
                    child: Container(color: Colors.white),
                  ),
                  Expanded(
                    flex: belumFlex,
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _legend('Jatuh Tempo', tempo, Colors.white),
              const SizedBox(width: 16),
              _legend(
                'Belum Jatuh Tempo',
                belum,
                Colors.white.withValues(alpha: 0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(String label, double value, Color dot) => Expanded(
    child: Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 10.5,
                ),
              ),
              Text(
                _rp.format(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _rincian(double tempo, double belum, int tempoCount, int belumCount) {
    final total = tempo + belum;
    final pTempo = total <= 0 ? 0.0 : tempo / total;
    final pBelum = total <= 0 ? 0.0 : belum / total;
    const orange = Color(0xFFFF8A1F);

    Widget ring(double p, Color c, String label, int n) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: _shadow,
        ),
        child: Column(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: p),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CustomPaint(
                  painter: _RingPainter(v, c),
                  child: Center(
                    child: Text(
                      '${(v * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppPalette.ink,
              ),
            ),
            Text(
              '$n pelanggan',
              style: const TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
          ],
        ),
      ),
    );

    Widget tile(String label, String value, IconData icon, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: _shadow,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: c),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppPalette.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.ink,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.pie_chart_rounded,
                size: 16,
                color: AppPalette.primary,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Rincian',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppPalette.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            ring(pTempo, AppPalette.danger, 'Jatuh Tempo', tempoCount),
            const SizedBox(width: 12),
            ring(pBelum, orange, 'Belum Jatuh Tempo', belumCount),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            tile(
              'Jatuh Tempo',
              _rp.format(tempo),
              Icons.warning_amber_rounded,
              AppPalette.danger,
            ),
            const SizedBox(width: 12),
            tile(
              'Belum Jatuh Tempo',
              _rp.format(belum),
              Icons.schedule_rounded,
              orange,
            ),
          ],
        ),
      ],
    );
  }

  Widget _sectionTitle() => const Row(
    children: [
      Expanded(
        child: Text(
          'Piutang Terbaru',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppPalette.ink,
          ),
        ),
      ),
    ],
  );

  Widget _searchField() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: _shadow,
    ),
    child: TextField(
      controller: _searchController,
      onChanged: (_) {
        setState(() => _tabCache.clear());
        _scheduleSearch();
      },
      decoration: InputDecoration(
        hintText: 'Cari nama pelanggan',
        hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
        prefixIcon: const Icon(Icons.search_rounded, color: AppPalette.muted),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    ),
  );

  Widget _tabs(int tempoCount, int belumCount) {
    Widget tab(PiutangTab t, String label, int n) {
      final on = _activeTab == t;
      return Expanded(
        child: GestureDetector(
          onTap: () => _changeTab(t),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: on ? AppPalette.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              '$label ($n)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: on ? Colors.white : AppPalette.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          tab(PiutangTab.jatuhTempo, 'Jatuh Tempo', tempoCount),
          tab(PiutangTab.belumJatuhTempo, 'Belum Jatuh Tempo', belumCount),
        ],
      ),
    );
  }

  Widget _customerChip(String name) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.person_rounded, size: 14, color: AppPalette.primary),
          const SizedBox(width: 6),
          Text(
            name,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () {
              setState(() {
                _activeFilter = PiutangFilter(
                  filterBerdasarkan: _activeFilter.filterBerdasarkan,
                  tanggalMulai: _activeFilter.tanggalMulai,
                  tanggalSelesai: _activeFilter.tanggalSelesai,
                );
                _tabCache.clear();
              });
              _fetchData();
            },
            child: const Icon(
              Icons.close_rounded,
              size: 16,
              color: AppPalette.primary,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmpty() => const Padding(
    padding: EdgeInsets.only(top: 24, bottom: 96),
    child: EmptyStateWidget.laporan(
      imagePath: EmptyArt.wallet,
      title: 'Tidak ada data piutang',
      message: 'Coba ubah tanggal atau filter',
      imageWidth: 170,
    ),
  );
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(
      rect,
      0,
      6.2832,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = color.withValues(alpha: 0.14),
    );
    canvas.drawArc(
      rect,
      -1.5708,
      6.2832 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.progress != progress || o.color != color;
}
