import 'package:piposmart_pro/screens/transaksi/widgets/transaksi_deletion_sheet.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/header_brand_logo.dart';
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
import '../../shared/widgets/currency_formatter.dart';
import '../../shared/widgets/custom_toast.dart';
import '../../shared/widgets/app_shimmer.dart';
import '../home/widgets/custom_buttom_nav.dart' show navBarHeight;
import '../status/detail/detail_orderan_sereen.dart';
import '../status/status_pesanan_screen.dart' show statusScanRequest;
import '../status/widgets/qr_scanner_screen.dart' show decodeScannedNotaCode;
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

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
  'Diterima': _StatusStyle(
    'Diterima',
    'Pesanan baru diterima',
    Color(0xFF1E6FD9),
    Color(0xFFE6F0FD),
    Icons.inventory_2_outlined,
  ),
  'Diproses': _StatusStyle(
    'Diproses',
    'Sedang dalam pengerjaan',
    Color(0xFFB98900),
    Color(0xFFFFF6D6),
    Icons.autorenew_rounded,
  ),
  'Siap Diambil': _StatusStyle(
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
  const flow = ['Diterima', 'Diproses', 'Siap Diambil', 'Selesai'];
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
  // Satu perubahan status bisa datang dari beberapa sumber (layar ini, socket,
  // provider). Timer ini menggabungkannya menjadi satu reload, lalu satu
  // refresh susulan untuk nominal yang baru dihitung server.
  Timer? _statusDebounce;
  Timer? _statusFollowUp;
  _Filter _filter = const _Filter();

  final List<_Order> _orders = [];
  // Hasil scan QR: jika tepat satu pesanan, langsung buka detailnya.
  bool _openAfterScan = false;
  Map<String, int> _counts = {};
  String? _countsKey;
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

  // Filter tanggal hanya untuk Pesanan Terlambat (dan daftar transaksi biasa).
  bool get _showDateFilter => !_isCategory || widget.category == 'terlambat';

  bool get _skipProses => context.read<AppProvider>().outlet?.skipProses == 1;

  List<String> get _tabs => _skipProses
      ? const [_semua, 'Diterima', 'Selesai', 'Batal']
      : const [
          _semua,
          'Diterima',
          'Diproses',
          'Siap Diambil',
          'Selesai',
          'Batal',
        ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    _events = appEventBus.stream.listen((e) {
      if (e is OrderStatusChanged) {
        _scheduleStatusReload();
      } else if (e is OutletSwitched) {
        _reload();
      }
    });
    if (!_isCategory) statusScanRequest.addListener(_onScan);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _scheduleStatusReload() {
    _statusDebounce?.cancel();
    _statusFollowUp?.cancel();
    _statusDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _reload(forceCounts: true);
    });
    // Server kadang baru selesai menghitung total beberapa saat setelah
    // pesanan diubah; satu refresh susulan memastikan nominal ikut terbaru.
    _statusFollowUp = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) _reload(forceCounts: true);
    });
  }

  @override
  void dispose() {
    statusScanRequest.removeListener(_onScan);
    _events?.cancel();
    _debounce?.cancel();
    _statusDebounce?.cancel();
    _statusFollowUp?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScan() {
    final v = statusScanRequest.value;
    if (v == null || v.isEmpty) return;
    statusScanRequest.value = null;
    _search.text = decodeScannedNotaCode(v);
    _openAfterScan = true;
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

  /// Query untuk jumlah per status. Parameter status dibuang karena server
  /// menghitung semua status sekaligus, jadi ganti tab tidak perlu request ulang.
  String _countsQuery() =>
      _query(_tab, 1).replaceFirst(RegExp(r'^status=[^&]*&?'), '');

  Future<void> _reload({bool forceCounts = false}) async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });
    try {
      final token = AuthStorage.token;
      final countsQuery = _countsQuery();
      // Jumlah hanya diambil ulang jika filternya berubah atau ada perubahan status.
      final fetchCounts = forceCounts || countsQuery != _countsKey;
      // Daftar selalu dari server. Jangan pakai cache lokal sebagai cadangan:
      // bila dulu tersimpan daftar kosong, layar bisa tampil kosong saat
      // koneksi lambat padahal transaksi sudah ada.
      final listFuture = ApiClient.get(
        '/status/orders?${_query(_tab, 1)}',
        token: token,
        dedupe: false,
      ).timeout(const Duration(seconds: 12));
      final countsFuture = fetchCounts
          ? ApiClient.getWithCache(
              '/status/orders/counts?$countsQuery',
              token: token,
              timeout: const Duration(seconds: 5),
            )
          : null;
      final results = await Future.wait([
        listFuture,
        if (countsFuture != null) countsFuture,
      ]);
      if (!mounted || id != _requestId) return;
      final list = jsonDecode(results[0].body)['data'] as List? ?? const [];
      final counts = countsFuture == null
          ? null
          : jsonDecode(results[1].body)['data'] as Map? ?? const {};
      setState(() {
        if (counts != null) {
          _countsKey = countsQuery;
          _counts = counts.map(
            (k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0),
          );
        }
        _orders
          ..clear()
          ..addAll(
            list.whereType<Map>().map(
              (e) => _Order.fromJson(Map<String, dynamic>.from(e)),
            ),
          );
        _hasMore = list.length >= 20;
        _loading = false;
        _selected.removeWhere((s) => !_orders.any((o) => o.id == s));
      });
      if (_openAfterScan) {
        _openAfterScan = false;
        if (_orders.length == 1 && mounted) _openDetail(_orders.first);
      }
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

  bool get _canUpdateStatus =>
      context.read<AuthProvider>().canAccess('transaksi', 'update_status');

  Future<void> _changeStatus(List<_Order> orders) async {
    if (orders.isEmpty) return;
    if (!_canUpdateStatus) {
      CustomToast.show(
        context,
        message: 'Akun ini tidak punya akses Ubah status transaksi.',
        isError: true,
      );
      return;
    }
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
    await showDialog<void>(
      context: context,
      builder: (dctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        child: _ChangeStatusSheet(
          count: orders.length,
          current: current,
          allowed: _allowedNext(current, _skipProses),
          anyPaid: orders.any((o) => o.dibayar > 0),
          statuses: _skipProses
              ? const ['Diterima', 'Selesai', 'Batal']
              : const ['Diproses', 'Siap Diambil', 'Selesai', 'Batal'],
          onClose: () => Navigator.pop(dctx),
          onConfirm: (next, alasan) {
            Navigator.pop(dctx);
            _applyStatus(orders, next, alasan);
          },
        ),
      ),
    );
  }

  Future<void> _applyStatus(
    List<_Order> orders,
    String next,
    String alasan,
  ) async {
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
        icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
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
        if (_showDateFilter)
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
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top,
              16,
              12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFEEF0F3))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
                  // Baris logo setinggi AppBar & sejajar kiri 20, sama dengan
                  // tab Status dan Akun supaya logo tidak loncat.
                  Transform.translate(
                    offset: const Offset(HeaderBrandLogo.leftInset - 16, 0),
                    child: const SizedBox(
                      height: HeaderBrandLogo.rowHeight,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: HeaderBrandLogo(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Padding(
                  padding: EdgeInsets.zero,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: _onSearch,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Cari Nama/ID Transaksi',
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
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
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
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFD5DBE5),
                                width: 1.2,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFD5DBE5),
                                width: 1.2,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppPalette.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_showDateFilter) ...[
                        const SizedBox(width: 8),
                        _SquareButton(
                          icon: Icons.tune_rounded,
                          active: _filter.active,
                          onTap: _openFilter,
                          tooltip: 'Filter',
                        ),
                      ],
                      const SizedBox(width: 8),
                      _SquareButton(
                        icon: Icons.history_rounded,
                        active: false,
                        onTap: () => showTransaksiDeletionSheet(context),
                        tooltip: 'Riwayat hapus',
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
                    padding: EdgeInsets.zero,
                    scrollDirection: Axis.horizontal,
                    itemCount: _tabs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final t = _tabs[i];
                      final st = _styles[t];
                      return _StatusChip(
                        label: t == _semua ? 'Semua' : st!.label,
                        count: _counts[t] ?? 0,
                        active: t == _tab,
                        color: st?.color ?? AppPalette.primary,
                        bg: st?.bg ?? const Color(0xFFFDE8E8),
                        icon: st?.icon ?? Icons.apps_rounded,
                        iconAsset: t == _semua
                            ? null
                            : _statusBadgeAsset(st?.label ?? t),
                        onTap: () => _setTab(t),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Expanded(child: _buildList()),
        ],
      ),
      // Bar melayang di atas daftar (tanpa latar abu-abu di bawahnya).
      bottomSheet: _selecting
          ? TweenAnimationBuilder<double>(
              key: const ValueKey('select-bar'),
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => FractionalTranslation(
                translation: Offset(0, v),
                child: child,
              ),
              child: _buildSelectBar(),
            )
          : null,
    );
  }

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
                const SizedBox(height: 60),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_error == null &&
                          _search.text.isEmpty &&
                          !_filter.active)
                        Image.asset(
                          MascotAssets.emptyTransaksi,
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                        )
                      else if (_error != null)
                        const Icon(
                          Icons.cloud_off_rounded,
                          size: 48,
                          color: AppPalette.muted,
                        )
                      else
                        Image.asset(
                          MascotAssets.emptySearch,
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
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
                  ),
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
                  canChange:
                      context.watch<AuthProvider>().canAccess(
                        'transaksi',
                        'update_status',
                      ) &&
                      _allowedNext(o.status, _skipProses).isNotEmpty,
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
    final hasSelection = _selected.isNotEmpty;
    // Naik di atas navbar bawah (yang digambar oleh layar utama).
    return Container(
      color: Colors.white,
      padding: EdgeInsets.only(bottom: navBarHeight(context) - 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: Color(0xFFEEF0F4))),
          boxShadow: [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Tutup',
              visualDensity: VisualDensity.compact,
              onPressed: _toggleSelecting,
              icon: const Icon(Icons.close_rounded, color: AppPalette.ink),
            ),
            Expanded(
              child: Text(
                hasSelection ? '${_selected.length} dipilih' : 'Pilih',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
            ),
            Semantics(
              button: true,
              label: all ? 'Batalkan pilih semua' : 'Pilih semua transaksi',
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: all ? AppPalette.primary : AppPalette.ink,
                  backgroundColor: all
                      ? AppPalette.primarySoft
                      : const Color(0xFFF3F5F8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: all ? AppPalette.primary : const Color(0xFFE2E6EC),
                    ),
                  ),
                ),
                onPressed: selectable.isEmpty
                    ? null
                    : () => setState(() {
                        if (all) {
                          _selected.clear();
                        } else {
                          _selected
                            ..clear()
                            ..addAll(selectable.map((o) => o.id));
                        }
                      }),
                icon: Icon(
                  all ? Icons.check_circle_rounded : Icons.select_all_rounded,
                  size: 17,
                ),
                label: Text(
                  all ? 'Lepas semua' : 'Pilih semua',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                disabledBackgroundColor: const Color(0xFFEDEFF3),
                disabledForegroundColor: AppPalette.muted,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: const StadiumBorder(),
              ),
              onPressed: hasSelection
                  ? () => _changeStatus(
                      _orders.where((o) => _selected.contains(o.id)).toList(),
                    )
                  : null,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Ganti Status',
                  style: TextStyle(fontSize: 12.5, fontWeight: AppFont.w700),
                ),
              ),
            ),
          ],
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
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: active ? AppPalette.primarySoft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppPalette.primary : const Color(0xFFD5DBE5),
            width: 1.2,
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
  final Color color;
  final Color bg;
  final IconData icon;
  final String? iconAsset;
  final VoidCallback onTap;
  const _StatusChip({
    required this.label,
    required this.count,
    required this.active,
    required this.color,
    required this.bg,
    required this.icon,
    required this.onTap,
    this.iconAsset,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: active ? color : bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? color : color.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconAsset != null)
            Image.asset(iconAsset!, width: 18, height: 18, fit: BoxFit.contain)
          else
            Icon(icon, size: 16, color: active ? Colors.white : color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: active ? Colors.white : color,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            constraints: const BoxConstraints(minWidth: 22),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Ikon status yang sama dengan stepper status (Diterima, Diproses, dst).
String? _statusBadgeAsset(String label) => switch (label) {
  'Diterima' => AppImages.icAntrian,
  'Diproses' => AppImages.icProses,
  'Siap Diambil' => AppImages.icSiapAmbil,
  'Selesai' => AppImages.icSelesai,
  'Dibatalkan' => AppImages.icBatal,
  _ => null,
};

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  final Color bg;
  final IconData? icon;
  final String? iconAsset;
  const _Badge(this.text, this.color, this.bg, {this.icon, this.iconAsset});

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
        if (iconAsset != null) ...[
          Image.asset(iconAsset!, width: 14, height: 14, fit: BoxFit.contain),
          const SizedBox(width: 4),
        ] else if (icon != null) ...[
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
