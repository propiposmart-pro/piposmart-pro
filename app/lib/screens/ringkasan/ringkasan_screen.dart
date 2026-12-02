import 'dart:convert';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/api_client.dart';
import '../../core/utils/auth_storage.dart';
import '../../data/models/ringkasan_model.dart';
import '../../shared/widgets/currency_formatter.dart';
import '../../shared/widgets/custom_toast.dart';
import '../../shared/widgets/info_dialog.dart';

const _cPenjualan = Color(0xFF2F6FE4);
const _cPendapatan = AppPalette.success;
const _cPengeluaran = AppPalette.primary;

enum _Series { semua, pendapatan, pengeluaran, penjualan }

/// Halaman Ringkasan: grafik, kartu angka, dan rincian keuangan/transaksi
/// untuk periode terpilih (bawaan: hari ini). Dibuka dari beranda.
class RingkasanScreen extends StatefulWidget {
  const RingkasanScreen({super.key});

  @override
  State<RingkasanScreen> createState() => _RingkasanScreenState();
}

enum _Preset { today, week, month, custom }

DateTime _todayDate() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTimeRange _presetRange(_Preset p) {
  final today = _todayDate();
  return switch (p) {
    _Preset.week => DateTimeRange(
      start: today.subtract(Duration(days: today.weekday - 1)),
      end: today,
    ),
    _Preset.month => DateTimeRange(
      start: DateTime(today.year, today.month, 1),
      end: today,
    ),
    _ => DateTimeRange(start: today, end: today),
  };
}

String _presetLabel(_Preset p) => switch (p) {
  _Preset.today => 'Hari Ini',
  _Preset.week => 'Minggu Ini',
  _Preset.month => 'Bulan Ini',
  _Preset.custom => 'Rentang Tanggal',
};

/// Hasil sheet filter.
class _FilterResult {
  final _Preset preset;
  final DateTimeRange range;
  const _FilterResult(this.preset, this.range);
}

class _RingkasanScreenState extends State<RingkasanScreen> {
  _Preset _preset = _Preset.today;
  late DateTimeRange _range = _presetRange(_Preset.today);
  _Series _series = _Series.semua;
  int _tab = 0;
  RingkasanData? _data;
  bool _loading = true;
  String? _error;
  int _requestId = 0;

  final _rangeFmt = DateFormat('d MMM yyyy', 'id_ID');
  final _apiFmt = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.get(
        '/finance/ringkasan?start_date=${_apiFmt.format(_range.start)}'
        '&end_date=${_apiFmt.format(_range.end)}',
        token: AuthStorage.token,
      );
      final body = jsonDecode(res.body);
      // Abaikan respons lama bila filter sudah diganti lagi.
      if (!mounted || requestId != _requestId) return;
      if (res.statusCode == 200 && body['data'] is Map) {
        setState(() {
          _data = RingkasanData.fromJson(
            Map<String, dynamic>.from(body['data'] as Map),
          );
          _loading = false;
        });
      } else {
        setState(() {
          _error = body['message']?.toString() ?? 'Gagal memuat ringkasan';
          _loading = false;
        });
      }
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = 'Gagal memuat ringkasan. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  String get _rangeText {
    if (_range.start == _range.end) return _rangeFmt.format(_range.start);
    return '${_rangeFmt.format(_range.start)} – ${_rangeFmt.format(_range.end)}';
  }

  Future<void> _openFilter() async {
    final picked = await showModalBottomSheet<_FilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(preset: _preset, range: _range),
    );
    if (picked == null || !mounted) return;
    final changed = picked.preset != _preset || picked.range != _range;
    setState(() {
      _preset = picked.preset;
      _range = picked.range;
    });
    if (!changed) return;
    CustomToast.show(
      context,
      message: 'Menampilkan ${_presetLabel(_preset).toLowerCase()}',
      icon: Icons.event_available_rounded,
      duration: const Duration(seconds: 2),
    );
    _load();
  }

  void _setTab(int t) {
    if (t == _tab) return;
    setState(() {
      _tab = t;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final showSkeleton = _loading || d == null;
    final filtered = _preset != _Preset.today;
    return Scaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppPalette.ink,
          onPressed: () => Navigator.maybePop(context),
        ),
        actions: [
          IconButton(
            tooltip: 'Filter periode',
            onPressed: _openFilter,
            icon: Badge(
              isLabelVisible: filtered,
              smallSize: 8,
              backgroundColor: AppPalette.primary,
              child: Icon(
                Icons.tune_rounded,
                color: filtered ? AppPalette.primary : AppPalette.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppPalette.primary,
        onRefresh: _load,
        // SingleChildScrollView (bukan ListView): semua bagian selalu
        // ter-layout, sehingga posisi scroll tidak dikoreksi/melompat saat
        // pindah tab atau saat bagian atas dibangun ulang.
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            32 + MediaQuery.of(context).padding.bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ringkasan',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Lihat ringkasan transaksi secara detail',
                style: TextStyle(fontSize: 13, color: AppPalette.muted),
              ),
              const SizedBox(height: 14),
              _PeriodBox(
                preset: _presetLabel(_preset),
                range: _rangeText,
                loading: _loading,
                onTap: _openFilter,
              ),
              const SizedBox(height: 14),
              if (_error != null && !_loading)
                _ErrorBox(message: _error!, onRetry: _load)
              else ...[
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SeriesChips(
                        value: _series,
                        onChanged: (s) => setState(() => _series = s),
                      ),
                      const SizedBox(height: 12),
                      _Legend(series: _series),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 200,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: showSkeleton
                              ? const _ChartSkeleton(key: ValueKey('sk'))
                              : Padding(
                                  key: ValueKey(_range),
                                  padding: const EdgeInsets.only(
                                    top: 12,
                                    right: 14,
                                  ),
                                  child: _Chart(
                                    points: d.chart,
                                    series: _series,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _MetricGrid(k: d?.keuangan, loading: showSkeleton),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Tabs(value: _tab, onChanged: _setTab),
                const SizedBox(height: 12),
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: (e) {
                    final v = e.primaryVelocity ?? 0;
                    if (v < -250) _setTab(1);
                    if (v > 250) _setTab(0);
                  },
                  child: ClipRect(
                    child: showSkeleton
                        ? const _DetailSkeleton()
                        // Tinggi area mengikuti tab aktif dengan animasi
                        // (tanpa ruang kosong dan tanpa lompatan), isi tab
                        // digeser sesuai arah perpindahan.
                        : AnimatedSize(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  // Panel lama tidak ikut menentukan tinggi.
                                  for (final w in previous)
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: w,
                                    ),
                                  ?current,
                                ],
                              ),
                              transitionBuilder: (child, anim) {
                                final incoming =
                                    child.key == ValueKey('tab$_tab');
                                // Transaksi masuk dari kanan, Keuangan dari kiri.
                                final dir = _tab == 1 ? 1.0 : -1.0;
                                return SlideTransition(
                                  position: Tween(
                                    begin: Offset(incoming ? dir : -dir, 0),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: child,
                                );
                              },
                              child: _tab == 0
                                  ? KeyedSubtree(
                                      key: const ValueKey('tab0'),
                                      child: _KeuanganDetail(k: d.keuangan),
                                    )
                                  : KeyedSubtree(
                                      key: const ValueKey('tab1'),
                                      child: _TransaksiDetail(t: d.transaksi),
                                    ),
                            ),
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// --- Komponen umum ----------------------------------------------------------

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Card({required this.child, this.padding = const EdgeInsets.all(14)});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: AppShadows.cardSoft,
    ),
    child: child,
  );
}

/// Kotak periode yang jelas bisa diketuk: label preset, rentang tanggal, dan
/// tombol "Ubah". Menampilkan spinner kecil saat data periode baru dimuat.
class _PeriodBox extends StatelessWidget {
  final String preset;
  final String range;
  final bool loading;
  final VoidCallback onTap;
  const _PeriodBox({
    required this.preset,
    required this.range,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppPalette.primaryBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                size: 20,
                color: AppPalette.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preset,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w700,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    range,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(right: 10),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppPalette.primary,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ubah',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w700,
                      color: AppPalette.primary,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color: AppPalette.primary,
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

// --- Skeleton -------------------------------------------------------------------

class _Shimmer extends StatefulWidget {
  final Widget child;
  const _Shimmer({required this.child});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(
      begin: 0.45,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

class _Bone extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const _Bone({this.width, required this.height, this.radius = 6});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE6E9EE),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class _ChartSkeleton extends StatelessWidget {
  const _ChartSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _Shimmer(
    child: Padding(
      padding: const EdgeInsets.only(top: 12, right: 14, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Bone(width: 28, height: 8),
              _Bone(width: 28, height: 8),
              _Bone(width: 28, height: 8),
              _Bone(width: 28, height: 8),
              _Bone(width: 18, height: 8),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final h in const <double>[40, 70, 55, 110, 85, 140, 95])
                  _Bone(width: 14, height: h, radius: 4),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget section(int rows) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Bone(width: 110, height: 12),
            const SizedBox(height: 14),
            for (var i = 0; i < rows; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Bone(width: 150, height: 10),
                    _Bone(width: 60, height: 10),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    return _Shimmer(
      child: Column(children: [section(1), section(5), section(3)]),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBox({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => _Card(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded, color: AppPalette.muted, size: 32),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AppPalette.ink),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
          onPressed: onRetry,
          child: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

void _explain(BuildContext context, String title, String body) =>
    showInfoDialog(context, title: title, message: body);

String _rp(num v) => CurrencyFormatter.formatToRupiah(v);

String _compact(double v) {
  final a = v.abs();
  String s;
  if (a >= 1000000) {
    s = '${(v / 1000000).toStringAsFixed(a >= 10000000 ? 0 : 1)}jt';
  } else if (a >= 1000) {
    s = '${(v / 1000).toStringAsFixed(a >= 10000 ? 0 : 1)}rb';
  } else {
    s = v.toStringAsFixed(0);
  }
  return s
      .replaceAll('.0jt', 'jt')
      .replaceAll('.0rb', 'rb')
      .replaceAll('.', ',');
}

// --- Grafik -------------------------------------------------------------------

class _SeriesChips extends StatelessWidget {
  final _Series value;
  final ValueChanged<_Series> onChanged;
  const _SeriesChips({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const labels = {
      _Series.semua: 'Semua',
      _Series.pendapatan: 'Pendapatan',
      _Series.pengeluaran: 'Pengeluaran',
      _Series.penjualan: 'Penjualan',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: labels.entries.map((e) {
          final active = e.key == value;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => onChanged(e.key),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: active ? AppPalette.primarySoft : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active
                        ? AppPalette.primary
                        : const Color(0xFFDDE2E8),
                  ),
                ),
                child: Text(
                  e.value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? AppFont.w700 : AppFont.w500,
                    color: active ? AppPalette.primary : AppPalette.ink,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

List<(String, Color)> _activeSeries(_Series s) => switch (s) {
  _Series.semua => [
    ('Pendapatan', _cPendapatan),
    ('Pengeluaran', _cPengeluaran),
    ('Penjualan', _cPenjualan),
  ],
  _Series.pendapatan => [('Pendapatan', _cPendapatan)],
  _Series.pengeluaran => [('Pengeluaran', _cPengeluaran)],
  _Series.penjualan => [('Penjualan', _cPenjualan)],
};

class _Legend extends StatelessWidget {
  final _Series series;
  const _Legend({required this.series});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: 4,
    alignment: WrapAlignment.center,
    children: _activeSeries(series)
        .map(
          (e) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 10, height: 10, color: e.$2),
              const SizedBox(width: 5),
              Text(
                e.$1,
                style: const TextStyle(fontSize: 11, color: AppPalette.ink),
              ),
            ],
          ),
        )
        .toList(),
  );
}

class _Chart extends StatelessWidget {
  final List<RingkasanChartPoint> points;
  final _Series series;
  const _Chart({required this.points, required this.series});

  double _value(RingkasanChartPoint p, String name) => switch (name) {
    'Pendapatan' => p.pendapatan,
    'Pengeluaran' => p.pengeluaran,
    _ => p.penjualan,
  };

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada data pada periode ini',
          style: TextStyle(fontSize: 12, color: AppPalette.muted),
        ),
      );
    }
    final active = _activeSeries(series);
    double maxY = 0;
    for (final p in points) {
      for (final s in active) {
        maxY = math.max(maxY, _value(p, s.$1));
      }
    }
    // Sumbu Y selalu mulai dari 0 (nilai tidak pernah negatif).
    final niceMax = maxY <= 0 ? 10000.0 : _niceCeil(maxY * 1.1);
    final dateFmt = DateFormat('d MMM', 'id_ID');
    final labelEvery = math.max(1, (points.length / 4).ceil());

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: niceMax,
        minX: 0,
        maxX: math.max(1, points.length - 1).toDouble(),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: niceMax / 4,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: Color(0xFFEDEFF3), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: niceMax / 4,
              getTitlesWidget: (v, meta) => Text(
                _compact(v),
                style: const TextStyle(fontSize: 10, color: AppPalette.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                if (i < 0 || i >= points.length || v != i) {
                  return const SizedBox.shrink();
                }
                final isLast = i == points.length - 1;
                if (i % labelEvery != 0 && !isLast) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    dateFmt.format(points[i].date),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppPalette.muted,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppPalette.ink,
            tooltipBorderRadius: BorderRadius.circular(8),
            getTooltipItems: (spots) => spots
                .map(
                  (s) => LineTooltipItem(
                    _rp(s.y),
                    TextStyle(
                      color: s.bar.color ?? Colors.white,
                      fontSize: 11,
                      fontWeight: AppFont.w700,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        lineBarsData: active
            .map(
              (s) => LineChartBarData(
                color: s.$2,
                barWidth: 2.4,
                isCurved: false,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 3,
                    color: s.$2,
                    strokeWidth: 0,
                  ),
                ),
                spots: [
                  for (var i = 0; i < points.length; i++)
                    FlSpot(i.toDouble(), _value(points[i], s.$1)),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  static double _niceCeil(double v) {
    final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    final f = v / exp;
    final nice = f <= 1
        ? 1
        : f <= 2
        ? 2
        : f <= 4
        ? 4
        : f <= 5
        ? 5
        : 10;
    return nice * exp;
  }
}

// --- Kartu angka ----------------------------------------------------------------

class _MetricGrid extends StatelessWidget {
  final RingkasanKeuangan? k;
  final bool loading;
  const _MetricGrid({required this.k, required this.loading});

  @override
  Widget build(BuildContext context) {
    final v = k ?? const RingkasanKeuangan();
    Widget tile(String label, double value, Color color, String info) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _explain(context, label, info),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (loading)
                  const _Shimmer(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: _Bone(width: 96, height: 16),
                    ),
                  )
                else
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _rp(value),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: AppFont.w800,
                        color: color,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

    return Column(
      children: [
        Row(
          children: [
            tile(
              'Penjualan',
              v.penjualan,
              AppPalette.ink,
              'Total nilai nota yang dibuat pada periode ini, termasuk yang belum dibayar. Nota yang dibatalkan tidak dihitung.',
            ),
            const SizedBox(width: 10),
            tile(
              'Pengeluaran',
              v.totalPengeluaran,
              AppPalette.primary,
              'Pengeluaran operasional ditambah uang yang dikembalikan karena transaksi dibatalkan.',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(
              'Pendapatan Bersih',
              v.pendapatanBersih,
              AppPalette.success,
              'Pendapatan kotor dikurangi total pengeluaran.',
            ),
            const SizedBox(width: 10),
            tile(
              'Pendapatan Kotor',
              v.pendapatanKotor,
              AppPalette.primary,
              'Semua uang yang diterima pada periode ini: pembayaran transaksi ditambah top up deposit.',
            ),
          ],
        ),
      ],
    );
  }
}

// --- Tab rincian ------------------------------------------------------------------

/// Segmented tab dengan indikator yang bergeser ke tab aktif.
class _Tabs extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _Tabs({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const labels = ['Keuangan', 'Transaksi'];
    return _Card(
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: value == 0
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppPalette.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => onChanged(i),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: value == i
                                ? AppFont.w700
                                : AppFont.w500,
                            color: value == i
                                ? AppPalette.primary
                                : AppPalette.ink,
                          ),
                          child: Text(labels[i]),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _Section({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _Card(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w700,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 6),
          ...rows,
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final String? note;
  const _Row(this.label, this.value, {this.bold = false, this.note});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 12.5,
      color: AppPalette.ink,
      fontWeight: bold ? AppFont.w700 : AppFont.w400,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: style)),
              Text(value, style: style),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                note!,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  color: AppPalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KeuanganDetail extends StatelessWidget {
  final RingkasanKeuangan k;
  const _KeuanganDetail({required this.k});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Section(title: 'Penjualan', rows: [_Row('Penjualan', _rp(k.penjualan))]),
      _Section(
        title: 'Pendapatan',
        rows: [
          _Row('TR Lunas Langsung', _rp(k.lunasLangsung)),
          _Row('TR Pengambilan/Pelunasan', _rp(k.pelunasan)),
          _Row('TR DP (Down Payment)', _rp(k.dp)),
          _Row('TR Top Up Deposit', _rp(k.topUpDeposit)),
          _Row('Pendapatan Transaksi', _rp(k.pendapatanTransaksi)),
          _Row('Total Pendapatan Kotor', _rp(k.pendapatanKotor), bold: true),
        ],
      ),
      _Section(
        title: 'Piutang Penjualan',
        rows: [
          _Row('TR Belum Lunas', _rp(k.piutangBelumLunas)),
          _Row('TR Tagihan (Piutang)', _rp(k.piutangTagihan)),
          _Row(
            'TR Deposit',
            _rp(k.piutangDeposit),
            note:
                '*Dibayar dengan saldo deposit; uangnya sudah dihitung saat top up',
          ),
          _Row('Pendapatan yang akan didapat', _rp(k.akanDidapat), bold: true),
        ],
      ),
      _Section(
        title: 'Pengeluaran',
        rows: [
          _Row('Pengeluaran', _rp(k.pengeluaran)),
          _Row(
            'Pembatalan Transaksi',
            _rp(k.pembatalan),
            note: '*Uang yang sudah dibayar pada transaksi yang dibatalkan',
          ),
          _Row('Total Pengeluaran', _rp(k.totalPengeluaran)),
          _Row('Pendapatan Bersih', _rp(k.pendapatanBersih), bold: true),
        ],
      ),
    ],
  );
}

class _TransaksiDetail extends StatelessWidget {
  final RingkasanTransaksi t;
  const _TransaksiDetail({required this.t});

  String _n(int v) => '$v Transaksi';

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Section(
        title: 'Info Transaksi',
        rows: [
          _Row('Transaksi Reguler', _n(t.reguler)),
          _Row('Transaksi Lunas Dibatalkan', _n(t.lunasDibatalkan)),
          _Row('Transaksi Tidak Lunas', _n(t.tidakLunas)),
          _Row('Transaksi DP (Down Payment)', _n(t.dp)),
          _Row('Transaksi Deposit Satuan', _n(t.depositSatuan)),
          _Row('Transaksi Deposit Nominal', _n(t.depositNominal)),
          _Row('Total Transaksi', _n(t.total), bold: true),
        ],
      ),
      _Section(
        title: 'Deposit',
        rows: [_Row('Total Top Up Deposit', _n(t.topUpDeposit), bold: true)],
      ),
      _Section(
        title: 'Konsumen',
        rows: [
          _Row('TR Konsumen Baru', '${t.konsumenBaru} Konsumen'),
          _Row('TR Konsumen Lama', '${t.konsumenLama} Konsumen'),
        ],
      ),
    ],
  );
}

// --- Filter --------------------------------------------------------------------

/// Sheet filter periode. Pilihan cepat dan rentang tanggal hanya mengubah
/// pilihan di sheet; data baru dimuat setelah "Terapkan Filter".
class _FilterSheet extends StatefulWidget {
  final _Preset preset;
  final DateTimeRange range;
  const _FilterSheet({required this.preset, required this.range});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _Preset _preset = widget.preset;
  late DateTime _start = widget.range.start;
  late DateTime _end = widget.range.end;
  final _fmt = DateFormat('dd MMM yyyy', 'id_ID');

  void _choose(_Preset p) {
    final r = _presetRange(p);
    setState(() {
      _preset = p;
      _start = r.start;
      _end = r.end;
    });
  }

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: _todayDate(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppPalette.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _preset = _Preset.custom;
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_start.isAfter(_end)) _start = _end;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final days = _end.difference(_start).inDays + 1;

    Widget quick(_Preset p) {
      final active = _preset == p;
      return Expanded(
        child: InkWell(
          onTap: () => _choose(p),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: active ? AppPalette.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active ? AppPalette.primary : const Color(0xFFDDE2E8),
                width: active ? 1.6 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (active) ...[
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: AppPalette.primary,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  _presetLabel(p),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? AppFont.w700 : AppFont.w500,
                    color: active ? AppPalette.primary : AppPalette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget dateField(String label, DateTime value, bool isStart) {
      final active = _preset == _Preset.custom;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _pick(isStart),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: active
                        ? AppPalette.primary
                        : const Color(0xFFDDE2E8),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: active ? AppPalette.primary : AppPalette.muted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _fmt.format(value),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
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
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Periode',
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
              const Text(
                'Pilihan Cepat',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  quick(_Preset.today),
                  const SizedBox(width: 8),
                  quick(_Preset.week),
                  const SizedBox(width: 8),
                  quick(_Preset.month),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Atau Pilih Rentang Tanggal',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  dateField('Tanggal Mulai', _start, true),
                  const SizedBox(width: 12),
                  dateField('Tanggal Akhir', _end, false),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppPalette.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_presetLabel(_preset)} · $days hari dipilih',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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
                      onPressed: () => _choose(_Preset.today),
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
                        _FilterResult(
                          _preset,
                          DateTimeRange(start: _start, end: _end),
                        ),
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
