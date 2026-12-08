import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_data.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';

enum _Periode { harian, mingguan, bulanan, kustom }

final _rp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);
final _ymd = DateFormat('yyyy-MM-dd');
final _dmy = DateFormat('d MMM yyyy', 'id_ID');

class LaporanKeuntunganScreen extends StatefulWidget {
  final String token;
  const LaporanKeuntunganScreen({super.key, required this.token});

  @override
  State<LaporanKeuntunganScreen> createState() =>
      _LaporanKeuntunganScreenState();
}

class _LaporanKeuntunganScreenState extends State<LaporanKeuntunganScreen> {
  _Periode _periode = _Periode.bulanan;
  late DateTime _start;
  late DateTime _end;
  KeuntunganData? _data;
  double? _prevNet;
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _applyPeriode(_Periode.bulanan);
    _load();
  }

  void _applyPeriode(_Periode p) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _periode = p;
    switch (p) {
      case _Periode.harian:
        _start = today;
        _end = today;
      case _Periode.mingguan:
        _start = today.subtract(Duration(days: today.weekday - 1));
        _end = today;
      case _Periode.bulanan:
        _start = DateTime(today.year, today.month, 1);
        _end = today;
      case _Periode.kustom:
        break;
    }
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final days = _end.difference(_start).inDays + 1;
      final prevEnd = _start.subtract(const Duration(days: 1));
      final prevStart = prevEnd.subtract(Duration(days: days - 1));
      final results = await Future.wait([
        loadKeuntungan(
          token: widget.token,
          start: _ymd.format(_start),
          end: _ymd.format(_end),
        ),
        loadKeuntungan(
          token: widget.token,
          start: _ymd.format(prevStart),
          end: _ymd.format(prevEnd),
        ).then<KeuntunganData?>((v) => v).catchError((_) => null),
      ]);
      if (!mounted || seq != _seq) return;
      setState(() {
        _data = results[0];
        _prevNet = results[1]?.pendapatanBersih;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String get _periodLabel => _start == _end
      ? _dmy.format(_start)
      : '${_dmy.format(_start)} - ${_dmy.format(_end)}';

  Future<void> _openFilter() async {
    final r = await showModalBottomSheet<(_Periode, DateTime, DateTime)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterSheet(periode: _periode, start: _start, end: _end),
    );
    if (r == null) return;
    _periode = r.$1;
    if (r.$1 == _Periode.kustom) {
      _start = r.$2;
      _end = r.$3;
    } else {
      _applyPeriode(r.$1);
    }
    _load();
  }

  Future<void> _showExport() async {
    if (_data == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReportDownloadSheet(
        isExporting: _exporting,
        description: 'Download laporan keuntungan sesuai periode aktif.',
        onExportPdf: () {
          Navigator.of(ctx).pop();
          _export(pdf: true);
        },
        onExportExcel: () {
          Navigator.of(ctx).pop();
          _export(pdf: false);
        },
      ),
    );
  }

  ReportPdfDocument _buildDocument(Uint8List? logo) {
    final d = _data!;
    final outlet = context.read<AppProvider>().outlet;
    String rp(num v) => ReportExportBuilder.formatRupiah(v);
    final bersihNegatif = d.pendapatanBersih < 0;
    return ReportPdfDocument(
      title: 'Laporan Keuntungan',
      subtitle: outlet?.nama ?? 'Outlet',
      periodLabel: _periodLabel,
      generatedAtLabel: DateFormat(
        'd MMM yyyy HH:mm',
        'id_ID',
      ).format(DateTime.now()),
      primaryValue: rp(d.pendapatanBersih),
      primaryCaption: 'Pendapatan Bersih',
      logoBytes: logo,
      metrics: [
        ReportPdfMetric(
          title: 'Pendapatan Kotor',
          value: rp(d.pendapatanKotor),
          background: PdfColors.green50,
          accent: PdfColors.green700,
        ),
        ReportPdfMetric(
          title: 'Beban Operasional',
          value: rp(d.bebanOperasional),
          background: PdfColors.orange50,
          accent: PdfColors.orange700,
        ),
        ReportPdfMetric(
          title: 'Pembatalan',
          value: rp(d.pembatalan),
          background: PdfColors.red50,
          accent: PdfColors.red700,
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Ringkasan',
          headers: const ['Keterangan', 'Nilai'],
          rows: [
            ['Total Transaksi', '${d.totalTransaksi}'],
            ['Transaksi Selesai', '${d.transaksiSelesai}'],
            ['Transaksi Belum Lunas', '${d.transaksiBelumLunas}'],
            ['Piutang DP', rp(d.piutangDp)],
            ['Piutang Belum Lunas', rp(d.piutangBelumLunas)],
            ['Total Piutang', rp(d.piutangTotal)],
            ['Top Up Deposit', rp(d.topUpDeposit)],
            ['Total Pendapatan Kotor', rp(d.pendapatanKotor)],
            ['Total Beban Operasional', rp(d.bebanOperasional)],
            ['Total Pembatalan Transaksi', rp(d.pembatalan)],
            [
              bersihNegatif ? 'Kerugian Bersih' : 'Pendapatan Bersih',
              rp(d.pendapatanBersih),
            ],
          ],
        ),
        ReportPdfTable(
          title: 'Pendapatan Dari Penjualan',
          subtitle: 'Per metode pembayaran',
          headers: const ['Metode Pembayaran', 'Nominal'],
          rows: d.metode.isEmpty
              ? [
                  ['-', '-'],
                ]
              : [
                  for (final m in d.metode) [m.nama, rp(m.total)],
                ],
        ),
      ],
    );
  }

  Future<void> _export({required bool pdf}) async {
    if (_exporting || _data == null) return;
    setState(() => _exporting = true);
    try {
      final logo = await ReportExportService.loadLogoBytes();
      final doc = _buildDocument(logo);
      final name =
          'laporan_keuntungan_${ReportExportBuilder.formatFileDate(_ymd.format(_start))}_sd_${ReportExportBuilder.formatFileDate(_ymd.format(_end))}';
      if (!mounted) return;
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: doc,
          fileName: '$name.pdf',
          shareTitle: 'Laporan Keuntungan $_periodLabel',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: doc,
          fileName: '$name.xlsx',
          shareTitle: 'Laporan Keuntungan $_periodLabel',
        );
      }
    } catch (e) {
      if (mounted) {
        CustomToast.show(
          context,
          message:
              'Gagal export: ${e.toString().replaceFirst('Exception: ', '')}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F7FB),
        foregroundColor: AppPalette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Laporan Keuntungan',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          IconButton(
            onPressed: _exporting || _data == null ? null : _showExport,
            icon: const Icon(
              Icons.description_outlined,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'keuntungan_filter_fab',
        backgroundColor: AppPalette.primary,
        foregroundColor: Colors.white,
        onPressed: _openFilter,
        child: const Icon(Icons.tune_rounded),
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    final d = _data;
    if (d == null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Center(
            child: _loading
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Text(
                          _error ?? 'Tidak ada data',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    }
    final prev = _prevNet;
    double? pct;
    if (prev != null && prev != 0) {
      pct = (d.pendapatanBersih - prev) / prev.abs() * 100;
    }
    final kotor = d.pendapatanKotor;
    final margin = kotor > 0
        ? (d.pendapatanBersih / kotor).clamp(0.0, 1.0)
        : 0.0;
    final selesai = d.totalTransaksi > 0
        ? d.transaksiSelesai / d.totalTransaksi
        : 0.0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: [
        _Hero(value: d.pendapatanBersih, data: d, loading: _loading, pct: pct),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _RingCard(
                progress: selesai,
                color: AppPalette.primary,
                center: '${d.transaksiSelesai}',
                label: 'Transaksi Selesai',
                caption: 'dari ${d.totalTransaksi} transaksi',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _RingCard(
                progress: margin.toDouble(),
                color: const Color(0xFF7C4DFF),
                center: '${(margin * 100).round()}%',
                label: 'Margin Bersih',
                caption: 'dari pendapatan kotor',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniTile(
                label: 'Pendapatan Kotor',
                value: _rp.format(d.pendapatanKotor),
                icon: Icons.south_west_rounded,
                color: AppPalette.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniTile(
                label: 'Beban Operasional',
                value: _rp.format(d.bebanOperasional),
                icon: Icons.north_east_rounded,
                color: const Color(0xFFFF8A1F),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _MiniTile(
          label: 'Total Pembatalan Transaksi',
          value: _rp.format(d.pembatalan),
          icon: Icons.block_rounded,
          color: AppPalette.danger,
          wide: true,
        ),
        const SizedBox(height: 18),
        _Section(
          title: 'Transaksi',
          icon: Icons.receipt_long_rounded,
          color: const Color(0xFF3B82F6),
          rows: [
            _Row('Total Transaksi', '${d.totalTransaksi}'),
            _Row('Transaksi Selesai', '${d.transaksiSelesai}'),
            _Row('Transaksi Belum Lunas', '${d.transaksiBelumLunas}'),
          ],
        ),
        _Section(
          title: 'Piutang Penjualan',
          subtitle: 'Pendapatan belum diterima',
          icon: Icons.hourglass_bottom_rounded,
          color: const Color(0xFFFF8A1F),
          rows: [
            _Row('Total Piutang DP', _rp.format(d.piutangDp)),
            _Row('Belum Lunas', _rp.format(d.piutangBelumLunas)),
            _Row('Total', _rp.format(d.piutangTotal), bold: true),
          ],
        ),
        _Section(
          title: 'Top Up Deposit',
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFF7C4DFF),
          rows: [_Row('Total Top Up', _rp.format(d.topUpDeposit))],
        ),
        _Section(
          title: 'Pendapatan Dari Penjualan',
          subtitle: 'Per metode pembayaran',
          icon: Icons.payments_rounded,
          color: AppPalette.success,
          rows: d.metode.isEmpty
              ? [const _Row('Belum ada pembayaran', '-')]
              : [for (final m in d.metode) _Row(m.nama, _rp.format(m.total))],
        ),
      ],
    );
  }
}

BoxDecoration _cardDeco() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(22),
  boxShadow: const [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ],
);

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color.withValues(alpha: 0.14);
    canvas.drawArc(rect, 0, 6.2832, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -1.5708, 6.2832 * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.progress != progress || o.color != color;
}

class _RingCard extends StatelessWidget {
  final double progress;
  final Color color;
  final String center;
  final String label;
  final String caption;
  const _RingCard({
    required this.progress,
    required this.color,
    required this.center,
    required this.label,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: _cardDeco(),
      child: Column(
        children: [
          SizedBox(
            width: 92,
            height: 92,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => CustomPaint(
                painter: _RingPainter(v, color),
                child: Center(
                  child: Text(
                    center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppPalette.ink,
            ),
          ),
          Text(
            caption,
            style: const TextStyle(fontSize: 11, color: AppPalette.muted),
          ),
        ],
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool wide;
  const _MiniTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.wide = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconBox = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 18, color: color),
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: AppPalette.muted),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
      ],
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(),
      child: Row(
        children: [
          iconBox,
          const SizedBox(width: 10),
          Expanded(child: texts),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final double value;
  final KeuntunganData data;
  final bool loading;
  final double? pct;
  const _Hero({
    required this.value,
    required this.data,
    required this.loading,
    required this.pct,
  });

  @override
  Widget build(BuildContext context) {
    final kotor = data.pendapatanKotor;
    final bersih = value < 0 ? 0.0 : value;
    final segs = <(String, double, Color)>[
      ('Bersih', bersih, Colors.white),
      ('Beban', data.bebanOperasional, const Color(0xFFFFC857)),
      ('Batal', data.pembatalan, const Color(0xFFFF9DB0)),
    ];
    final total = segs.fold<double>(0, (a, e) => a + e.$2);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppPalette.primaryDeep, AppPalette.primary],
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
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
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
                          Icons.savings_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          value < 0 ? 'Kerugian Bersih' : 'Pendapatan Bersih',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (pct != null) _HeroTrend(pct: pct!),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AnimatedOpacity(
                    opacity: loading ? 0.5 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _rp.format(value),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'dari pendapatan kotor ${_rp.format(kotor)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 10,
                      child: total <= 0
                          ? Container(color: Colors.white24)
                          : Row(
                              children: [
                                for (final e in segs)
                                  if (e.$2 > 0)
                                    Expanded(
                                      flex: (e.$2 / total * 1000).round().clamp(
                                        1,
                                        1000,
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 2),
                                        color: e.$3,
                                      ),
                                    ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final e in segs)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: e.$3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    e.$1,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _rp.format(e.$2),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroTrend extends StatelessWidget {
  final double pct;
  const _HeroTrend({required this.pct});

  @override
  Widget build(BuildContext context) {
    final up = pct >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 15,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '${up ? '+' : ''}${pct.toStringAsFixed(1)}%',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _Row {
  final String label;
  final String value;
  final bool bold;
  const _Row(this.label, this.value, {this.bold = false});
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final List<_Row> rows;
  const _Section({
    required this.title,
    required this.icon,
    required this.rows,
    required this.color,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F2F6)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].label,
                      style: TextStyle(
                        fontSize: 13,
                        color: rows[i].bold ? AppPalette.ink : AppPalette.muted,
                        fontWeight: rows[i].bold
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    rows[i].value,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final _Periode periode;
  final DateTime start;
  final DateTime end;
  const _FilterSheet({
    required this.periode,
    required this.start,
    required this.end,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late _Periode _p = widget.periode;
  late DateTime _s = widget.start;
  late DateTime _e = widget.end;

  Future<void> _pick(bool start) async {
    final r = await showDatePicker(
      context: context,
      initialDate: start ? _s : _e,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppPalette.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (r == null) return;
    setState(() {
      _p = _Periode.kustom;
      if (start) {
        _s = r;
        if (_e.isBefore(_s)) _e = _s;
      } else {
        _e = r;
        if (_s.isAfter(_e)) _s = _e;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const labels = {
      _Periode.harian: 'Harian',
      _Periode.mingguan: 'Mingguan',
      _Periode.bulanan: 'Bulanan',
    };
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E3EA),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Filter Laporan',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final e in labels.entries) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _p = e.key;
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        _e = today;
                        _s = switch (e.key) {
                          _Periode.harian => today,
                          _Periode.mingguan => today.subtract(
                            Duration(days: today.weekday - 1),
                          ),
                          _ => DateTime(today.year, today.month, 1),
                        };
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _p == e.key
                              ? AppPalette.primary
                              : AppPalette.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _p == e.key
                                ? Colors.white
                                : AppPalette.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (e.key != _Periode.bulanan) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _dateBox('Tanggal Mulai', _s, () => _pick(true)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateBox('Tanggal Akhir', _e, () => _pick(false)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.primary,
                      side: const BorderSide(color: AppPalette.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      final now = DateTime.now();
                      Navigator.pop(context, (
                        _Periode.bulanan,
                        DateTime(now.year, now.month, 1),
                        now,
                      ));
                    },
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
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, (_p, _s, _e)),
                    child: const Text('Terapkan Filter'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateBox(String label, DateTime d, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppPalette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFEDEFF3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppPalette.muted),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _dmy.format(d),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: AppPalette.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
