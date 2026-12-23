import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/data/models/analisa_omset_model.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/shared/widgets/info_dialog.dart';

part 'widgets/analisa_omset_hero.dart';
part 'widgets/analisa_omset_summary.dart';
part 'widgets/analisa_omset_trend_chart.dart';
part 'widgets/analisa_omset_history.dart';
part 'widgets/analisa_omset_skeleton.dart';
part 'widgets/analisa_omset_format.dart';

const _bulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _shortMonth(String periode) {
  final parts = periode.split('-');
  final m = parts.length == 2 ? int.tryParse(parts[1]) ?? 0 : 0;
  return m >= 1 && m <= 12 ? _bulanSingkat[m - 1] : '-';
}

/// Analisa Omset: total omset per bulan beserta pertumbuhannya.
class AnalisaOmsetScreen extends StatefulWidget {
  final String token;
  final int months;

  const AnalisaOmsetScreen({super.key, required this.token, this.months = 12});

  @override
  State<AnalisaOmsetScreen> createState() => _AnalisaOmsetScreenState();
}

class _AnalisaOmsetScreenState extends State<AnalisaOmsetScreen> {
  // Cache memori: data dipakai ulang selama masih segar, supaya tidak
  // memanggil backend setiap layar ini dibuka.
  static const _cacheTtl = Duration(minutes: 5);
  static final Map<String, List<AnalisaOmsetItem>> _memCache = {};
  static final Map<String, DateTime> _memCacheAt = {};

  List<AnalisaOmsetItem> _items = [];
  bool _loading = true;
  String? _error;
  int _selected = 0; // indeks di _items (0 = bulan terbaru)

  StreamSubscription<AppEvent>? _eventSub;

  String get _url => '${ApiEndpoints.omsetGrowth}?months=${widget.months}';

  @override
  void initState() {
    super.initState();
    final cached = _memCache[_url];
    final at = _memCacheAt[_url];
    if (cached != null &&
        at != null &&
        DateTime.now().difference(at) < _cacheTtl) {
      _items = cached;
      _loading = false;
    } else {
      _fetch();
    }
    // Real-time: pesanan berubah lewat WebSocket, data omset ikut diperbarui
    // diam-diam (tanpa skeleton) supaya angka selalu sesuai.
    _eventSub = appEventBus.stream.listen((event) {
      if (event is OrderStatusChanged || event is OutletSwitched) {
        _memCacheAt.remove(_url);
        _fetch(silent: true);
      } else if (event is UserLoggedOut) {
        _memCache.clear();
        _memCacheAt.clear();
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final response = await ApiClient.getWithCache(_url, token: widget.token);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Kesalahan server');
      }
      final data = (body['data'] ?? {}) as Map<String, dynamic>;
      final list = (data['items'] as List? ?? [])
          .map((e) => AnalisaOmsetItem.fromJson(e as Map<String, dynamic>))
          .toList();
      // Buang bulan kosong sebelum transaksi pertama outlet (list terbaru di atas,
      // jadi cari indeks terakhir yang punya transaksi).
      var lastActive = -1;
      for (var i = 0; i < list.length; i++) {
        if (list[i].totalTransaksi > 0 || list[i].totalOmset > 0)
          lastActive = i;
      }
      if (lastActive >= 0) {
        list.removeRange(lastActive + 1, list.length);
      }
      _memCache[_url] = list;
      _memCacheAt[_url] = DateTime.now();
      if (!mounted) return;
      setState(() {
        _items = list;
        _selected = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Analisa Omset',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const _AnalisaOmsetSkeleton();
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppPalette.muted),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _fetch,
              child: const Text('Coba lagi'),
            ),
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Text(
              'Belum ada data omset.',
              style: TextStyle(color: AppPalette.muted),
            ),
          ),
        ],
      );
    }

    final selected = _items[_selected];
    final total = _items.fold<double>(0, (sum, i) => sum + i.totalOmset);
    final active = _items.where((i) => i.totalOmset > 0).length;
    final average = active == 0 ? 0.0 : total / active;
    final best = _items.reduce((a, b) => a.totalOmset >= b.totalOmset ? a : b);
    final maxValue = best.totalOmset;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _HeroCard(
          item: selected,
          isLatest: _selected == 0,
          showGrowth: _selected != _items.length - 1,
        ),
        const SizedBox(height: 28),
        _SectionTitle(
          title: 'Detail ${selected.label}',
          onInfo: () => showAnalisaOmsetDetailInfo(context),
        ),
        const SizedBox(height: 16),
        _MetricGrid(
          tiles: [
            _MetricTile(
              icon: Icons.receipt_long_rounded,
              color: AppPalette.primary,
              label: 'Per transaksi',
              value: CurrencyFormatter.formatToRupiah(
                selected.totalTransaksi == 0
                    ? 0
                    : selected.totalOmset / selected.totalTransaksi,
              ),
            ),
            _MetricTile(
              icon: Icons.pie_chart_rounded,
              color: const Color(0xFF0EA5E9),
              label: 'Kontribusi',
              value: total == 0
                  ? '0%'
                  : '${(selected.totalOmset / total * 100).round()}%',
            ),
            _MetricTile(
              icon: Icons.bar_chart_rounded,
              color: const Color(0xFF7C3AED),
              label: 'Rata-rata omset/bulan',
              value: CurrencyFormatter.formatToRupiah(average),
            ),
            _MetricTile(
              icon: Icons.swap_vert_rounded,
              color: const Color(0xFFF59E0B),
              label: 'Vs bulan lalu',
              value: _selected == _items.length - 1
                  ? '–'
                  : '${selected.growthNominal >= 0 ? '+' : '-'}${CurrencyFormatter.formatToRupiah(selected.growthNominal.abs())}',
            ),
          ],
        ),
        const SizedBox(height: 26),
        const _SectionTitle(title: 'Grafik omset'),
        const SizedBox(height: 12),
        _TrendChart(
          items: _items,
          selected: _selected,
          onSelect: (i) => setState(() => _selected = i),
        ),
        const SizedBox(height: 26),
        const _SectionTitle(title: 'Riwayat pertumbuhan'),
        const SizedBox(height: 12),
        for (var i = 0; i < _items.length; i++)
          _HistoryTile(
            item: _items[i],
            allItems: _items,
            index: i,
            maxValue: maxValue,
            showGrowth: i != _items.length - 1,
            selected: i == _selected,
            onTap: () => setState(() => _selected = i),
          ),
      ],
    );
  }
}
