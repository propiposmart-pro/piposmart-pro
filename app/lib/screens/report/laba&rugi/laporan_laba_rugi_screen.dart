import 'package:piposmart_pro/screens/report/widgets/report_filter_fab.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/screens/report/laba&rugi/filter_laporan_labarugi.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_error_view.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/utils/payment_colors.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'widgets/metode_pembayaran_tile.dart';
import 'widgets/pengeluaran_kategori_tile.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class LaporanLabaRugiScreen extends StatefulWidget {
  final String token;

  const LaporanLabaRugiScreen({super.key, required this.token});

  @override
  State<LaporanLabaRugiScreen> createState() => _LaporanLabaRugiScreenState();
}

class _LaporanLabaRugiScreenState extends State<LaporanLabaRugiScreen> {
  static const Color _kPrimary = AppPalette.danger;
  static const Color _kBg = Color(0xFFF6F7FB);

  int _selectedTab = 0;

  late DateTime _startDate;
  late DateTime _endDate;

  LaporanRugiFilter _filter = const LaporanRugiFilter();
  bool _isExporting = false;
  bool _lastCanRead = false;

  String _fmt(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  String _resolveCategory(String nama) {
    final lower = nama.toLowerCase();

    if (lower.contains('cash')) return 'Cash';
    if (lower.contains('qris')) return 'QRIS';

    if (lower.contains('transfer') ||
        lower.contains('bank') ||
        lower.contains('bca') ||
        lower.contains('bni') ||
        lower.contains('bri') ||
        lower.contains('mandiri') ||
        lower.contains('bsi') ||
        lower.contains('cimb')) {
      return 'Transfer';
    }

    if (lower.contains('wallet') ||
        lower.contains('gopay') ||
        lower.contains('ovo') ||
        lower.contains('dana') ||
        lower.contains('shopee') ||
        lower.contains('linkaja')) {
      return 'E-Wallet';
    }

    return 'Cash';
  }

  @override
  void initState() {
    super.initState();

    _startDate = DateTime.now().subtract(const Duration(days: 6));
    _endDate = DateTime.now();

    _filter = LaporanRugiFilter(
      filterBerdasarkan: 'Minggu Ini',
      startDate: _startDate,
      endDate: _endDate,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_profit_loss',
    );

    if (canRead && !_lastCanRead) {
      _lastCanRead = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetchData();
      });
    } else if (!canRead) {
      _lastCanRead = false;
    }
  }

  Future<void> _fetchData() async {
    final provider = context.read<LaporanProvider>();
    await provider.fetchAllLabaRugiData(
      widget.token,
      startDate: _fmt(_startDate),
      endDate: _fmt(_endDate),
    );
  }

  Future<void> _openFilter() async {
    final result = await Navigator.of(context).push<LaporanRugiFilter>(
      MaterialPageRoute(
        builder: (_) => LabaRugiFilterSheet(initialFilter: _filter),
      ),
    );

    if (result != null) {
      await _onFilterApply(result);
    }
  }

  Future<void> _onFilterApply(LaporanRugiFilter result) async {
    final now = DateTime.now();
    final tahun = result.tahun ?? now.year;
    final bulan = result.bulan ?? now.month;

    late DateTime start;
    late DateTime end;

    if (result.filterBerdasarkan == 'Custom') {
      start = result.startDate ?? DateTime(tahun, bulan, 1);
      end = result.endDate ?? DateTime(tahun, bulan + 1, 0);
    } else if (result.filterBerdasarkan == 'Tahunan') {
      start = DateTime(tahun, 1, 1);
      end = DateTime(tahun, 12, 31);
    } else if (result.filterBerdasarkan == 'Minggu Ini') {
      start = result.startDate ?? now.subtract(const Duration(days: 6));
      end = result.endDate ?? now;
    } else {
      start = DateTime(tahun, bulan, 1);
      end = DateTime(tahun, bulan + 1, 0);
    }

    setState(() {
      _filter = result;
      _startDate = start;
      _endDate = end;
    });

    await _fetchData();
  }

  String get _periodLabel {
    if (_filter.filterBerdasarkan == 'Custom' ||
        _filter.filterBerdasarkan == 'Minggu Ini') {
      return '${DateFormat('dd MMM yyyy', 'id_ID').format(_startDate)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(_endDate)}';
    }
    if (_filter.filterBerdasarkan == 'Tahunan') {
      return 'Tahun ${_startDate.year}';
    }
    return DateFormat('MMMM yyyy', 'id_ID').format(_startDate);
  }

  String get _exportPeriodLabel {
    switch (_filter.filterBerdasarkan) {
      case 'Minggu Ini':
        return 'Minggu Ini';
      case 'Custom':
        return 'Custom';
      case 'Tahunan':
        return 'Tahun ${_startDate.year}';
      default:
        return DateFormat('MMMM yyyy', 'id_ID').format(_startDate);
    }
  }

  String get _tabLabel => switch (_selectedTab) {
    0 => 'Pendapatan',
    1 => 'Pembayaran',
    _ => 'Pengeluaran',
  };

  Future<void> _showExportSheet(LaporanProvider provider) async {
    final report = provider.profitLossReport;
    if (report == null) {
      CustomToast.show(
        context,
        message: 'Belum ada data laba rugi untuk diunduh',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description: 'Download laporan laba rugi sesuai tab yang sedang aktif.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf(provider);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel(provider);
        },
      ),
    );
  }

  List<ReportPdfTable> _buildExportTables(
    LaporanProvider provider,
    ProfitLossReport report,
  ) {
    final metodeList =
        (provider.profitLossDetailMetode.isNotEmpty
                ? provider.profitLossDetailMetode
                : (report.detailMetode).whereType<Map>().map(
                    (e) => ProfitLossDetailMetode.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  ))
            .toList();
    final pengeluaranList =
        (provider.profitLossDetailPengeluaran.isNotEmpty
                ? provider.profitLossDetailPengeluaran
                : (report.detailPengeluaran).whereType<Map>().map(
                    (e) => ProfitLossDetailPengeluaran.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  ))
            .toList();

    return switch (_selectedTab) {
      0 => [
        ReportPdfTable(
          title: 'Ringkasan Laba Rugi Harian',
          subtitle: 'Pendapatan, pengeluaran, dan laba rugi per tanggal.',
          headers: const ['Tanggal', 'Pendapatan', 'Pengeluaran', 'Laba/Rugi'],
          rows: report.detailHarian
              .map<List<String>>(
                (row) => [
                  ReportExportBuilder.formatTableDate(row['date']),
                  ReportExportBuilder.formatRupiah((row['income'] ?? 0) as num),
                  ReportExportBuilder.formatRupiah(
                    (row['expense'] ?? 0) as num,
                  ),
                  ReportExportBuilder.formatRupiah(
                    (row['laba_rugi'] ?? 0) as num,
                  ),
                ],
              )
              .toList(),
        ),
      ],
      1 => [
        ReportPdfTable(
          title: 'Metode Pembayaran',
          subtitle: 'Penerimaan kas laundry dan top up deposit per metode.',
          headers: const ['Metode', 'Nominal'],
          rows: metodeList
              .map(
                (item) => [
                  item.metodeNama,
                  ReportExportBuilder.formatRupiah(item.total),
                ],
              )
              .toList(),
        ),
      ],
      _ => [
        ReportPdfTable(
          title: 'Kategori Pengeluaran',
          subtitle: 'Kontribusi pengeluaran berdasarkan kategori.',
          headers: const ['Kategori', 'Nominal'],
          rows: pengeluaranList
              .map(
                (item) => [
                  item.kategoriNama,
                  ReportExportBuilder.formatRupiah(item.total),
                ],
              )
              .toList(),
        ),
      ],
    };
  }

  ReportPdfDocument _buildExportDocument(
    LaporanProvider provider,
    ProfitLossReport report,
    Uint8List? logoBytes,
  ) {
    return ReportPdfDocument(
      title: 'Laporan Laba & Rugi',
      subtitle:
          'Ringkasan performa keuangan berdasarkan pendapatan, pengeluaran, dan laba rugi pada periode aktif.',
      periodLabel: _exportPeriodLabel,
      rangeLabel: ReportExportBuilder.formatDateRange(_startDate, _endDate),
      filterLabel: _tabLabel,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: ReportExportBuilder.formatRupiah(report.labaRugi),
      primaryCaption: 'Laba atau rugi bersih periode ini',
      metrics: [
        ReportPdfMetric(
          title: 'Pendapatan',
          value: ReportExportBuilder.formatRupiah(report.totalPendapatan),
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
        ReportPdfMetric(
          title: 'Pengeluaran',
          value: ReportExportBuilder.formatRupiah(report.totalPengeluaran),
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Total Transaksi',
          value: '${report.totalTransaksi} transaksi',
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
      ],
      tables: _buildExportTables(provider, report),
      logoBytes: logoBytes,
    );
  }

  Future<void> _exportPdf(LaporanProvider provider) async {
    if (_isExporting) return;
    final report = provider.profitLossReport;
    if (report == null) return;

    setState(() => _isExporting = true);
    try {
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(provider, report, logoBytes);
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'laporan_laba_rugi_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}_${_tabLabel.toLowerCase()}.pdf',
        shareTitle: 'Laporan Laba & Rugi $_tabLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel(LaporanProvider provider) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final report = provider.profitLossReport;
      if (report == null) {
        throw Exception('Data laba rugi belum tersedia');
      }
      final document = _buildExportDocument(provider, report, null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'laporan_laba_rugi_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}_${_tabLabel.toLowerCase()}.xlsx',
        shareTitle: 'Laporan Laba & Rugi $_periodLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  static final NumberFormat _rp = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ];
  static const Color _green = Color(0xFF16A34A);

  BoxDecoration get _card => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    boxShadow: _shadow,
  );

  Widget _iconChip(IconData icon) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: AppPalette.primarySoft,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Icon(icon, size: 16, color: AppPalette.primary),
  );

  Widget _sectionHeader(IconData icon, String title) => Row(
    children: [
      _iconChip(icon),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppPalette.ink,
        ),
      ),
    ],
  );

  // ---------------------------------------------------------------- tabs
  Widget _tabs() {
    const labels = ['Pendapatan', 'Pembayaran', 'Pengeluaran'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedTab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _selectedTab == i
                        ? AppPalette.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _selectedTab == i
                          ? Colors.white
                          : AppPalette.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- hero
  Widget _hero(ProfitLossReport? report) {
    final pendapatan = report?.totalPendapatan ?? 0.0;
    final pengeluaran = report?.totalPengeluaran ?? 0.0;
    final laba = report?.labaRugi ?? 0.0;
    final untung = laba >= 0;
    final sum = pendapatan + pengeluaran;
    final inFlex = sum <= 0
        ? 1
        : (pendapatan / sum * 1000).round().clamp(0, 1000);
    final outFlex = sum <= 0 ? 1 : 1000 - inFlex;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.primaryDeep, AppPalette.primary],
        ),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.account_balance_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Laba / Rugi Bersih',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      untung
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      untung ? 'Laba' : 'Rugi',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: laba),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${v < 0 ? '- ' : ''}${_rp.format(v.abs())}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.calendar_month_rounded,
                size: 13,
                color: Colors.white70,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _periodLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
                  ),
                ),
              ),
              Text(
                '${report?.totalTransaksi ?? 0} transaksi',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  Expanded(
                    flex: inFlex,
                    child: Container(color: Colors.white),
                  ),
                  Expanded(
                    flex: outFlex,
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _legend(
                'Pendapatan',
                pendapatan,
                Icons.trending_up_rounded,
                Colors.white,
              ),
              const SizedBox(width: 16),
              _legend(
                'Pengeluaran',
                pengeluaran,
                Icons.trending_down_rounded,
                Colors.white.withValues(alpha: 0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(String label, double value, IconData icon, Color dot) =>
      Expanded(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 10.5,
                    ),
                  ),
                  Text(
                    _rp.format(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  // ----------------------------------------------------------- tab content
  Widget _buildTabContent(LaporanProvider provider) => switch (_selectedTab) {
    0 => _buildDetailPendapatan(provider),
    1 => _buildMetodePembayaran(provider),
    _ => _buildDetailPengeluaran(provider),
  };

  Widget _dayCard(Map<String, dynamic> row) {
    final date = row['date']?.toString() ?? '';
    final income = (row['income'] ?? 0).toDouble();
    final expense = (row['expense'] ?? 0).toDouble();
    final laba = (row['laba_rugi'] ?? 0).toDouble();
    String label = date;
    try {
      label = DateFormat(
        'EEEE, dd MMM yyyy',
        'id_ID',
      ).format(DateTime.parse(date.split('T').first));
    } catch (_) {}
    final untung = laba >= 0;

    Widget col(
      String t,
      String v,
      Color c, {
      CrossAxisAlignment a = CrossAxisAlignment.start,
    }) => Expanded(
      child: Column(
        crossAxisAlignment: a,
        children: [
          Text(
            t,
            style: const TextStyle(fontSize: 10.5, color: AppPalette.muted),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              v,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: c,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: date.isEmpty
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => LaporanPendapatanDetailScreen(
                  metodeNama: '',
                  startDate: date.split('T').first,
                  endDate: date.split('T').first,
                  token: widget.token,
                ),
              ),
            ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: _card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _iconChip(Icons.event_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (untung ? _green : AppPalette.danger).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    untung ? 'Laba' : 'Rugi',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: untung ? _green : AppPalette.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F7FB),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  col('Pendapatan', _rp.format(income), _green),
                  col(
                    'Pengeluaran',
                    _rp.format(expense),
                    AppPalette.danger,
                    a: CrossAxisAlignment.center,
                  ),
                  col(
                    'Laba/Rugi',
                    '${untung ? '' : '- '}${_rp.format(laba.abs())}',
                    untung ? _green : AppPalette.danger,
                    a: CrossAxisAlignment.end,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Grafik batang Pendapatan vs Pengeluaran per hari (maks. 14 hari terakhir).
  Widget _dailyChart(List<Map<String, dynamic>> rows) {
    final data = rows.reversed.toList();
    final shown = data.length > 14 ? data.sublist(data.length - 14) : data;
    double maxY = 0;
    for (final r in shown) {
      final i = (r['income'] ?? 0).toDouble();
      final e = (r['expense'] ?? 0).toDouble();
      if (i > maxY) maxY = i;
      if (e > maxY) maxY = e;
    }
    if (maxY <= 0) maxY = 1;
    final compact = NumberFormat.compact(locale: 'id_ID');

    String dayLabel(int i) {
      try {
        final d = DateTime.parse(shown[i]['date'].toString().split('T').first);
        return DateFormat('dd/MM').format(d);
      } catch (_) {
        return '';
      }
    }

    Widget dot(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(t, style: const TextStyle(fontSize: 11, color: AppPalette.muted)),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _sectionHeader(Icons.show_chart_rounded, 'Tren Harian'),
              ),
              dot(_green, 'Pendapatan'),
              const SizedBox(width: 10),
              dot(AppPalette.danger, 'Pengeluaran'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: BarChart(
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              BarChartData(
                maxY: maxY * 1.15,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY * 1.15 / 4,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: Color(0xFFF1F2F6), strokeWidth: 1),
                ),
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      interval: maxY * 1.15 / 4,
                      getTitlesWidget: (v, meta) => Text(
                        v == 0 ? '0' : compact.format(v),
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppPalette.muted,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= shown.length) {
                          return const SizedBox.shrink();
                        }
                        // Jarangkan label bila hari terlalu banyak.
                        if (shown.length > 7 && i.isOdd) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            dayLabel(i),
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: AppPalette.muted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < shown.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        BarChartRodData(
                          toY: (shown[i]['income'] ?? 0).toDouble(),
                          color: _green,
                          width: shown.length > 7 ? 5 : 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: (shown[i]['expense'] ?? 0).toDouble(),
                          color: AppPalette.danger,
                          width: shown.length > 7 ? 5 : 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailPendapatan(LaporanProvider provider) {
    final report = provider.profitLossReport;
    if (report == null || report.detailHarian.isEmpty) {
      return const _EmptyCard(
        title: 'Belum ada pendapatan',
        message: 'Belum ada pemasukan pada periode ini. Coba ubah periode.',
      );
    }
    final rows = report.detailHarian
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Column(children: [for (final row in rows) _dayCard(row)]);
  }

  Widget _buildMetodePembayaran(LaporanProvider provider) {
    final report = provider.profitLossReport;
    final rawMetodeList = (report?.detailMetode ?? [])
        .map((e) => ProfitLossDetailMetode.fromJson(e as Map<String, dynamic>))
        .toList();
    if (rawMetodeList.isEmpty)
      return const _EmptyCard(
        title: 'Belum ada pembayaran',
        message:
            'Belum ada pembayaran masuk pada periode ini. Coba ubah periode.',
      );

    Widget methodCard(String title, IconData icon, String sumber) {
      final Map<String, Map<String, dynamic>> grouped = {};
      for (final item in rawMetodeList.where((e) => e.sumber == sumber)) {
        final category = _resolveCategory(item.metodeNama);
        final displayNama = category == 'Transfer'
            ? PaymentNameHelper.getBankDisplayName(item.metodeNama)
            : category == 'E-Wallet'
            ? PaymentNameHelper.getEwalletDisplayName(item.metodeNama)
            : (category == 'Cash'
                  ? 'Tunai / Cash'
                  : PaymentNameHelper.getCategoryDisplayName(item.metodeNama));
        if (grouped.containsKey(displayNama)) {
          grouped[displayNama]!['total'] += item.total;
        } else {
          grouped[displayNama] = {
            'total': item.total,
            'category': category,
            'raw': item.metodeNama,
          };
        }
      }
      final entries = grouped.entries.toList();
      final sectionTotal = entries.fold<double>(
        0,
        (sum, e) => sum + (e.value['total'] as double),
      );

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        decoration: _card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionHeader(icon, title)),
                Text(
                  _rp.format(sectionTotal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppPalette.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Belum ada pembayaran pada periode ini',
                  style: TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ),
            ...entries.asMap().entries.map((mapEntry) {
              final isLast = mapEntry.key == entries.length - 1;
              final data = mapEntry.value.value;
              final category = data['category'] as String;
              final raw = data['raw'] as String;
              final String? logoAsset = category == 'Transfer'
                  ? PaymentAssetUtil.getBankLogo(raw)
                  : category == 'E-Wallet'
                  ? PaymentAssetUtil.getEwalletLogo(raw)
                  : PaymentAssetUtil.getCategoryImage(category);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LaporanPendapatanDetailScreen(
                      metodeNama: raw,
                      startDate: _fmt(_startDate),
                      endDate: _fmt(_endDate),
                      token: widget.token,
                    ),
                  ),
                ),
                child: MetodePembayaranTile(
                  nama: mapEntry.value.key,
                  total: data['total'] as double,
                  logoAsset: logoAsset,
                  bgColor: PaymentColors.getBackgroundColor(category),
                  showDivider: !isLast,
                ),
              );
            }),
          ],
        ),
      );
    }

    return Column(
      children: [
        methodCard(
          'Pembayaran Transaksi',
          Icons.receipt_long_rounded,
          'transaksi',
        ),
        methodCard(
          'Top Up Deposit',
          Icons.account_balance_wallet_rounded,
          'deposit',
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppPalette.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hanya pembayaran yang sudah diterima yang dihitung sebagai pendapatan. Nota yang belum lunas (piutang) belum masuk. Pendapatan ${_rp.format(report?.totalKasMasuk ?? 0)} sudah termasuk top up deposit ${_rp.format(report?.totalTopUpDeposit ?? 0)}; pemakaian saldo deposit tidak dihitung lagi.',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppPalette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailPengeluaran(LaporanProvider provider) {
    final report = provider.profitLossReport;
    final pengeluaranList = (report?.detailPengeluaran ?? [])
        .map(
          (e) =>
              ProfitLossDetailPengeluaran.fromJson(e as Map<String, dynamic>),
        )
        .toList();
    if (pengeluaranList.isEmpty)
      return const _EmptyCard(
        title: 'Belum ada pengeluaran',
        message:
            'Belum ada pengeluaran tercatat pada periode ini. Coba ubah periode.',
      );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.receipt_long_rounded, 'Kategori Pengeluaran'),
          const SizedBox(height: 4),
          ...pengeluaranList.asMap().entries.map((entry) {
            final item = entry.value;
            return PengeluaranKategoriTile(
              token: widget.token,
              startDate: _fmt(_startDate),
              endDate: _fmt(_endDate),
              kategoriId: item.kategoriId,
              kategori: item.kategoriNama,
              total: item.total,
              showDivider: entry.key < pengeluaranList.length - 1,
            );
          }),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_profit_loss',
    );
    return Consumer<LaporanProvider>(
      builder: (context, provider, _) {
        final report = provider.profitLossReport;
        return AppScaffold(
          backgroundColor: _kBg,
          appBar: AppBar(
            backgroundColor: _kBg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppPalette.ink,
                size: 20,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Laporan Laba & Rugi',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              IconButton(
                onPressed: _isExporting
                    ? null
                    : () => _showExportSheet(provider),
                icon: _isExporting
                    ? const ReportExportIconSkeleton()
                    : const Icon(
                        Icons.description_outlined,
                        size: 24,
                        color: AppPalette.primary,
                      ),
              ),
            ],
          ),
          floatingActionButton: canRead
              ? ReportFilterFab(
                  heroTag: 'laba_rugi_filter_fab',
                  onPressed: _openFilter,
                  active: _filter.hasActiveFilter,
                )
              : null,
          body: !canRead
              ? const SafeArea(
                  child: SingleChildScrollView(
                    physics: AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(top: 12),
                    child: ReportAccessPlaceholder(
                      icon: Icons.query_stats_outlined,
                      title: 'Laporan Laba & Rugi Terkunci',
                      message:
                          'Akun ini belum punya izin untuk melihat data laba rugi.',
                      compact: true,
                    ),
                  ),
                )
              : _buildBody(provider, report),
        );
      },
    );
  }

  Widget _buildBody(LaporanProvider provider, ProfitLossReport? report) {
    if (provider.isLoading) return _buildLoading();
    if (provider.errorMessage != null) {
      return ReportErrorView(
        message: provider.errorMessage!,
        onRetry: _fetchData,
        color: _kPrimary,
      );
    }
    return RefreshIndicator(
      color: AppPalette.primary,
      onRefresh: _fetchData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _hero(report),
            if (report != null && report.detailHarian.isNotEmpty) ...[
              const SizedBox(height: 14),
              _dailyChart(
                report.detailHarian
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList(),
              ),
            ] else
              const SizedBox(height: 6),
            const SizedBox(height: 14),
            _sectionHeader(Icons.bar_chart_rounded, 'Ringkasan Laba & Rugi'),
            const SizedBox(height: 12),
            _tabs(),
            const SizedBox(height: 14),
            _buildTabContent(provider),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Column(children: [box(200), box(64), box(48), box(110), box(110)]),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String title;
  final String message;
  const _EmptyCard({
    this.title = 'Belum ada data',
    this.message = 'Data belum tersedia pada periode ini',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      child: EmptyStateWidget.laporan(
        title: title,
        message: message,
        imageWidth: 160,
      ),
    );
  }
}
