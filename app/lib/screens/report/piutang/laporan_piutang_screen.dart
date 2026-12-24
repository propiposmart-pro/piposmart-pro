import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:async';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/app_search_field.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'widgets/piutang_card.dart';
import 'widgets/piutang_filter_page.dart';
import 'widgets/piutang_common.dart';
import 'widgets/piutang_period_bar.dart';
import 'widgets/piutang_section_title.dart';
import 'widgets/piutang_empty_state.dart';
import 'widgets/piutang_hero_card.dart';
import 'widgets/piutang_rincian_card.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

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
  // Skeleton layar penuh hanya untuk pemuatan pertama. Pencarian dan ganti
  // tab memakai data yang sudah ada, jadi layar tidak reload tiap ketik.
  bool _loadedOnce = false;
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
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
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
      showInitialLoading: !switchingTab && !_loadedOnce,
    );

    if (!mounted) return;
    _loadedOnce = true;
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
    if (blockExportIfExpired(context)) return;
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

  static final NumberFormat _rp = piutangRp;
  static const Color _bg = Color(0xFFF6F7FB);
  static const List<BoxShadow> _shadow = piutangShadow;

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
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Laporan Piutang Pelanggan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: AppFont.w800,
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
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: canRead
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                FloatingActionButton(
                  heroTag: 'piutang_filter',
                  tooltip: 'Filter',
                  backgroundColor: Colors.white,
                  foregroundColor: AppPalette.primary,
                  elevation: 4,
                  onPressed: () => _openFilterPage(
                    context.read<LaporanProvider>().piutangReport,
                  ),
                  child: const Icon(Icons.tune_rounded),
                ),
                if (_hasActiveFilter)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: AppPalette.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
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
                              PiutangHeroCard(
                                tempoTotal,
                                belumTotal,
                                tempoCount + belumCount,
                              ),
                              const SizedBox(height: 12),

                              PiutangRincianCard(
                                tempoTotal,
                                belumTotal,
                                tempoCount,
                                belumCount,
                              ),
                              const SizedBox(height: 20),
                              const PiutangSectionTitle(),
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
                        SliverToBoxAdapter(child: const PiutangEmptyState())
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

  // Sama dengan kolom cari di Transaksi dan Pelanggan: tombol hapus muncul
  // saat ada teks, dan daftar lama tetap tampil sampai hasil baru datang.
  Widget _searchField() => AppSearchField(
    controller: _searchController,
    hintText: 'Cari nama atau ID pelanggan',
    showClear: _searchController.text.isNotEmpty,
    onClear: () {
      _searchController.clear();
      setState(() {});
      _scheduleSearch();
    },
    onChanged: (_) {
      setState(() {});
      _scheduleSearch();
    },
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
                fontWeight: AppFont.w800,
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
              fontWeight: AppFont.w700,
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
}
