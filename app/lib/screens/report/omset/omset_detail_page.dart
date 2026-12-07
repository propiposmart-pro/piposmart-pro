import 'dart:async';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/omset_detail_widget.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/sales_history_card.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

class OmsetDetailPage extends StatefulWidget {
  final String dateLabel;
  final String date;
  final String token;
  final String? statusPembayaran;
  final String? statusPesanan;
  final String? metode;
  final String? pelangganId;
  final String? pelangganNama;

  const OmsetDetailPage({
    super.key,
    required this.dateLabel,
    required this.date,
    required this.token,
    this.statusPembayaran,
    this.statusPesanan,
    this.metode,
    this.pelangganId,
    this.pelangganNama,
  });

  @override
  State<OmsetDetailPage> createState() => _OmsetDetailPageState();
}

class _OmsetDetailPageState extends State<OmsetDetailPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String? _currentStatus;
  final String _currentSort = 'Terbaru';
  String? _currentDate;
  String? _statusPesanan;
  String? _metode;
  String? _pelangganId;
  String? _pelangganNama;
  bool _hasActiveFilter = false;

  Timer? _debounce;
  String _query = '';

  String get currentDate => _currentDate ?? widget.date;

  @override
  void initState() {
    super.initState();
    _currentDate = widget.date;
    _currentStatus = widget.statusPembayaran;
    _statusPesanan = widget.statusPesanan;
    _metode = widget.metode;
    _pelangganId = widget.pelangganId;
    _pelangganNama = widget.pelangganNama;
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

  void _setStatus(String? status) {
    if (status == _currentStatus) return;
    setState(() {
      _currentStatus = status;
      _hasActiveFilter = _isFilterActive();
    });
    _fetchData();
  }

  void _fetchData() {
    final report = Provider.of<LaporanProvider>(context, listen: false);
    report.fetchOmsetDetail(
      widget.token,
      date: currentDate,
      statusPembayaran: _currentStatus,
      search: _query,
      statusPesanan: _statusPesanan,
      metode: _metode,
      pelangganId: _pelangganId,
    );
  }

  Future<void> _openFilter() async {
    final result = await Navigator.push<OmsetFilterResult>(
      context,
      MaterialPageRoute(
        builder: (_) => OmsetFilterSheet(
          currentDate: currentDate,
          statusBayar: _currentStatus ?? '',
          statusPesanan: _statusPesanan,
          metode: _metode,
          pelangganId: _pelangganId,
          pelangganNama: _pelangganNama,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _currentStatus = result.statusBayar.isEmpty ? null : result.statusBayar;
        _statusPesanan = result.statusPesanan;
        _metode = result.metode;
        _pelangganId = result.pelangganId;
        _pelangganNama = result.pelangganNama;
        _currentDate = result.date;
        _hasActiveFilter = _isFilterActive();
      });
      _fetchData();
    }
  }

  bool _isFilterActive() =>
      _currentStatus != null ||
      _statusPesanan != null ||
      _metode != null ||
      _pelangganId != null ||
      currentDate != widget.date;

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

    String displayDate = '';
    try {
      final parsed = parseReportDate(currentDate);
      displayDate = parsed == null
          ? currentDate
          : DateFormat('dd MMM yyyy', 'id_ID').format(parsed);
    } catch (_) {
      displayDate = currentDate;
    }

    final detailHeader = provider.omsetDetailHeader;
    final bool useServerTotals =
        detailHeader != null && _searchController.text.trim().isEmpty;
    final total = useServerTotals
        ? detailHeader.totalNominal
        : transactions.fold<double>(0, (sum, item) => sum + item.totalHarga);
    final totalTransaksi = useServerTotals
        ? detailHeader.totalTransaksi
        : transactions.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: Column(
        children: [
          _Hero(
            dateLabel: displayDate,
            total: total,
            searchController: _searchController,
            onBack: () => Navigator.pop(context),
            onFilter: _openFilter,
            hasActiveFilter: _hasActiveFilter,
          ),
          _StatusChips(selected: _currentStatus, onSelected: _setStatus),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '$totalTransaksi nota',
                style: const TextStyle(
                  color: AppPalette.muted,
                  fontSize: 12,
                  fontWeight: AppFont.w600,
                ),
              ),
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : provider.errorMessage != null
                ? ReportErrorView(
                    message: provider.errorMessage!,
                    onRetry: _fetchData,
                  )
                : transactions.isEmpty
                ? const _EmptyHistory()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 32),
                    itemCount:
                        transactions.length + (provider.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= transactions.length) {
                        return const ReportLoadMoreTileSkeleton();
                      }
                      return SalesHistoryCard(
                        item: transactions[index],
                        onDetail: _fetchData,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final String dateLabel;
  final double total;
  final TextEditingController searchController;
  final VoidCallback onBack;
  final VoidCallback onFilter;
  final bool hasActiveFilter;

  const _Hero({
    required this.dateLabel,
    required this.total,
    required this.searchController,
    required this.onBack,
    required this.onFilter,
    required this.hasActiveFilter,
  });

  static final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 20),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: onBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Riwayat Transaksi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onFilter,
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.tune_rounded, color: Colors.white),
                        if (hasActiveFilter)
                          Positioned(
                            right: -1,
                            top: -1,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                _money.format(total),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      color: AppPalette.muted,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: searchController,
                        textInputAction: TextInputAction.search,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppPalette.ink,
                        ),
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          hintText: 'Cari nama pelanggan / nomor nota',
                          hintStyle: TextStyle(
                            color: AppPalette.muted,
                            fontSize: 13,
                          ),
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
  }
}

class _StatusChips extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onSelected;

  const _StatusChips({required this.selected, required this.onSelected});

  static const _options = <(String?, String)>[
    (null, 'Semua'),
    ('Lunas', 'Lunas'),
    ('Belum Lunas', 'Belum Lunas'),
    ('DP', 'DP'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        itemCount: _options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (value, label) = _options[index];
          final isSelected = selected == value;
          return GestureDetector(
            onTap: () => onSelected(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: isSelected ? AppPalette.primary : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected
                      ? AppPalette.primary
                      : const Color(0xFFE5E7EB),
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppPalette.primary.withValues(alpha: 0.22),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w700,
                  color: isSelected ? Colors.white : AppPalette.ink,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined, size: 44, color: AppPalette.muted),
          SizedBox(height: 10),
          Text(
            'Belum ada transaksi',
            style: TextStyle(color: AppPalette.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
