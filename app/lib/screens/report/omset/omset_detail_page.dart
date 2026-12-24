import 'dart:async';

import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/omset_detail_widget.dart';
import 'package:piposmart_pro/screens/report/omset/widgets/sales_history_card.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

class OmsetDetailPage extends StatefulWidget {
  final String dateLabel;
  final String date;
  final String? endDate;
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
    this.endDate,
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

  /// Kolom pencarian disembunyikan sampai ikon cari di header ditekan.
  bool _searchOpen = false;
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

  /// Akhir rentang dari filter; null bila belum diubah lewat filter.
  String? _currentEnd;

  String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// Rentang yang diminta ke server: periode filter (dari laporan) bila
  /// tanggal belum diubah lewat filter, selain itu satu hari terpilih.
  ({String start, String? end}) _range() {
    final end =
        _currentEnd ?? (currentDate == widget.date ? widget.endDate : null);
    return (start: currentDate, end: end);
  }

  /// Menyusun baris daftar per minggu (Senin–Minggu): header lalu nota.
  List<Object> _groupedRows(List<OmsetDetail> list) {
    const bulanan = false;
    final sorted = [...list]
      ..sort((a, b) {
        final da = _parseTgl(a.tanggalMasuk);
        final db = _parseTgl(b.tanggalMasuk);
        if (da == null || db == null) return 0;
        return db.compareTo(da);
      });
    final rows = <Object>[];
    String? lastKey;
    _GroupHeader? header;
    for (final item in sorted) {
      final d = _parseTgl(item.tanggalMasuk) ?? DateTime(1900);
      final start = bulanan
          ? DateTime(d.year, d.month)
          : d.subtract(Duration(days: d.weekday - 1));
      final key = _ymd(start);
      if (key != lastKey) {
        header = _GroupHeader(start: start, bulanan: bulanan);
        rows.add(header);
        lastKey = key;
      }
      header!
        ..total += item.totalHarga
        ..count += 1;
      rows.add(item);
    }
    return rows;
  }

  /// tanggalMasuk berformat dd/MM/yyyy (atau format ISO dari server).
  static DateTime? _parseTgl(String raw) {
    final p = raw.split('/');
    if (p.length == 3) {
      final d = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      final y = int.tryParse(p[2]);
      if (d != null && m != null && y != null) return DateTime(y, m, d);
    }
    return parseReportDate(raw);
  }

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
      unawaited(_fetchData());
    });
  }

  void _toggleSearch() {
    setState(() {
      // Menutup pencarian juga mengosongkan kata kunci agar daftar kembali penuh.
      if (_searchOpen && _searchController.text.isNotEmpty) {
        _searchController.clear();
      }
      _searchOpen = !_searchOpen;
    });
  }

  void _setStatus(String? status) {
    final selectedNow = _statusPesanan == 'Batal' ? 'Batal' : _currentStatus;
    if (status == selectedNow) return;
    setState(() {
      // Batal adalah status pesanan, jadi tidak ikut filter status bayar.
      if (status == 'Batal') {
        _currentStatus = null;
        _statusPesanan = 'Batal';
      } else {
        _currentStatus = status;
        _statusPesanan = null;
      }
      _hasActiveFilter = _isFilterActive();
    });
    _fetchData();
  }

  Future<void> _fetchData() {
    final report = Provider.of<LaporanProvider>(context, listen: false);
    final range = _range();
    return report.fetchOmsetDetail(
      widget.token,
      date: range.start,
      endDate: range.end,
      // Chip "Belum Lunas" juga memuat nota yang sudah ada DP-nya, karena
      // statusnya tetap Belum Lunas. Chip "DP" tetap hanya nota ber-DP.
      statusPembayaran: _currentStatus == 'Belum Lunas'
          ? 'Belum Lunas dan DP'
          : _currentStatus,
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
          currentEndDate: _currentEnd ?? currentDate,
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
        _currentEnd = result.endDate;
        _hasActiveFilter = _isFilterActive();
      });
      await _fetchData();
    }
  }

  bool _isFilterActive() =>
      _currentStatus != null ||
      _statusPesanan != null ||
      _metode != null ||
      _pelangganId != null ||
      currentDate != widget.date ||
      (_currentEnd != null && _currentEnd != currentDate);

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
      if (parsed == null) {
        displayDate = currentDate;
      } else if (_range().end != null) {
        final endParsed = parseReportDate(widget.endDate!) ?? parsed;
        displayDate =
            '${DateFormat('d MMM', 'id_ID').format(parsed)} – '
            '${DateFormat('d MMM yyyy', 'id_ID').format(endParsed)}';
      } else {
        displayDate = DateFormat('dd MMM yyyy', 'id_ID').format(parsed);
      }
    } catch (_) {
      displayDate = currentDate;
    }
    // Satu hari: daftar nota biasa. Rentang periode: dikelompokkan per minggu.
    final rows = _range().end != null
        ? _groupedRows(transactions)
        : <Object>[...transactions];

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
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        foregroundColor: AppPalette.ink,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
        ),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Riwayat Transaksi',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Cari',
            onPressed: _toggleSearch,
            icon: Icon(
              _searchOpen ? Icons.close_rounded : Icons.search_rounded,
              color: AppPalette.ink,
            ),
          ),
          ReportFilterAction(onPressed: _openFilter, active: _hasActiveFilter),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _Hero(
              dateLabel: displayDate,
              total: total,
              count: totalTransaksi,
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: _SearchField(controller: _searchController),
            ),
          _StatusChips(
            selected: _statusPesanan == 'Batal' ? 'Batal' : _currentStatus,
            onSelected: _setStatus,
          ),
          Expanded(
            child: provider.isLoading
                ? ListView.builder(
                    padding: const EdgeInsets.only(top: 12),
                    itemCount: 5,
                    itemBuilder: (_, __) => const ReportLoadMoreTileSkeleton(),
                  )
                : provider.errorMessage != null
                ? ReportErrorView(
                    message: provider.errorMessage!,
                    onRetry: _fetchData,
                  )
                : transactions.isEmpty
                ? const _EmptyHistory()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
                    itemCount: rows.length + (provider.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= rows.length) {
                        return const ReportLoadMoreTileSkeleton();
                      }
                      final row = rows[index];
                      if (row is _GroupHeader) {
                        return _GroupHeaderTile(group: row);
                      }
                      return SalesHistoryCard(
                        item: row as OmsetDetail,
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
  final int count;

  const _Hero({
    required this.dateLabel,
    required this.total,
    required this.count,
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [AppPalette.primaryDeep, AppPalette.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40C91C39),
            blurRadius: 20,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Watermark ikon nota, sama seperti kartu ringkasan lainnya.
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Opacity(
                    opacity: 0.1,
                    child: Icon(
                      Icons.receipt_long_rounded,
                      size: 120,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Total Transaksi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: AppFont.w600,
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
                      '$count nota',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: AppFont.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _money.format(total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: AppFont.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateLabel,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ],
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
    ('Batal', 'Batal'),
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
          Image(
            image: AssetImage(MascotAssets.emptyTransaksi),
            width: 200,
            height: 200,
            fit: BoxFit.contain,
          ),
          SizedBox(height: 12),
          Text(
            'Belum ada transaksi',
            style: TextStyle(color: AppPalette.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Header kelompok (minggu atau bulan) pada Riwayat Transaksi.
class _GroupHeader {
  final DateTime start;
  final bool bulanan;
  double total = 0;
  int count = 0;

  _GroupHeader({required this.start, required this.bulanan});

  String get label => bulanan
      ? DateFormat('MMMM yyyy', 'id_ID').format(start)
      : '${DateFormat('d MMM', 'id_ID').format(start)} – '
            '${DateFormat('d MMM yyyy', 'id_ID').format(start.add(const Duration(days: 6)))}';
}

class _GroupHeaderTile extends StatelessWidget {
  final _GroupHeader group;
  const _GroupHeaderTile({required this.group});

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              group.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
          ),
          Text(
            '${group.count} nota · ${money.format(group.total)}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: AppFont.w700,
              color: AppPalette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kolom pencarian nota/pelanggan, ditempatkan di bagian bawah layar.
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  const _SearchField({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F1B2A4A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: AppPalette.muted, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14, color: AppPalette.ink),
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                hintText: 'Cari nama, ID pelanggan, atau nomor nota',
                hintStyle: TextStyle(color: AppPalette.muted, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
