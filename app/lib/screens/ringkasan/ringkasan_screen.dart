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

class _RingkasanScreenState extends State<RingkasanScreen> {
  late DateTimeRange _range;
  _Series _series = _Series.semua;
  int _tab = 0;
  RingkasanData? _data;
  bool _loading = true;
  String? _error;

  final _dayFmt = DateFormat('dd-MM-yy');
  final _apiFmt = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _range = DateTimeRange(start: today, end: today);
    _load();
  }

  Future<void> _load() async {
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
      if (!mounted) return;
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
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat ringkasan. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _openFilter() async {
    final picked = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(initial: _range),
    );
    if (picked == null || !mounted) return;
    setState(() => _range = picked);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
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
            icon: const Icon(Icons.tune_rounded),
            color: AppPalette.ink,
            onPressed: _openFilter,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppPalette.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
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
              label:
                  'Periode : ${_dayFmt.format(_range.start)} sampai ${_dayFmt.format(_range.end)}',
              onTap: _openFilter,
            ),
            const SizedBox(height: 14),
            if (_error != null && d == null)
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
                      child: d == null
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppPalette.primary,
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                right: 14,
                              ),
                              child: _Chart(points: d.chart, series: _series),
                            ),
                    ),
                    const SizedBox(height: 16),
                    _MetricGrid(k: d?.keuangan, loading: _loading && d == null),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Tabs(value: _tab, onChanged: (t) => setState(() => _tab = t)),
              const SizedBox(height: 12),
              if (d != null)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _tab == 0
                      ? _KeuanganDetail(key: const ValueKey(0), k: d.keuangan)
                      : _TransaksiDetail(
                          key: const ValueKey(1),
                          t: d.transaksi,
                        ),
                ),
              if (_loading && d != null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(color: AppPalette.primary),
                ),
            ],
          ],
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

class _PeriodBox extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PeriodBox({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E8EC)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              size: 18,
              color: AppPalette.muted,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppPalette.ink),
            ),
          ],
        ),
      ),
    ),
  );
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

void _explain(BuildContext context, String title, String body) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w700,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppPalette.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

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
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    loading ? 'Rp …' : _rp(value),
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

class _Tabs extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _Tabs({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String label) {
      final active = value == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? AppPalette.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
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

    return _Card(
      padding: const EdgeInsets.all(4),
      child: Row(children: [tab(0, 'Keuangan'), tab(1, 'Transaksi')]),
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
  const _KeuanganDetail({super.key, required this.k});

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
  const _TransaksiDetail({super.key, required this.t});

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

class _FilterSheet extends StatefulWidget {
  final DateTimeRange initial;
  const _FilterSheet({required this.initial});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late DateTime _start = widget.initial.start;
  late DateTime _end = widget.initial.end;
  final _fmt = DateFormat('dd/MM/yyyy');

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _quick(DateTime start) =>
      Navigator.pop(context, DateTimeRange(start: start, end: _today));

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: _today,
    );
    if (picked == null) return;
    setState(() {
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
    final today = _today;
    Widget quick(String label, DateTime start) => OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppPalette.ink,
        side: const BorderSide(color: Color(0xFFDDE2E8)),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () => _quick(start),
      child: Text(label),
    );
    Widget dateField(String label, DateTime value, bool isStart) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppPalette.ink),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _pick(isStart),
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

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const Text(
                'Pilihan Cepat',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: quick('Hari Ini', today)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: quick(
                      'Minggu Ini',
                      today.subtract(Duration(days: today.weekday - 1)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: quick(
                      'Bulan Ini',
                      DateTime(today.year, today.month, 1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(child: SizedBox()),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Pilih Rentang Tanggal',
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
              const SizedBox(height: 20),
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
                      onPressed: () => _quick(today),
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
                        DateTimeRange(start: _start, end: _end),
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
