import 'dart:typed_data';
import 'package:piposmart_pro/core/theme/app_font.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/customer_transaction_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';

import 'loyalty_export_data.dart';
import 'widgets/loyalty_filter_sheet.dart';
import 'widgets/loyalty_range_chips.dart';
import 'widgets/loyalty_insight_card.dart';
import 'widgets/loyalty_podium.dart';
import 'widgets/loyalty_rank_row.dart';
import 'widgets/loyalty_section_title.dart';
import 'widgets/loyalty_summary_card.dart';
import 'widgets/loyalty_report_skeleton.dart';

class LoyaltyReportScreen extends StatefulWidget {
  const LoyaltyReportScreen({super.key});

  @override
  State<LoyaltyReportScreen> createState() => _LoyaltyReportScreenState();
}

class _LoyaltyReportScreenState extends State<LoyaltyReportScreen> {
  static const _kBg = Color(0xFFF6F7FB);
  static const _ranges = ['Minggu Ini', 'Bulan Ini', 'Tahun Ini'];

  final ScrollController _scrollController = ScrollController();
  int _rangeIndex = 1;
  late DateTime _startDate;
  late DateTime _endDate;
  int _sortIndex = 0;
  String? _gender;
  bool _isExporting = false;
  bool _lastCanRead = false;

  @override
  void initState() {
    super.initState();
    _setRangeDates(_rangeIndex);
    _scrollController.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_maybeLoadMore)
      ..dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (_scrollController.position.extentAfter >= 240) return;
    final provider = context.read<LaporanProvider>();
    if (provider.hasMoreTopCustomer && !provider.isLoadingMoreTopCustomer) {
      provider.loadMoreTopCustomer();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_customer',
    );
    if (canRead && !_lastCanRead) {
      _lastCanRead = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetch();
      });
    } else if (!canRead) {
      _lastCanRead = false;
    }
  }

  void _setRangeDates(int index) {
    if (index == loyaltyCustomRangeIndex) return;
    final (start, end) = loyaltyPresetRange(index);
    _startDate = start;
    _endDate = end;
  }

  String get _periodLabel =>
      _rangeIndex == loyaltyCustomRangeIndex ? 'Kustom' : _ranges[_rangeIndex];

  Future<void> _fetch() async {
    final token = context.read<AuthProvider>().token;
    if (token == null || token.isEmpty) return;
    final fmt = DateFormat('yyyy-MM-dd');
    await context.read<LaporanProvider>().fetchTopCustomer(
      token,
      startDate: fmt.format(_startDate),
      endDate: fmt.format(_endDate),
      jenisKelamin: _gender,
    );
  }

  void _changeRange(int index) {
    if (_rangeIndex == index) return;
    setState(() {
      _rangeIndex = index;
      _setRangeDates(index);
    });
    _fetch();
  }

  /// Gabungan podium dan daftar, diurutkan sesuai filter.
  List<TopCustomerItem> _ranked(LaporanProvider provider) {
    final list = [...provider.customerPodium, ...provider.customerOthers];
    switch (_sortIndex) {
      case 1:
        list.sort((a, b) => a.totalNominal.compareTo(b.totalNominal));
      case 2:
        list.sort((a, b) => b.totalOrder.compareTo(a.totalOrder));
      case 3:
        list.sort((a, b) => a.totalOrder.compareTo(b.totalOrder));
      default:
        list.sort((a, b) => b.totalNominal.compareTo(a.totalNominal));
    }
    return list;
  }

  void _openDetail(TopCustomerItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerTransactionDetailScreen(
          customer: item,
          startDate: _startDate,
          endDate: _endDate,
        ),
      ),
    );
  }

  Future<void> _openFilter() async {
    final result = await showModalBottomSheet<LoyaltyFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LoyaltyFilterSheet(
        rangeIndex: _rangeIndex,
        startDate: _startDate,
        endDate: _endDate,
        sortIndex: _sortIndex,
        gender: _gender,
      ),
    );
    if (result == null) return;
    final genderChanged = result.gender != _gender;
    final periodChanged =
        result.startDate != _startDate || result.endDate != _endDate;
    setState(() {
      _rangeIndex = result.rangeIndex;
      _startDate = result.startDate;
      _endDate = result.endDate;
      _sortIndex = result.sortIndex;
      _gender = result.gender;
    });
    if (genderChanged || periodChanged) await _fetch();
  }

  // ------------------------------------------------------------ export
  Future<void> _showExportSheet(LaporanProvider provider) async {
    if (_ranked(provider).isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data pelanggan untuk diunduh',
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
            'Download laporan loyalitas pelanggan sesuai periode yang dipilih.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _export(provider, pdf: true);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _export(provider, pdf: false);
        },
      ),
    );
  }

  Future<void> _export(LaporanProvider provider, {required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      await provider.completeExportPages('top-pelanggan');
      final items = _ranked(provider);
      final baseName = loyaltyFileBaseName(_startDate, _endDate);
      final periodLabel = _periodLabel;

      if (pdf) {
        final Uint8List? logoBytes = await ReportExportService.loadLogoBytes();
        if (!mounted) return;
        await ReportExportService.exportPdf(
          context: context,
          document: buildLoyaltyPdfDocument(
            items: items,
            data: provider.topCustomerData,
            periodLabel: periodLabel,
            startDate: _startDate,
            endDate: _endDate,
            logoBytes: logoBytes,
          ),
          fileName: '$baseName.pdf',
          shareTitle: 'Laporan Loyalitas Pelanggan',
        );
      } else {
        if (!mounted) return;
        await ReportExportService.exportExcel(
          context: context,
          document: buildLoyaltyPdfDocument(
            items: items,
            data: provider.topCustomerData,
            periodLabel: periodLabel,
            startDate: _startDate,
            endDate: _endDate,
          ),
          fileName: '$baseName.xlsx',
          shareTitle: 'Laporan Loyalitas Pelanggan',
        );
      }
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

  // ------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_customer',
    );

    return Consumer<LaporanProvider>(
      builder: (context, provider, _) {
        final ranked = _ranked(provider);
        final hasFilter =
            _gender != null || _sortIndex != 0 || _rangeIndex != 1;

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
                Icons.chevron_left,
                color: Colors.black87,
                size: 28,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Loyalitas Pelanggan',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 16,
                fontWeight: AppFont.w700,
              ),
            ),
            actions: [
              if (canRead)
                ReportFilterAction(onPressed: _openFilter, active: hasFilter),
              IconButton(
                onPressed: !canRead || _isExporting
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
          body: canRead
              ? _buildBody(provider, ranked)
              : const SafeArea(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(top: 12),
                    child: ReportAccessPlaceholder(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Laporan Loyalitas Terkunci',
                      message:
                          'Akun ini belum punya izin untuk melihat laporan loyalitas pelanggan.',
                      compact: true,
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildBody(LaporanProvider provider, List<TopCustomerItem> ranked) {
    final data = provider.topCustomerData;

    if (provider.isLoading && data == null) {
      return const LoyaltyReportSkeleton();
    }
    if (provider.errorMessage != null && data == null) {
      return ReportErrorView(message: provider.errorMessage!, onRetry: _fetch);
    }

    final podium = ranked.take(3).toList();
    final others = ranked.skip(3).toList();

    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _fetch,
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          18,
          14,
          18,
          128 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LoyaltyRangeChips(
              ranges: _ranges,
              selectedIndex: _rangeIndex,
              onChanged: _changeRange,
            ),
            const SizedBox(height: 14),
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              child: LoyaltySummaryCard(data: data),
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - value)),
                  child: child,
                ),
              ),
            ),
            if (podium.isEmpty) ...[
              const SizedBox(height: 40),
              const Center(
                child: Text(
                  'Belum ada data pelanggan pada periode ini.',
                  style: TextStyle(fontSize: 13, color: AppPalette.muted),
                ),
              ),
            ] else ...[
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                tween: Tween(begin: 0, end: 1),
                child: LoyaltyInsightCard(
                  top: podium.first,
                  totalNominal: data?.totalNominal ?? 0,
                ),
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - value)),
                    child: child,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutBack,
                tween: Tween(begin: 0, end: 1),
                child: LoyaltyPodium(items: podium, onTap: _openDetail),
                builder: (context, value, child) => Opacity(
                  opacity: value.clamp(0.0, 1.0).toDouble(),
                  child: Transform.scale(
                    scale: 0.94 + (value * 0.06),
                    child: child,
                  ),
                ),
              ),
              if (others.isNotEmpty) ...[
                const SizedBox(height: 22),
                LoyaltySectionTitle(
                  title: 'Peringkat Selanjutnya',
                  trailing: '${others.length} pelanggan',
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < others.length; i++)
                  LoyaltyRankRow(
                    rank: i + 4,
                    item: others[i],
                    onTap: _openDetail,
                  ),
              ],
              if (provider.isLoadingMoreTopCustomer)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: ReportLoadMoreTileSkeleton(),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
