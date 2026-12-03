import 'dart:async';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/sales_history_card.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/omset_detail_widget.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class OmsetDetailPage extends StatefulWidget {
  final String dateLabel;
  final String date;
  final String token;
  final String? statusPembayaran;

  const OmsetDetailPage({
    super.key,
    required this.dateLabel,
    required this.date,
    required this.token,
    this.statusPembayaran,
  });

  @override
  State<OmsetDetailPage> createState() => _OmsetDetailPageState();
}

class _OmsetDetailPageState extends State<OmsetDetailPage> {
  static const Color kBg = Color(0xFFFBFBFB);

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String? _currentStatus;
  String _currentSort = 'Terbaru';
  String? _currentDate;
  bool _hasActiveFilter = false;

  bool _searching = false;
  Timer? _debounce;
  String _query = '';

  String get currentDate => _currentDate ?? widget.date;

  @override
  void initState() {
    super.initState();
    _currentDate = widget.date;
    _currentStatus = widget.statusPembayaran;
    _searchController.addListener(_onSearch);
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchData());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _debounce?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final provider = Provider.of<LaporanProvider>(context, listen: false);
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300 &&
        provider.hasMoreOmset &&
        !provider.isLoadingMore &&
        !provider.isLoading) {
      provider.loadMoreOmsetDetail();
    }
  }

  // Server baru dihubungi setelah pengguna berhenti mengetik.
  void _onSearch() {
    final text = _searchController.text.trim();
    if (text == _query) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _query = text;
      _fetchData();
    });
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) _searchController.clear();
  }

  void _fetchData() {
    final report = Provider.of<LaporanProvider>(context, listen: false);
    report.fetchOmsetDetail(
      widget.token,
      date: currentDate,
      statusPembayaran: _currentStatus,
      search: _query,
    );
  }

  Future<void> _openFilter() async {
    final result = await Navigator.push<Map<String, String?>>(
      context,
      MaterialPageRoute(
        builder: (_) => OmsetFilterSheet(
          currentStatus: _currentStatus,
          currentDate: currentDate,
          currentSort: _currentSort,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _currentStatus = result['status'];
        _currentSort = result['sortBy'] ?? 'Terbaru';
        final newDate = result['date'];
        if (newDate != null) _currentDate = newDate;
        _hasActiveFilter =
            (_currentStatus != null && _currentStatus!.isNotEmpty) ||
            currentDate != widget.date ||
            _currentSort != 'Terbaru';
      });
      _fetchData();
    }
  }

  List<OmsetDetail> _getProcessedList(List<OmsetDetail> rawList) {
    List<OmsetDetail> list = List.from(rawList);
    switch (_currentSort) {
      case 'Terlama':
        list.sort((a, b) => a.tanggalMasuk.compareTo(b.tanggalMasuk));
        break;
      case 'Nominal Tertinggi':
        list.sort((a, b) => b.totalHarga.compareTo(a.totalHarga));
        break;
      case 'Nominal Terendah':
        list.sort((a, b) => a.totalHarga.compareTo(b.totalHarga));
        break;
      case 'Terbaru':
      default:
        list.sort((a, b) => b.tanggalMasuk.compareTo(a.tanggalMasuk));
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<LaporanProvider>(context);
    final transactions = _getProcessedList(provider.omsetDetail);

    return AppScaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black87,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'Cari nama pelanggan / ID transaksi',
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Riwayat Transaksi',
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 16,
                  fontWeight: AppFont.w800,
                ),
              ),
        actions: [
          IconButton(
            onPressed: _toggleSearch,
            icon: Icon(
              _searching ? Icons.close_rounded : Icons.search_rounded,
              color: Colors.black87,
            ),
          ),
          IconButton(
            onPressed: _openFilter,
            icon: Icon(
              Icons.tune_rounded,
              color: _hasActiveFilter ? AppPalette.primary : Colors.black87,
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (provider.isLoading)
            const ReportTransactionSliverSkeleton()
          else if (provider.errorMessage != null)
            SliverFillRemaining(
              child: ReportErrorView(
                message: provider.errorMessage!,
                onRetry: _fetchData,
              ),
            )
          else if (transactions.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Text(
                  'Belum ada transaksi',
                  style: TextStyle(color: Colors.black45, fontSize: 14),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 0),
                    child: SalesHistoryCard(
                      item: transactions[index],
                      onDetail: _fetchData,
                    ),
                  ),
                  childCount: transactions.length,
                ),
              ),
            ),
          if (provider.isLoadingMore)
            const SliverToBoxAdapter(child: ReportLoadMoreTileSkeleton()),
        ],
      ),
    );
  }
}
