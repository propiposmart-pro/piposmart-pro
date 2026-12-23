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
import '../report/widgets/report_filter_action.dart';
import 'ringkasan_transaksi_detail_widget.dart';
import 'ringkasan_keuangan_detail_widget.dart';
import 'ringkasan_metric_grid_widget.dart';

part 'ringkasan_filter_sheet.dart';

const _cPenjualan = Color(0xFF2F6FE4);
const _cPendapatan = AppPalette.success;
const _cPengeluaran = AppPalette.primary;

enum _Series { semua, pendapatan, pengeluaran, penjualan }

/// Warna aksen chip dan legenda mengikuti seri: Pendapatan hijau,
/// Pengeluaran merah, Penjualan biru, Semua merah utama.
Color _seriesAccent(_Series s) => switch (s) {
  _Series.pendapatan => _cPendapatan,
  _Series.pengeluaran => _cPengeluaran,
  _Series.penjualan => _cPenjualan,
  _Series.semua => AppPalette.primary,
};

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
  _Series _series = _Series.penjualan;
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

  void _showMetricExplanations() {
    showInfoDialog(
      context,
      title: 'Penjelasan Ringkasan',
      message:
          '1. Penjualan\n'
          '   Total nilai seluruh nota atau transaksi yang dibuat '
          'selama periode yang dipilih.\n\n'
          '2. Pengeluaran\n'
          '   Total biaya operasional, pembelian, dan pengeluaran lain '
          'yang tercatat selama periode yang dipilih.\n\n'
          '3. Pendapatan Bersih\n'
          '   Hasil pendapatan setelah seluruh pengeluaran dikurangi dari '
          'pendapatan kotor. Nilai ini menunjukkan hasil bersih usaha.\n\n'
          '4. Pendapatan Kotor\n'
          '   Total penerimaan sebelum dikurangi pengeluaran, yang berasal '
          'dari pembayaran transaksi dan top up deposit selama periode '
          'yang dipilih.',
    );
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
          icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
          color: AppPalette.ink,
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Ringkasan Penjualan',
          style: TextStyle(
            fontSize: 22,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
        titleSpacing: 0,
        actions: [
          ReportFilterAction(onPressed: _openFilter, active: filtered),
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
              const SizedBox(height: 8),
              if (_error != null && !_loading)
                _ErrorBox(message: _error!, onRetry: _load)
              else ...[
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _SeriesChips(
                              value: _series,
                              onChanged: (s) => setState(() => _series = s),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Penjelasan metrik',
                            onPressed: _showMetricExplanations,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                            icon: const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppPalette.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 260,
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
                      RingkasanMetricGridWidget(
                        keuangan: d?.keuangan,
                        loading: showSkeleton,
                        onInfo: _explain,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [],
                      ),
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
                                      child: RingkasanKeuanganDetailWidget(
                                        keuangan: d.keuangan,
                                      ),
                                    )
                                  : KeyedSubtree(
                                      key: const ValueKey('tab1'),
                                      child: RingkasanTransaksiDetailWidget(
                                        transaksi: d.transaksi,
                                      ),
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
      _Series.pendapatan: 'Pendapatan',
      _Series.pengeluaran: 'Pengeluaran',
      _Series.penjualan: 'Penjualan',
    };
    return Row(
      children: [
        for (final e in labels.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _chip(e.value, e.key == value, _seriesAccent(e.key), () {
                onChanged(e.key);
              }),
            ),
          ),
      ],
    );
  }

  Widget _chip(String label, bool active, Color accent, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: active ? accent.withValues(alpha: 0.12) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? accent : const Color(0xFFDDE2E8)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? AppFont.w700 : AppFont.w500,
              color: active ? accent : AppPalette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

// Semua menampilkan ketiga seri; chip lain menampilkan satu seri.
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
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final e in _activeSeries(series)) ...[
          if (e != _activeSeries(series).first) const SizedBox(width: 14),
          Container(width: 10, height: 10, color: e.$2),
          const SizedBox(width: 5),
          Text(
            e.$1,
            maxLines: 1,
            style: const TextStyle(fontSize: 12, color: AppPalette.ink),
          ),
        ],
      ],
    ),
  );
}

class _Chart extends StatefulWidget {
  final List<RingkasanChartPoint> points;
  final _Series series;
  const _Chart({required this.points, required this.series});

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  /// Titik yang sedang menampilkan nominal (tap sekali, tetap tampil).
  int? _tipIndex;

  double _value(RingkasanChartPoint p, String name) => switch (name) {
    'Pendapatan' => p.pendapatan,
    'Pengeluaran' => p.pengeluaran,
    _ => p.penjualan,
  };

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final series = widget.series;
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

    final spotsPerSeries = [
      for (final s in active)
        [
          for (var i = 0; i < points.length; i++)
            FlSpot(i.toDouble(), _value(points[i], s.$1)),
        ],
    ];
    final bars = [
      for (var k = 0; k < active.length; k++)
        // Titik akhir hanya bila satu seri; kalau banyak, titiknya menumpuk.
        _seriesLine(
          active[k].$2,
          spotsPerSeries[k],
          active.length == 1 ? points.length - 1 : -1,
          // Area gradasi hanya untuk satu seri, supaya tidak menumpuk.
          fill: active.length == 1,
        ),
    ];

    // Garis dengan area gradasi di bawahnya, di atas kartu putih.
    return SizedBox(
      height: 230,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 8, 4),
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (d) {
              final n = points.length;
              if (n == 0) return;
              // Area plot: setelah label sumbu kiri (padding 2 + 44) sampai tepi kanan (8).
              const plotLeft = 46.0;
              final plotWidth = math.max(1.0, box.maxWidth - plotLeft - 8);
              final frac = ((d.localPosition.dx - plotLeft) / plotWidth).clamp(
                0.0,
                1.0,
              );
              final idx = n <= 1 ? 0 : (frac * (n - 1)).round();
              setState(() => _tipIndex = idx == _tipIndex ? null : idx);
            },
            child: LineChart(
              LineChartData(
                showingTooltipIndicators:
                    _tipIndex == null ||
                        bars.isEmpty ||
                        _tipIndex! >= bars.first.spots.length
                    ? const []
                    : [
                        ShowingTooltipIndicators([
                          LineBarSpot(
                            bars.first,
                            0,
                            bars.first.spots[_tipIndex!],
                          ),
                        ]),
                      ],
                minX: 0,
                maxX: math.max(1, points.length - 1).toDouble(),
                minY: 0,
                maxY: niceMax,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: niceMax / 4,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: Color(0xFFEEF1F5), strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: niceMax / 4,
                      getTitlesWidget: (v, meta) => Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Text(
                          _compact(v),
                          maxLines: 1,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: AppFont.w600,
                            color: AppPalette.muted,
                          ),
                        ),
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
                        if (v != i || i < 0 || i >= points.length) {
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
                  // Tap sekali menampilkan nominal dan tetap tampil; tap lagi menutupnya.
                  handleBuiltInTouches: false,
                  touchSpotThreshold: 1000,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFFEEF2F7),
                    tooltipBorderRadius: BorderRadius.circular(8),
                    tooltipMargin: 24,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        LineTooltipItem(
                          '${dateFmt.format(points[s.spotIndex].date)}\n',
                          const TextStyle(
                            color: AppPalette.muted,
                            fontSize: 10,
                            fontWeight: AppFont.w600,
                          ),
                          children: [
                            TextSpan(
                              text: '${active[s.barIndex].$1}: ${_rp(s.y)}',
                              style: TextStyle(
                                color: AppPalette.ink,
                                fontSize: 11,
                                fontWeight: AppFont.w700,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    for (var i = 0; i < points.length; i++)
                      VerticalLine(
                        x: i.toDouble(),
                        color: active.first.$2.withValues(alpha: 0.5),
                        strokeWidth: 1,
                        dashArray: [4, 4],
                      ),
                  ],
                ),
                lineBarsData: bars,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static LineChartBarData _seriesLine(
    Color color,
    List<FlSpot> spots,
    int lastIndex, {
    bool fill = true,
  }) => LineChartBarData(
    spots: spots,
    isCurved: true,
    curveSmoothness: 0.25,
    color: color,
    barWidth: 2.4,
    isStrokeCapRound: true,
    dotData: FlDotData(
      show: true,
      getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
        radius: 3.5,
        color: Colors.white,
        strokeWidth: 2,
        strokeColor: color,
      ),
    ),
    belowBarData: BarAreaData(
      show: fill,
      gradient: LinearGradient(
        colors: [
          color.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    ),
  );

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
