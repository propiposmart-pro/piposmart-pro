import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/events/app_events.dart';
import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';
import '../../core/utils/auth_storage.dart';
import '../../providers/app_provider.dart';
import '../../shared/widgets/currency_formatter.dart';
import '../../shared/widgets/custom_toast.dart';
import '../../shared/widgets/app_shimmer.dart';
import '../status/detail/detail_orderan_sereen.dart';
import '../status/status_pesanan_screen.dart' show statusScanRequest;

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
    return Scaffold(
      backgroundColor: AppPalette.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Text(
              'Transaksi${outlet.isEmpty ? '' : ' $outlet'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 14),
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
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFFE5E8EC),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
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
            Expanded(child: _buildList()),
          ],
        ),
      ),
      bottomNavigationBar: _selecting ? _buildSelectBar() : null,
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

class _OrderCard extends StatelessWidget {
  final _Order order;
  final bool selecting;
  final bool selected;
  final bool canChange;
  final VoidCallback onTap;
  final VoidCallback onChange;
  final VoidCallback onDetail;

  const _OrderCard({
    required this.order,
    required this.selecting,
    required this.selected,
    required this.canChange,
    required this.onTap,
    required this.onChange,
    required this.onDetail,
  });

  static final _fmt = DateFormat('EEEE, dd-MM-yy HH:mm', 'id_ID');

  @override
  Widget build(BuildContext context) {
    final s = _styles[order.status];
    final pay = order.payLabel;
    final (payColor, payBg) = switch (pay) {
      'Lunas' => (AppPalette.success, const Color(0xFFE3F7EC)),
      'DP' => (const Color(0xFFE07A00), const Color(0xFFFFEEDB)),
      _ => (AppPalette.danger, const Color(0xFFFDE8E8)),
    };
    final female = order.gender.toUpperCase().startsWith('P');

    Widget row(String label, DateTime? v) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 0.3,
                color: AppPalette.muted,
              ),
            ),
          ),
          Text(
            v == null ? '-' : _fmt.format(v),
            style: const TextStyle(fontSize: 11, color: AppPalette.ink),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppPalette.primary : const Color(0xFFEDEFF3),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (selecting) ...[
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: selected
                            ? AppPalette.primary
                            : canChange
                            ? AppPalette.muted
                            : const Color(0xFFDDE2E8),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        order.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    if (s != null)
                      _Badge(
                        s.label.toUpperCase(),
                        s.color,
                        s.bg,
                        icon: s.icon,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: female
                          ? const Color(0xFFFDE8EE)
                          : const Color(0xFFE6F0FD),
                      child: Icon(
                        female ? Icons.face_3_rounded : Icons.face_rounded,
                        size: 22,
                        color: female
                            ? const Color(0xFFD6336C)
                            : const Color(0xFF1E6FD9),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                          Text(
                            '${order.layanan} Layanan',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _Badge(pay, payColor, payBg),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyFormatter.formatToRupiah(order.total),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                            color: AppPalette.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                row('WAKTU DITERIMA', order.masuk),
                row('ESTIMASI DIAMBIL', order.estimasi),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (canChange && !selecting)
                      InkWell(
                        onTap: onChange,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppPalette.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'GANTI STATUS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: AppFont.w700,
                              color: AppPalette.ink,
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    InkWell(
                      onTap: onDetail,
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 7,
                        ),
                        child: Text(
                          'LIHAT DETAIL →',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w700,
                            color: AppPalette.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bone(double w, double h) =>
        AppSkeletonBox(width: w, height: h, radius: 6);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [bone(110, 12), const Spacer(), bone(70, 16)]),
          const SizedBox(height: 14),
          Row(
            children: [
              bone(36, 36),
              const SizedBox(width: 10),
              bone(100, 12),
              const Spacer(),
              bone(80, 14),
            ],
          ),
          const SizedBox(height: 14),
          bone(double.infinity, 10),
          const SizedBox(height: 8),
          bone(double.infinity, 10),
        ],
      ),
    );
  }
}

// ─── Sheet Ganti Status ──────────────────────────────────────────────────────

class _ChangeStatusSheet extends StatefulWidget {
  final int count;
  final String current;
  final List<String> allowed;
  final List<String> statuses;
  final bool anyPaid;
  const _ChangeStatusSheet({
    required this.count,
    required this.current,
    required this.allowed,
    required this.statuses,
    required this.anyPaid,
  });

  @override
  State<_ChangeStatusSheet> createState() => _ChangeStatusSheetState();
}

class _ChangeStatusSheetState extends State<_ChangeStatusSheet> {
  String? _picked;
  final _alasan = TextEditingController();

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final batal = _picked == 'Batal';
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDE2E8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ganti Status',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Text(
                  widget.count > 1
                      ? 'Mengubah status untuk ${widget.count} transaksi terpilih'
                      : 'Mengubah status untuk transaksi terpilih',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
                const SizedBox(height: 14),
                for (final st in widget.statuses)
                  _StatusOption(
                    style: _styles[st]!,
                    enabled: widget.allowed.contains(st),
                    picked: _picked == st,
                    onTap: () => setState(() => _picked = st),
                  ),
                if (batal) ...[
                  const SizedBox(height: 4),
                  TextField(
                    controller: _alasan,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Alasan pembatalan (opsional)',
                      hintStyle: const TextStyle(fontSize: 13),
                      filled: true,
                      fillColor: AppPalette.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (widget.anyPaid)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Pesanan ini sudah dibayar. Uangnya akan tercatat sebagai pembatalan (dikembalikan ke pelanggan).',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppPalette.danger,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.primary,
                      disabledBackgroundColor: const Color(0xFFEDEFF3),
                      disabledForegroundColor: AppPalette.ink,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _picked == null
                        ? null
                        : () => Navigator.pop(context, (
                            _picked!,
                            _alasan.text.trim(),
                          )),
                    child: const Text(
                      'Update Status',
                      style: TextStyle(fontWeight: AppFont.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusOption extends StatelessWidget {
  final _StatusStyle style;
  final bool enabled;
  final bool picked;
  final VoidCallback onTap;
  const _StatusOption({
    required this.style,
    required this.enabled,
    required this.picked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: enabled ? AppPalette.surface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: picked ? AppPalette.primary : const Color(0xFFE5E8EC),
                width: picked ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(style.icon, size: 20, color: style.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        style.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w700,
                          color: AppPalette.ink,
                        ),
                      ),
                      Text(
                        style.desc,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  picked
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: picked ? AppPalette.primary : AppPalette.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Sheet Filter ────────────────────────────────────────────────────────────

class _FilterSheet extends StatefulWidget {
  final _Filter initial;
  final bool dialog; // true: dialog tengah tanpa pilihan jenis tanggal
  const _FilterSheet({required this.initial, this.dialog = false});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _DateType _type = widget.initial.type;
  late String _preset = widget.initial.preset;
  late DateTimeRange? _range = widget.initial.range;
  final _fmt = DateFormat('dd/MM/yyyy');

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _quick(String p) {
    final t = _today;
    setState(() {
      _preset = p;
      _range = switch (p) {
        'Hari Ini' => DateTimeRange(start: t, end: t),
        'Minggu Ini' => DateTimeRange(
          start: t.subtract(Duration(days: t.weekday - 1)),
          end: t,
        ),
        'Bulan Ini' => DateTimeRange(
          start: DateTime(t.year, t.month, 1),
          end: t,
        ),
        _ => null,
      };
    });
  }

  Future<void> _pick(bool start) async {
    final cur = _range ?? DateTimeRange(start: _today, end: _today);
    final d = await showDatePicker(
      context: context,
      initialDate: start ? cur.start : cur.end,
      firstDate: DateTime(2020),
      lastDate: _today,
    );
    if (d == null) return;
    setState(() {
      _preset = 'Rentang';
      var s = start ? d : cur.start;
      var e = start ? cur.end : d;
      if (e.isBefore(s)) start ? e = s : s = e;
      _range = DateTimeRange(start: s, end: e);
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget quick(String p) {
      final active = _preset == p;
      return Expanded(
        child: InkWell(
          onTap: () => _quick(p),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppPalette.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppPalette.primary : const Color(0xFFDDE2E8),
              ),
            ),
            child: Text(
              p,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? AppFont.w700 : AppFont.w500,
                color: active ? AppPalette.primary : AppPalette.ink,
              ),
            ),
          ),
        ),
      );
    }

    Widget dateField(String label, DateTime? v, bool start) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pick(start),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDDE2E8)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppPalette.muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    v == null ? 'dd/mm/yyyy' : _fmt.format(v),
                    style: TextStyle(
                      fontSize: 13,
                      color: v == null ? AppPalette.muted : AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: widget.dialog
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, widget.dialog ? 6 : 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.dialog)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDE2E8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              if (!widget.dialog) ...[
                const Text(
                  'Jenis Tanggal',
                  style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<_DateType>(
                  initialValue: _type,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: _DateType.values
                      .map(
                        (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                      )
                      .toList(),
                  onChanged: (t) => setState(() => _type = t ?? _type),
                ),
                const SizedBox(height: 16),
              ],
              const Text(
                'Pilihan Cepat',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  quick('Semua'),
                  const SizedBox(width: 8),
                  quick('Hari Ini'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  quick('Minggu Ini'),
                  const SizedBox(width: 8),
                  quick('Bulan Ini'),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Pilih Rentang Tanggal',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  dateField('Tanggal Mulai', _range?.start, true),
                  const SizedBox(width: 12),
                  dateField('Tanggal Akhir', _range?.end, false),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppPalette.ink,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => setState(() {
                        _type = _DateType.created;
                        _preset = 'Semua';
                        _range = null;
                      }),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(
                        context,
                        _Filter(type: _type, range: _range, preset: _preset),
                      ),
                      child: const Text('Terapkan Filter'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
