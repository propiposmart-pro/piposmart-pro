import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/permission_provider.dart';
import 'package:piposmart_pro/screens/settings/printer/kelolah_permission.dart';
import 'package:piposmart_pro/providers/setting_nota_provider.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_data.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_kategori_detail_screen.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_ring_card.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_mini_tile.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_row.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_section.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_filter_sheet.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_report_skeleton.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_receipt_sheet.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_thermal_text.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

class LaporanKeuntunganScreen extends StatefulWidget {
  final String token;
  const LaporanKeuntunganScreen({super.key, required this.token});

  @override
  State<LaporanKeuntunganScreen> createState() =>
      _LaporanKeuntunganScreenState();
}

class _LaporanKeuntunganScreenState extends State<LaporanKeuntunganScreen> {
  KeuntunganPeriode _periode = KeuntunganPeriode.harian;
  late DateTime _start;
  late DateTime _end;
  KeuntunganData? _data;
  double? _prevNet;
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  int _seq = 0;
  StreamSubscription<AppEvent>? _eventSub;
  Timer? _refreshDebounce;

  @override
  void initState() {
    super.initState();
    _applyPeriode(KeuntunganPeriode.harian);
    _load();
    // Real-time: perubahan pesanan, pengeluaran, deposit, atau outlet
    // memuat ulang angka keuntungan tanpa menampilkan loader penuh.
    _eventSub = appEventBus.stream.listen((event) {
      if (event is OrderStatusChanged ||
          event is ExpenseChanged ||
          event is DepositChanged ||
          event is OutletSwitched) {
        _refreshDebounce?.cancel();
        _refreshDebounce = Timer(const Duration(milliseconds: 500), () {
          if (mounted) _load(silent: true);
        });
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _refreshDebounce?.cancel();
    super.dispose();
  }

  void _applyPeriode(KeuntunganPeriode p) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _periode = p;
    switch (p) {
      case KeuntunganPeriode.harian:
        _start = today;
        _end = today;
      case KeuntunganPeriode.mingguan:
        _start = today.subtract(Duration(days: today.weekday - 1));
        _end = today;
      case KeuntunganPeriode.bulanan:
        _start = DateTime(today.year, today.month, 1);
        _end = today;
      case KeuntunganPeriode.kustom:
        break;
    }
  }

  Future<void> _load({bool silent = false}) async {
    final seq = ++_seq;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final days = _end.difference(_start).inDays + 1;
      final prevEnd = _start.subtract(const Duration(days: 1));
      final prevStart = prevEnd.subtract(Duration(days: days - 1));
      final results = await Future.wait([
        loadKeuntungan(
          token: widget.token,
          start: keuntunganYmd.format(_start),
          end: keuntunganYmd.format(_end),
        ),
        loadKeuntungan(
          token: widget.token,
          start: keuntunganYmd.format(prevStart),
          end: keuntunganYmd.format(prevEnd),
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
      ? keuntunganDmy.format(_start)
      : '${keuntunganDmy.format(_start)} - ${keuntunganDmy.format(_end)}';

  Future<void> _openFilter() async {
    final r =
        await showModalBottomSheet<(KeuntunganPeriode, DateTime, DateTime)>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => KeuntunganFilterSheet(
            periode: _periode,
            start: _start,
            end: _end,
          ),
        );
    if (r == null) return;
    _periode = r.$1;
    if (r.$1 == KeuntunganPeriode.kustom) {
      _start = r.$2;
      _end = r.$3;
    } else {
      _applyPeriode(r.$1);
    }
    _load();
  }

  Future<void> _showExport() async {
    if (blockExportIfExpired(context)) return;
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

  /// Susun dokumen PDF dengan urutan bagian sama seperti tampilan layar
  /// (Transaksi, Piutang, Top Up, Pendapatan dari Penjualan, lalu Pendapatan Kotor,
  /// Beban Operasional, Pembatalan, dan Pendapatan Bersih/Net Profit).
  ReportPdfDocument _buildDocument(Uint8List? logo) {
    final d = _data!;
    String rp(num v) => ReportExportBuilder.formatRupiah(v);
    final metodeTop5 =
        (d.metode.toList()..sort((a, b) => b.total.compareTo(a.total)))
            .take(5)
            .toList();
    final bersihNegatif = d.pendapatanBersih < 0;
    return ReportPdfDocument(
      landscape: true,
      title: 'Laporan Keuntungan',
      subtitle: '',
      periodLabel: _periodLabel,
      rangeLabel: ReportExportBuilder.formatDateRange(_start, _end),
      generatedAtLabel: DateFormat(
        'd MMMM yyyy',
        'id_ID',
      ).format(DateTime.now()),
      primaryValue: rp(d.pendapatanBersih),
      primaryCaption: bersihNegatif ? 'Kerugian Bersih' : 'Pendapatan Bersih',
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
      conclusion: ReportPdfConclusion(
        label: bersihNegatif ? 'Kerugian Bersih' : 'Pendapatan Bersih',
        value: rp(d.pendapatanBersih),
        marginLabel: 'Margin Keuntungan',
        marginValue: d.pendapatanKotor > 0
            ? '${(d.pendapatanBersih / d.pendapatanKotor * 100).round()}%'
            : '0%',
      ),
      disclaimers: const [
        'Laporan ini dibuat otomatis oleh sistem Piposmart berdasarkan data transaksi dan pengeluaran yang tercatat pada periode yang terkait.',
        'Pendapatan bersih dihitung dari pendapatan kotor dikurangi beban operasional. Nota yang dibatalkan sudah tidak termasuk pendapatan kotor sehingga tidak dikurangkan lagi. Belum memperhitungkan pajak atau penyesuaian akuntansi lainnya.',
        'Piutang yang belum terealisasi tidak termasuk dalam pendapatan bersih.',
        'Laporan ini bersifat rahasia dan hanya ditujukan untuk kebutuhan internal usaha.',
      ],
      tables: [
        if (d.harian.isNotEmpty)
          ReportPdfTable(
            title: 'Rincian Harian',
            subtitle: 'Pendapatan, pengeluaran, dan laba rugi per tanggal.',
            headers: const [
              'Tanggal',
              'Pendapatan',
              'Pengeluaran',
              'Laba/Rugi',
            ],
            rows: [
              for (final row in d.harian)
                [
                  ReportExportBuilder.formatTableDate(row['date']),
                  rp((row['income'] ?? 0) as num),
                  rp((row['expense'] ?? 0) as num),
                  rp((row['laba_rugi'] ?? 0) as num),
                ],
            ],
          ),
        ReportPdfTable(
          title: 'Rincian Keuntungan',
          headers: const ['Keterangan', 'Nilai'],
          rows: [
            ['Total Transaksi', '${d.totalTransaksi}'],
            ['Transaksi Lunas', '${d.transaksiSelesai}'],
            ['Transaksi Belum Lunas', '${d.transaksiBelumLunas}'],
            ['Piutang (Sisa DP)', rp(d.piutangDp)],
            ['Piutang (Belum Lunas)', rp(d.piutangBelumLunas)],
            ['Total Piutang Penjualan', rp(d.piutangTotal)],
            ['Total Top Up Deposit', rp(d.topUpDeposit)],
            for (final m in metodeTop5) ['Metode ${m.nama}', rp(m.total)],
            ['Total Pendapatan Kotor', rp(d.pendapatanKotor)],
            ['Total Beban Operasional', rp(d.bebanOperasional)],
            ['Total Pembatalan Transaksi', rp(d.pembatalan)],
            [
              bersihNegatif
                  ? 'Kerugian Bersih'
                  : 'Pendapatan Bersih/Net Profit',
              rp(d.pendapatanBersih),
            ],
          ],
        ),
      ],
    );
  }

  Future<void> _showReceipt() async {
    if (_data == null) return;
    final outletName = context.read<AppProvider>().outlet?.nama ?? 'Outlet';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => KeuntunganReceiptSheet(
        title: 'Laporan Keuntungan',
        subtitle: outletName,
        periodLabel: _periodLabel,
        sections: _receiptSections(),
        captureKey: _receiptKey,
        onPrint: () {
          Navigator.of(ctx).pop();
          _printReport();
        },
        onWhatsApp: () async {
          // Ambil gambar dulu selagi sheet masih tampil, baru ditutup.
          final bytes = await _captureReceiptPng();
          if (ctx.mounted) Navigator.of(ctx).pop();
          if (bytes != null) await _shareReceiptImage(bytes, outletName);
        },
      ),
    );
  }

  /// Bagian struk: urutan dan isi sama dengan export PDF.
  List<KeuntunganReceiptSection> _receiptSections() {
    final d = _data!;
    String rp(num v) => ReportExportBuilder.formatRupiah(v);
    final bersihNegatif = d.pendapatanBersih < 0;
    return [
      KeuntunganReceiptSection('RINGKASAN TRANSAKSI', [
        KeuntunganReceiptRow('Total Transaksi', '${d.totalTransaksi}'),
        KeuntunganReceiptRow('Transaksi Lunas', '${d.transaksiSelesai}'),
        KeuntunganReceiptRow(
          'Transaksi Belum Lunas',
          '${d.transaksiBelumLunas}',
        ),
      ]),
      KeuntunganReceiptSection('PIUTANG', [
        KeuntunganReceiptRow('Total Piutang (Sisa DP)', rp(d.piutangDp)),
        KeuntunganReceiptRow(
          'Total Piutang (Belum Lunas)',
          rp(d.piutangBelumLunas),
        ),
        KeuntunganReceiptRow(
          'Total Piutang Penjualan',
          rp(d.piutangTotal),
          bold: true,
        ),
      ], note: 'Tidak mempengaruhi pendapatan bersih'),
      KeuntunganReceiptSection('DEPOSIT', [
        KeuntunganReceiptRow('Total Top Up Deposit', rp(d.topUpDeposit)),
      ], note: 'Tidak termasuk pendapatan'),
      KeuntunganReceiptSection('METODE PEMBAYARAN', [
        if (d.metode.isEmpty) KeuntunganReceiptRow('Belum ada pembayaran', '-'),
        for (final m in d.metode) KeuntunganReceiptRow(m.nama, rp(m.total)),
      ]),
      KeuntunganReceiptSection('PENGELUARAN', [
        if (d.kategoriPengeluaran.isEmpty)
          KeuntunganReceiptRow('Belum ada pengeluaran', '-'),
        for (final k in d.kategoriPengeluaran)
          KeuntunganReceiptRow(k.nama, rp(k.total)),
      ]),
      KeuntunganReceiptSection('PENDAPATAN', [
        KeuntunganReceiptRow('Total Pendapatan Kotor', rp(d.pendapatanKotor)),
        KeuntunganReceiptRow('Total Beban Operasional', rp(d.bebanOperasional)),
        KeuntunganReceiptRow('Total Pembatalan Transaksi', rp(d.pembatalan)),
        KeuntunganReceiptRow(
          bersihNegatif ? 'Kerugian Bersih' : 'Pendapatan Bersih',
          rp(d.pendapatanBersih),
          bold: true,
        ),
      ]),
    ];
  }

  /// Cetak ke printer thermal (jalur yang sama dengan nota). Dipanggil dari
  /// tombol Cetak di sheet laporan, jadi pratinjau sudah tampil di sana.
  Future<void> _printReport() async {
    if (_data == null) return;
    final perm = context.read<PermissionProvider>();
    final connected = await perm.refreshConnectionStatus();
    if (!mounted) return;
    // Belum terhubung ke printer: langsung buka halaman pengaturan printer.
    if (!connected) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PermissionPage()),
      );
      return;
    }
    final nota = context.read<NotaSettingsProvider>().notaSettings;
    final ukuran = nota?.cnUkuran ?? 58;
    final paperWidth = ukuran == 88 ? 88 : (ukuran == 80 ? 80 : 58);
    // Lebar isi = lebar kertas fisik (58 mm ~ 32 karakter), supaya label dan nilai muat satu baris.
    final chars = paperWidth >= 88 ? 56 : (paperWidth >= 80 ? 48 : 32);
    final outletName = context.read<AppProvider>().outlet?.nama ?? 'Outlet';
    final logoUrl =
        (nota?.cnSettLogo == true && (nota?.cnLogo.isNotEmpty ?? false))
        ? ApiClient.resolveUploadUrl(nota!.cnLogo)
        : null;
    final text = keuntunganThermalText(
      outletName: outletName,
      periodLabel: _periodLabel,
      sections: _receiptSections(),
      chars: chars,
      paperChars: chars,
    );
    await perm.printReceipt(
      text,
      logoUrl: logoUrl,
      context: context,
      paperWidth: paperWidth,
    );
  }

  final GlobalKey _receiptKey = GlobalKey();

  Future<Uint8List?> _captureReceiptPng() async {
    final boundary =
        _receiptKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _shareReceiptImage(Uint8List bytes, String outletName) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/laporan_keuntungan_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: 'Laporan Keuntungan $outletName',
      ),
    );
  }

  Future<void> _export({required bool pdf}) async {
    if (_exporting || _data == null) return;
    setState(() => _exporting = true);
    try {
      final logo = await ReportExportService.loadLogoBytes();
      final doc = _buildDocument(logo);
      final name =
          'laporan_keuntungan_${ReportExportBuilder.formatFileDate(keuntunganYmd.format(_start))}_sd_${ReportExportBuilder.formatFileDate(keuntunganYmd.format(_end))}';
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
        leadingWidth: 96,
        leading: SizedBox(
          width: 96,
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.chevron_left,
                color: Colors.black87,
                size: 30,
              ),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        ),
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Laporan Keuntungan',
            style: TextStyle(fontWeight: AppFont.w800, fontSize: 17),
          ),
        ),
        actions: [
          SizedBox(
            width: 96,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Cetak / Kirim WA',
                  onPressed: _data == null ? null : _showReceipt,
                  icon: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppPalette.primary,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _exporting || _data == null ? null : _showExport,
                  icon: const Icon(
                    Icons.description_outlined,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: FloatingActionButton(
        heroTag: 'keuntungan_filter',
        tooltip: 'Filter',
        backgroundColor: Colors.white,
        foregroundColor: AppPalette.primary,
        elevation: 4,
        onPressed: _openFilter,
        child: const Icon(Icons.tune_rounded),
      ),
    );
  }

  Widget _buildBody() {
    final d = _data;
    if (d == null) {
      if (_loading) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [KeuntunganReportSkeleton()],
        );
      }
      return ListView(
        children: [
          const SizedBox(height: 120),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Text(_error ?? 'Tidak ada data', textAlign: TextAlign.center),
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
      children: [
        KeuntunganHero(
          value: d.pendapatanBersih,
          data: d,
          loading: _loading,
          pct: pct,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: KeuntunganRingCard(
                progress: selesai,
                color: AppPalette.primary,
                center: '${d.transaksiSelesai}',
                label: 'Transaksi Lunas',
                caption: 'dari ${d.totalTransaksi} transaksi',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KeuntunganRingCard(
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
              child: KeuntunganMiniTile(
                label: 'Beban Operasional',
                value: keuntunganRp.format(d.bebanOperasional),
                color: const Color(0xFFFF8A1F),
                valueColor: AppPalette.danger,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KeuntunganMiniTile(
                label: 'Pendapatan Kotor',
                value: keuntunganRp.format(d.pendapatanKotor),
                color: AppPalette.success,
                valueColor: const Color(0xFF2563EB),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: KeuntunganMiniTile(
                label: 'Piutang Penjualan',
                value: keuntunganRp.format(d.piutangTotal),
                color: const Color(0xFFFF8A1F),
                valueColor: const Color(0xFFEA580C),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KeuntunganMiniTile(
                label: d.pendapatanBersih < 0
                    ? 'Kerugian Bersih'
                    : 'Pendapatan Bersih',
                value: keuntunganRp.format(d.pendapatanBersih),
                color: d.pendapatanBersih < 0
                    ? AppPalette.danger
                    : AppPalette.success,
                valueColor: d.pendapatanBersih < 0
                    ? AppPalette.danger
                    : const Color(0xFF16A34A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        KeuntunganSection(
          title: 'Transaksi',
          icon: Icons.receipt_long_rounded,
          color: const Color(0xFF3B82F6),
          rows: [
            KeuntunganRow('Total Transaksi', '${d.totalTransaksi}'),
            KeuntunganRow('Transaksi Lunas', '${d.transaksiSelesai}'),
            KeuntunganRow('Transaksi Belum Lunas', '${d.transaksiBelumLunas}'),
          ],
        ),
        KeuntunganSection(
          title: 'Piutang Penjualan',
          subtitle: 'Pendapatan belum diterima',
          icon: Icons.hourglass_bottom_rounded,
          color: const Color(0xFFFF8A1F),
          rows: [
            KeuntunganRow('Total Piutang DP', keuntunganRp.format(d.piutangDp)),
            KeuntunganRow(
              'Belum Lunas',
              keuntunganRp.format(d.piutangBelumLunas),
            ),
            KeuntunganRow(
              'Total',
              keuntunganRp.format(d.piutangTotal),
              bold: true,
            ),
          ],
        ),
        KeuntunganSection(
          title: 'Top Up Deposit',
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFF7C4DFF),
          rows: [
            KeuntunganRow('Total Top Up', keuntunganRp.format(d.topUpDeposit)),
          ],
        ),
        KeuntunganSection(
          title: 'Pendapatan Dari Penjualan',
          subtitle: 'Per metode pembayaran',
          icon: Icons.payments_rounded,
          color: AppPalette.success,
          rows: d.metode.isEmpty
              ? [const KeuntunganRow('Belum ada pembayaran', '-')]
              : [
                  for (final m in d.metode)
                    KeuntunganRow(m.nama, keuntunganRp.format(m.total)),
                ],
        ),
        KeuntunganSection(
          title: 'Detail Pengeluaran',
          subtitle: 'Per kategori pengeluaran',
          icon: Icons.receipt_long_rounded,
          color: AppPalette.primary,
          rows: d.kategoriPengeluaran.isEmpty
              ? [const KeuntunganRow('Belum ada pengeluaran', '-')]
              : [
                  for (final k in d.kategoriPengeluaran)
                    KeuntunganRow(
                      k.nama,
                      keuntunganRp.format(k.total),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => KeuntunganKategoriDetailScreen(
                            token: widget.token,
                            start: keuntunganYmd.format(_start),
                            end: keuntunganYmd.format(_end),
                            kategoriId: k.id,
                            kategoriNama: k.nama,
                          ),
                        ),
                      ),
                    ),
                ],
        ),
        const SizedBox(height: 10),
        KeuntunganMiniTile(
          label: 'Total Transaksi Batal',
          value: keuntunganRp.format(d.pembatalan),
          color: AppPalette.danger,
          wide: true,
          valueRight: true,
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
