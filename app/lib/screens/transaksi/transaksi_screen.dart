import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/events/app_events.dart';
import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';
import '../../core/utils/assets_utils.dart';
import '../../core/utils/auth_storage.dart';
import '../../data/models/customer_model.dart';
import '../../providers/app_provider.dart';
import '../../providers/auth_provider.dart';
import '../../shared/widgets/currency_formatter.dart';
import '../../shared/widgets/custom_toast.dart';
import '../../shared/widgets/app_shimmer.dart';
import '../status/detail/detail_orderan_sereen.dart';
import '../status/status_pesanan_screen.dart' show statusScanRequest;

part 'widgets/transaksi_filter_sheet.dart';
part 'widgets/transaksi_change_status_sheet.dart';
part 'widgets/transaksi_order_card.dart';

// ─── Status ──────────────────────────────────────────────────────────────────

const _semua = 'Semua';

class _StatusStyle {
  final String label;
  final String desc;
  final Color color;
  final Color bg;
  final IconData icon;
  const _StatusStyle(this.label, this.desc, this.color, this.bg, this.icon);
}

const _styles = <String, _StatusStyle>{
  'Antrian': _StatusStyle(
    'Diterima',
    'Pesanan baru diterima',
    Color(0xFF1E6FD9),
    Color(0xFFE6F0FD),
    Icons.inventory_2_outlined,
  ),
  'Proses': _StatusStyle(
    'Diproses',
    'Sedang dalam pengerjaan',
    Color(0xFFB98900),
    Color(0xFFFFF6D6),
    Icons.autorenew_rounded,
  ),
  'Siap Ambil': _StatusStyle(
    'Siap Diambil',
    'Pesanan telah selesai',
    Color(0xFFE07A00),
    Color(0xFFFFEEDB),
    Icons.shopping_bag_outlined,
  ),
  'Selesai': _StatusStyle(
    'Selesai',
    'Sudah diambil pelanggan',
    AppPalette.success,
    Color(0xFFE3F7EC),
    Icons.check_circle_outline_rounded,
  ),
  'Batal': _StatusStyle(
    'Dibatalkan',
    'Transaksi tidak dilanjutkan',
    AppPalette.danger,
    Color(0xFFFDE8E8),
    Icons.cancel_outlined,
  ),
};

/// Status tujuan yang boleh dipilih (sama dengan aturan API): tidak boleh
/// melompat, Batal hanya sebelum Selesai.
List<String> _allowedNext(String current, bool skipProses) {
  if (current == 'Selesai' || current == 'Batal') return const [];
  if (skipProses) return const ['Selesai', 'Batal'];
  const flow = ['Antrian', 'Proses', 'Siap Ambil', 'Selesai'];
  final i = flow.indexOf(current);
  if (i < 0 || i + 1 >= flow.length) return const ['Batal'];
  return [flow[i + 1], 'Batal'];
}

// ─── Model ───────────────────────────────────────────────────────────────────

class _Order {
  final String id;
  final String nama;
  final String gender;
  final int layanan;
  final double total;
  final double dibayar;
  final String bayar;
  final String status;
  final DateTime? masuk;
  final DateTime? estimasi;

  const _Order({
    required this.id,
    required this.nama,
    required this.gender,
    required this.layanan,
    required this.total,
    required this.dibayar,
    required this.bayar,
    required this.status,
    required this.masuk,
    required this.estimasi,
  });

  factory _Order.fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    DateTime? t(dynamic v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
    return _Order(
      id: '${j['tr_id'] ?? ''}',
      nama: '${j['pelanggan_nama'] ?? 'Tanpa Nama'}',
      gender: '${j['pelanggan_gender'] ?? ''}',
      layanan: (j['jumlah_layanan'] as num?)?.toInt() ?? 0,
      total: d(j['tr_total']),
      dibayar: d(j['dibayar']),
      bayar: '${j['tr_status_pembayaran'] ?? ''}',
      status: '${j['tr_status_order'] ?? ''}',
      masuk: t(j['tr_created']),
      estimasi: t(j['tr_estimate']),
    );
  }

  /// Label pembayaran: Lunas, DP (sudah bayar sebagian) atau Belum Lunas.
  String get payLabel {
    if (bayar == 'Lunas') return 'Lunas';
    if (dibayar > 0) return 'DP';
    return 'Belum Lunas';
  }
}

enum _DateType { created, pelunasan, pengambilan }

extension on _DateType {
  String get api => name;
  String get label => switch (this) {
    _DateType.created => 'Tanggal Pembuatan',
    _DateType.pelunasan => 'Tanggal Pelunasan',
    _DateType.pengambilan => 'Tanggal Pengambilan',
  };
}

class _Filter {
  final _DateType type;
  final DateTimeRange? range;
  final String preset; // Semua | Hari Ini | Minggu Ini | Bulan Ini | Rentang
  const _Filter({
    this.type = _DateType.created,
    this.range,
    this.preset = 'Semua',
  });
  bool get active => range != null;
}

// ─── Screen ──────────────────────────────────────────────────────────────────

/// Tab "Transaksi": daftar pesanan per status, ganti status (satu/banyak),
/// cari dan filter tanggal.
class TransaksiScreen extends StatefulWidget {
  /// Mode kategori Status (terlambat | harus_selesai | selesai | baru_masuk):
  /// halaman sendiri dengan AppBar [title], tanpa chip status.
  final String? category;
  final String? title;
  const TransaksiScreen({super.key, this.category, this.title});

  @override
  State<TransaksiScreen> createState() => _TransaksiScreenState();
}

class _TransaksiScreenState extends State<TransaksiScreen> {
  String _tab = _semua;
  final _search = TextEditingController();
  Timer? _debounce;
  _Filter _filter = const _Filter();

  final List<_Order> _orders = [];
  Map<String, int> _counts = {};
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  int _requestId = 0;
  String? _error;

  bool _selecting = false;
  final Set<String> _selected = {};

  final _scroll = ScrollController();
  StreamSubscription<AppEvent>? _events;
  final _apiDate = DateFormat('yyyy-MM-dd');
  bool _searching = false;

  bool get _isCategory => widget.category != null;

  bool get _skipProses => context.read<AppProvider>().outlet?.skipProses == 1;

  List<String> get _tabs => _skipProses
      ? const [_semua, 'Antrian', 'Selesai', 'Batal']
      : const [_semua, 'Antrian', 'Proses', 'Siap Ambil', 'Selesai', 'Batal'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    _events = appEventBus.stream.listen((e) {
      if (e is OrderStatusChanged || e is OutletSwitched) _reload();
    });
    if (!_isCategory) statusScanRequest.addListener(_onScan);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    statusScanRequest.removeListener(_onScan);
    _events?.cancel();
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScan() {
    final v = statusScanRequest.value;
    if (v == null || v.isEmpty) return;
    statusScanRequest.value = null;
    _search.text = v;
    setState(() => _tab = _semua);
    _reload();
  }

  String _query(String status, int page) {
    final params = <String, String>{
      'status': status,
      'page': '$page',
      'limit': '20',
      'date_type': _filter.type.api,
      if (_isCategory) 'category': widget.category!,
      if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      if (_filter.range != null) ...{
        'start': _apiDate.format(_filter.range!.start),
        'end': _apiDate.format(_filter.range!.end),
      },
    };
    return Uri(queryParameters: params).query;
  }

  Future<void> _reload() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });
    try {
      final token = AuthStorage.token;
      final results = await Future.wait([
        ApiClient.getWithCache(
          '/status/orders?${_query(_tab, 1)}',
          token: token,
          timeout: const Duration(seconds: 5),
        ),
        ApiClient.getWithCache(
          '/status/orders/counts?${_query(_tab, 1)}',
          token: token,
          timeout: const Duration(seconds: 5),
        ),
      ]);
      if (!mounted || id != _requestId) return;
      final list = jsonDecode(results[0].body)['data'] as List? ?? const [];
      final counts = jsonDecode(results[1].body)['data'] as Map? ?? const {};
      setState(() {
        _orders
          ..clear()
          ..addAll(
            list.whereType<Map>().map(
              (e) => _Order.fromJson(Map<String, dynamic>.from(e)),
            ),
          );
        _counts = counts.map(
          (k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0),
        );
        _hasMore = list.length >= 20;
        _loading = false;
        _selected.removeWhere((s) => !_orders.any((o) => o.id == s));
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat transaksi. Tarik ke bawah untuk mencoba lagi.';
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final id = _requestId;
    setState(() => _loadingMore = true);
    try {
      final res = await ApiClient.getWithCache(
        '/status/orders?${_query(_tab, _page + 1)}',
        token: AuthStorage.token,
        timeout: const Duration(seconds: 5),
      );
      if (!mounted || id != _requestId) return;
      final list = jsonDecode(res.body)['data'] as List? ?? const [];
      setState(() {
        _page += 1;
        _orders.addAll(
          list.whereType<Map>().map(
            (e) => _Order.fromJson(Map<String, dynamic>.from(e)),
          ),
        );
        _hasMore = list.length >= 20;
      });
    } catch (_) {
      // dibiarkan; akan dicoba lagi saat scroll berikutnya
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  void _setTab(String t) {
    if (t == _tab) return;
    setState(() {
      _tab = t;
      _selected.clear();
    });
    _reload();
  }

  void _toggleSelecting() {
    setState(() {
      _selecting = !_selecting;
      _selected.clear();
    });
  }

  void _toggle(_Order o) {
    if (_allowedNext(o.status, _skipProses).isEmpty) {
      CustomToast.show(
        context,
        message: 'Pesanan ${_styles[o.status]?.label} tidak bisa diubah lagi',
        isError: true,
      );
      return;
    }
    setState(() {
      _selected.contains(o.id) ? _selected.remove(o.id) : _selected.add(o.id);
    });
  }

  List<_Order> get _selectable => _orders
      .where((o) => _allowedNext(o.status, _skipProses).isNotEmpty)
      .toList();

  Future<void> _openFilter() async {
    final f = _isCategory
        ? await showDialog<_Filter>(
            context: context,
            builder: (_) => Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24),
              child: _FilterSheet(initial: _filter, dialog: true),
            ),
          )
        : await showModalBottomSheet<_Filter>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _FilterSheet(initial: _filter),
          );
    if (f == null || !mounted) return;
    setState(() => _filter = f);
    _reload();
  }

  Future<void> _changeStatus(List<_Order> orders) async {
    if (orders.isEmpty) return;
    final statuses = orders.map((o) => o.status).toSet();
    if (statuses.length > 1) {
      CustomToast.show(
        context,
        message: 'Pilih pesanan dengan status yang sama',
        isError: true,
      );
      return;
    }
    final current = statuses.first;
    final result = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChangeStatusSheet(
        count: orders.length,
        current: current,
        allowed: _allowedNext(current, _skipProses),
        anyPaid: orders.any((o) => o.dibayar > 0),
        statuses: _skipProses
            ? const ['Antrian', 'Selesai', 'Batal']
            : const ['Proses', 'Siap Ambil', 'Selesai', 'Batal'],
      ),
    );
    if (result == null || !mounted) return;
    final (next, alasan) = result;
    try {
      final res = await ApiClient.patch(
        '/status/update',
        body: {
          'ids': orders.map((o) => o.id).toList(),
          'status': next,
          if (alasan.isNotEmpty) 'alasan': alasan,
        },
        token: AuthStorage.token,
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        CustomToast.show(
          context,
          message:
              '${orders.length} pesanan dipindah ke ${_styles[next]?.label ?? next}',
        );
        setState(() {
          _selecting = false;
          _selected.clear();
        });
        notifyOrderStatusChanged();
      } else {
        final msg = jsonDecode(res.body)['message']?.toString();
        CustomToast.show(
          context,
          message: msg ?? 'Gagal mengubah status',
          isError: true,
        );
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal mengubah status',
          isError: true,
        );
      }
    }
  }

  PreferredSizeWidget _categoryAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: AppPalette.ink),
        onPressed: () {
          if (_searching) {
            setState(() => _searching = false);
            if (_search.text.isNotEmpty) {
              _search.clear();
              _reload();
            }
          } else {
            Navigator.pop(context);
          }
        },
      ),
      title: _searching
          ? TextField(
              controller: _search,
              autofocus: true,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14, color: AppPalette.ink),
              decoration: const InputDecoration(
                hintText: 'Cari berdasarkan Nama/ID Transaksi/No.Hp',
                hintStyle: TextStyle(fontSize: 13, color: AppPalette.muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
              ),
            )
          : Text(
              widget.title ?? 'Transaksi',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
      actions: [
        if (!_searching)
          IconButton(
            tooltip: 'Cari',
            icon: const Icon(Icons.search_rounded, color: AppPalette.ink),
            onPressed: () => setState(() => _searching = true),
          ),
        IconButton(
          tooltip: 'Filter',
          icon: Icon(
            Icons.tune_rounded,
            color: _filter.active ? AppPalette.primary : AppPalette.ink,
          ),
          onPressed: _openFilter,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCategory) {
      return Scaffold(
        backgroundColor: AppPalette.surface,
        appBar: _categoryAppBar(),
        body: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _buildList(),
        ),
      );
    }
    final outlet = context.watch<AppProvider>().outlet?.nama ?? '';
    final userName = context.watch<AuthProvider>().userName ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHero(outlet, userName),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Nama/ID Transaksi/No.Hp',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: AppPalette.muted,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppPalette.muted,
                        ),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _search.clear();
                                  _reload();
                                },
                              ),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE5E8EC),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(0xFFE5E8EC),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SquareButton(
                    icon: Icons.tune_rounded,
                    active: _filter.active,
                    onTap: _openFilter,
                    tooltip: 'Filter',
                  ),
                  const SizedBox(width: 8),
                  _SquareButton(
                    icon: _selecting
                        ? Icons.close_rounded
                        : Icons.edit_outlined,
                    active: _selecting,
                    onTap: _toggleSelecting,
                    tooltip: _selecting ? 'Batal pilih' : 'Pilih banyak',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _tabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final t = _tabs[i];
                  return _StatusChip(
                    label: t == _semua ? 'Semua' : _styles[t]!.label,
                    count: _counts[t] ?? 0,
                    active: t == _tab,
                    onTap: () => _setTab(t),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  const Text(
                    'Daftar pesanan',
                    style: TextStyle(
                      color: AppPalette.ink,
                      fontSize: 15,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_orders.length} pesanan',
                    style: const TextStyle(
                      color: AppPalette.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
      bottomNavigationBar: _selecting ? _buildSelectBar() : null,
    );
  }

  Widget _buildHero(String outlet, String userName) {
    final total = _counts[_semua] ?? _orders.length;
    final antrian = _counts['Antrian'] ?? 0;
    final selesai = _counts['Selesai'] ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/asset_piposmartPro/logos/logo_piposmart_pro_wordmark.webp',
                height: 44,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: AppPalette.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33C8102E),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total pesanan',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$total',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    height: 1,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _bannerStat(
                      Icons.hourglass_top_rounded,
                      'Antrian',
                      '$antrian',
                    ),
                    const SizedBox(width: 10),
                    _bannerStat(
                      Icons.check_circle_outline_rounded,
                      'Selesai',
                      '$selesai',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerStat(IconData icon, String label, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.1,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _buildList() {
    if (_loading && _orders.isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        itemCount: 4,
        itemBuilder: (_, _) => const _CardSkeleton(),
      );
    }
    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _reload,
      child: _orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                Icon(
                  _error != null
                      ? Icons.cloud_off_rounded
                      : Icons.receipt_long_outlined,
                  size: 48,
                  color: AppPalette.muted,
                ),
                const SizedBox(height: 12),
                Text(
                  _error ??
                      (_search.text.isNotEmpty || _filter.active
                          ? 'Tidak ada transaksi yang cocok'
                          : 'Belum ada transaksi di sini'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppPalette.muted),
                ),
              ],
            )
          : ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                _selecting || _isCategory ? 24 : 120,
              ),
              itemCount: _orders.length + (_loadingMore ? 1 : 0),
              itemBuilder: (_, i) {
                if (i >= _orders.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppPalette.primary,
                      ),
                    ),
                  );
                }
                final o = _orders[i];
                return _OrderCard(
                  order: o,
                  selecting: _selecting,
                  selected: _selected.contains(o.id),
                  canChange: _allowedNext(o.status, _skipProses).isNotEmpty,
                  onTap: () => _selecting ? _toggle(o) : _openDetail(o),
                  onChange: () => _changeStatus([o]),
                  onDetail: () => _openDetail(o),
                );
              },
            ),
    );
  }

  Future<void> _openDetail(_Order o) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPesananScreen(transactionId: o.id),
      ),
    );
    if (mounted) _reload();
  }

  Widget _buildSelectBar() {
    final selectable = _selectable;
    final all = selectable.isNotEmpty && _selected.length == selectable.length;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          // Ruang bawah supaya tombol tidak tertutup tombol Scan QR navbar.
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 44),
          child: Row(
            children: [
              Checkbox(
                value: all,
                activeColor: AppPalette.primary,
                onChanged: (_) => setState(() {
                  if (all) {
                    _selected.clear();
                  } else {
                    _selected
                      ..clear()
                      ..addAll(selectable.map((o) => o.id));
                  }
                }),
              ),
              Text(
                _selected.isEmpty ? 'Semua' : '${_selected.length} dipilih',
                style: const TextStyle(fontSize: 13, color: AppPalette.ink),
              ),
              const Spacer(),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppPalette.ink,
                  side: const BorderSide(color: Color(0xFFDDE2E8)),
                ),
                onPressed: _toggleSelecting,
                child: const Text('BATAL'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  disabledBackgroundColor: const Color(0xFFE5E8EC),
                ),
                onPressed: _selected.isEmpty
                    ? null
                    : () => _changeStatus(
                        _orders.where((o) => _selected.contains(o.id)).toList(),
                      ),
                child: const Text('GANTI STATUS'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Widgets ─────────────────────────────────────────────────────────────────

class _SquareButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final String tooltip;
  const _SquareButton({
    required this.icon,
    required this.active,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: active ? AppPalette.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppPalette.primary : const Color(0xFFE5E8EC),
          ),
        ),
        child: Icon(
          icon,
          size: 20,
          color: active ? AppPalette.primary : AppPalette.ink,
        ),
      ),
    ),
  );
}

class _StatusChip extends StatelessWidget {
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;
  const _StatusChip({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: active ? AppPalette.primary : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? AppPalette.primary : const Color(0xFFE5E8EC),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? AppFont.w700 : AppFont.w500,
              color: active ? Colors.white : AppPalette.ink,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            constraints: const BoxConstraints(minWidth: 22),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: active ? Colors.white : const Color(0xFFEDEFF3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: AppFont.w700,
                color: active ? AppPalette.primary : AppPalette.ink,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  final Color bg;
  final IconData? icon;
  const _Badge(this.text, this.color, this.bg, {this.icon});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: AppFont.w700,
            color: color,
            letterSpacing: 0.2,
          ),
        ),
      ],
    ),
  );
}

// ─── Sheet Filter ────────────────────────────────────────────────────────────
