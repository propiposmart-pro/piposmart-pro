import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/models/customer_deposit_model.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/models/deposit_report_model.dart';
import '../../../providers/deposit_report_provider.dart';
import '../widgets/report_error_view.dart';
import '../../operational/customer/customer_deposit_history_screen.dart';
import 'deposit_activity_history_screen.dart';
import 'deposit_analytics_screen.dart';
import 'widgets/deposit_report_skeleton.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

class DepositReportScreen extends StatefulWidget {
  const DepositReportScreen({super.key});

  @override
  State<DepositReportScreen> createState() => _DepositReportScreenState();
}

class _DepositReportScreenState extends State<DepositReportScreen>
    with WidgetsBindingObserver {
  bool _didLoad = false;
  bool _isExporting = false;
  // Dashboard hanya menampilkan aktivitas hari berjalan. Saldo pada header
  // tetap saldo aktif karena backend menghitungnya terpisah dari periode ledger.
  DateTime _reportDay = DateTime.now();
  DateTime get _start =>
      DateTime(_reportDay.year, _reportDay.month, _reportDay.day);
  DateTime get _end => _start;
  final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoad) {
      _didLoad = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_didLoad &&
        state == AppLifecycleState.resumed &&
        _isDifferentDay(DateTime.now())) {
      _load();
    }
  }

  bool _isDifferentDay(DateTime date) =>
      date.year != _reportDay.year ||
      date.month != _reportDay.month ||
      date.day != _reportDay.day;

  Future<void> _load() {
    _reportDay = DateTime.now();
    return context.read<DepositReportProvider>().fetch(
      startDate: _start,
      endDate: _end,
    );
  }

  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DepositActivityHistoryScreen(
          startDate: DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
          ),
          endDate: DateTime.now(),
        ),
      ),
    );
  }

  void _openAnalytics() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DepositAnalyticsScreen()),
    );
  }

  Future<void> _showExportSheet() async {
    if (blockExportIfExpired(context)) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description:
            'Download ringkasan deposit sesuai tampilan laporan hari ini.',
        onExportPdf: () {
          Navigator.pop(sheetContext);
          _export(pdf: true);
        },
        onExportExcel: () {
          Navigator.pop(sheetContext);
          _export(pdf: false);
        },
      ),
    );
  }

  Future<void> _export({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final h = context.read<DepositReportProvider>().header;
      final logoBytes = pdf ? await ReportExportService.loadLogoBytes() : null;
      final document = _buildExportDocument(h, logoBytes);
      if (!mounted) return;
      final extension = pdf ? 'pdf' : 'xlsx';
      final fileName =
          'laporan_deposit_${ReportExportBuilder.formatFileDate(_start)}.$extension';
      if (pdf) {
        await ReportExportService.exportPdf(
          context: context,
          document: document,
          fileName: fileName,
          shareTitle: 'Laporan Deposit',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: document,
          fileName: fileName,
          shareTitle: 'Laporan Deposit',
        );
      }
    } catch (error) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Gagal export laporan deposit: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  ReportPdfDocument _buildExportDocument(
    DepositReportHeader h,
    Uint8List? logoBytes,
  ) {
    String rp(double value) => ReportExportBuilder.formatRupiah(value);
    String kg(double value) => '${formatCompactQuantity(value)} Kg';

    return ReportPdfDocument(
      title: 'Laporan Deposit',
      subtitle:
          'Ringkasan saldo, top up, penggunaan, dan refund deposit sesuai tampilan laporan.',
      periodLabel: 'Periode Laporan Deposit',
      rangeLabel: ReportExportBuilder.formatDateRange(_start, _end),
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: rp(h.totalTopUpRupiah),
      primaryCaption: 'Total top up deposit',
      logoBytes: logoBytes,
      metrics: [
        ReportPdfMetric(
          title: 'Total Deposit Nominal',
          value: rp(h.currentRupiah),
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Total Deposit Satuan',
          value: kg(h.currentKg),
          background: PdfColor.fromHex('#F3F0FF'),
          accent: PdfColor.fromHex('#7C4DFF'),
        ),
        ReportPdfMetric(
          title: 'Pelanggan Aktif',
          value: '${h.customersActive}',
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Rincian Deposit',
          subtitle: 'Nilai top up, penggunaan, dan refund.',
          headers: const ['Kelompok', 'Keterangan', 'Nilai'],
          rows: [
            ['Topup Deposit', 'Topup Deposit (Rp)', rp(h.totalTopUpRupiah)],
            ['Topup Deposit', 'Topup Deposit (Kg)', kg(h.totalTopUpKg)],
            ['Topup Deposit', 'Jumlah Topup Deposit', '${h.topUpCount} Topup'],
            [
              'Penggunaan Deposit',
              'Penggunaan Deposit (Rp)',
              rp(h.totalUsageRupiah),
            ],
            [
              'Penggunaan Deposit',
              'Penggunaan Deposit (Kg)',
              kg(h.totalUsageKg),
            ],
            [
              'Penggunaan Deposit',
              'Total Penjualan Deposit',
              '${h.usageCount} Transaksi',
            ],
            ['Refund Deposit', 'Refund Deposit (Rp)', rp(h.totalRefundRupiah)],
            ['Refund Deposit', 'Refund Deposit (Kg)', kg(h.totalRefundKg)],
          ],
        ),
        ReportPdfTable(
          title: 'Aktivitas dalam Periode',
          subtitle: 'Mutasi deposit pada rentang yang dipilih.',
          headers: const ['Aktivitas', 'Rupiah', 'Kiloan'],
          rows: [
            ['Top Up', rp(h.totalTopUpRupiah), kg(h.totalTopUpKg)],
            ['Pemakaian', rp(h.totalUsageRupiah), kg(h.totalUsageKg)],
            ['Pengembalian', rp(h.totalRefundRupiah), kg(h.totalRefundKg)],
          ],
        ),
      ],
    );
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
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Laporan Deposit',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 17,
            fontWeight: AppFont.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Export laporan',
            onPressed: _isExporting ? null : _showExportSheet,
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
      body: Consumer<DepositReportProvider>(
        builder: (context, provider, _) {
          final h = provider.header;
          return Column(
            children: [
              if (provider.isLoading && provider.hasLoaded)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppPalette.primary,
                  backgroundColor: AppPalette.primaryPale,
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: [
                      if (provider.isLoading && !provider.hasLoaded)
                        const DepositReportSkeleton()
                      else if (provider.errorMessage != null &&
                          !provider.hasLoaded)
                        ReportErrorView(
                          message: provider.errorMessage!,
                          onRetry: _load,
                          color: AppPalette.primary,
                        )
                      else ...[
                        _enter(0, _buildHeader(h)),
                        const SizedBox(height: 12),
                        _enter(
                          1,
                          Row(
                            children: [
                              Expanded(
                                child: _statCard(
                                  'Total Deposit Nominal',
                                  _money.format(h.currentRupiah),
                                  '${h.customersActive} Pelanggan Aktif',
                                  Icons.payments_rounded,
                                  AppPalette.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _statCard(
                                  'Total Deposit Satuan',
                                  '${formatCompactQuantity(h.currentKg)} Kilogram',
                                  '${h.customersActive} Pelanggan Aktif',
                                  Icons.scale_rounded,
                                  const Color(0xFF7C4DFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _enter(2, _buildRincian(h)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _openHistory,
            icon: const Icon(Icons.receipt_long_rounded, size: 20),
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.primary,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: const Text(
              'Riwayat Transaksi Deposit',
              style: TextStyle(fontWeight: AppFont.w700, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  /// Muncul bertahap: geser naik sedikit sambil fade-in.
  Widget _enter(int index, Widget child) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 450 + index * 150),
    curve: Curves.easeOutCubic,
    builder: (_, t, c) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: c),
    ),
    child: child,
  );

  static const _cardShadow = [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ];

  Widget _buildHeader(DepositReportHeader h) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppPalette.primaryDeep, AppPalette.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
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
          const Positioned(
            right: -15,
            bottom: 60,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.1,
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 140,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Column(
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
                  const Expanded(
                    child: Text(
                      'Total Topup Deposit',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _openAnalytics,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.trending_up_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Analitik',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: AppFont.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(h.totalTopUpRupiah),
                  tween: Tween(begin: 0, end: h.totalTopUpRupiah),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text(
                    _money.format(v),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: AppFont.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Row(
                children: [
                  Icon(Icons.event_rounded, size: 13, color: Colors.white70),
                  SizedBox(width: 5),
                  Text(
                    'Data diperbarui hari ini',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const SizedBox(height: 18),
              Builder(
                builder: (_) {
                  final segs = <(String, double, Color)>[
                    ('Topup', h.totalTopUpRupiah, Colors.white),
                    ('Penggunaan', h.totalUsageRupiah, const Color(0xFFFFC857)),
                    ('Refund', h.totalRefundRupiah, const Color(0xFFFF9DB0)),
                  ];
                  final sum = segs.fold<double>(0, (a, e) => a + e.$2);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          height: 10,
                          child: sum <= 0
                              ? Container(color: Colors.white24)
                              : TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: 1),
                                  duration: const Duration(milliseconds: 1100),
                                  curve: Curves.easeInOutCubic,
                                  builder: (_, t, _) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: t,
                                      child: Row(
                                        children: [
                                          for (final e in segs)
                                            if (e.$2 > 0)
                                              Expanded(
                                                flex: (e.$2 / sum * 1000)
                                                    .round()
                                                    .clamp(1, 1000),
                                                child: Container(
                                                  margin: const EdgeInsets.only(
                                                    right: 2,
                                                  ),
                                                  color: e.$3,
                                                ),
                                              ),
                                        ],
                                      ),
                                    ),
                                  ),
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
                                      _money.format(e.$2),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    String label,
    String value,
    String caption,
    IconData icon,
    Color color,
  ) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: _cardShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: const TextStyle(
            color: AppPalette.muted,
            fontSize: 11.5,
            fontWeight: AppFont.w600,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              color: AppPalette.ink,
              fontSize: 18,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          style: const TextStyle(color: AppPalette.muted, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _buildRincian(DepositReportHeader h) {
    Widget group(
      String title,
      IconData icon,
      Color color,
      List<(String, String)> rows,
    ) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: _cardShadow,
      ),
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
              Text(
                title,
                style: const TextStyle(
                  fontWeight: AppFont.w800,
                  fontSize: 14.5,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F2F6)),
            _rincianRow(rows[i].$1, rows[i].$2),
          ],
        ],
      ),
    );

    return Column(
      children: [
        group('Topup Deposit', Icons.add_card, AppPalette.success, [
          ('Topup Deposit (Rp)', _money.format(h.totalTopUpRupiah)),
          ('Topup Deposit (Kg)', '${formatCompactQuantity(h.totalTopUpKg)} Kg'),
          ('Jumlah Topup Deposit', '${h.topUpCount} Topup'),
        ]),
        group(
          'Penggunaan Deposit',
          Icons.shopping_bag_rounded,
          const Color(0xFFFF8A1F),
          [
            ('Penggunaan Deposit (Rp)', _money.format(h.totalUsageRupiah)),
            (
              'Penggunaan Deposit (Kg)',
              '${formatCompactQuantity(h.totalUsageKg)} Kg',
            ),
            ('Total Penjualan Deposit', '${h.usageCount} Transaksi'),
          ],
        ),
        group('Refund Deposit', Icons.undo_rounded, AppPalette.danger, [
          ('Refund Deposit (Rp)', _money.format(h.totalRefundRupiah)),
          (
            'Refund Deposit (Kg)',
            '${formatCompactQuantity(h.totalRefundKg)} Kg',
          ),
        ]),
      ],
    );
  }

  Widget _rincianRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppPalette.muted,
              fontWeight: AppFont.w500,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
      ],
    ),
  );

  // Kept temporarily as the visual specification for the activity-ledger summary.
  // ignore: unused_element
  Widget _buildActivitySummary(DepositReportHeader h) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Aktivitas dalam Periode',
          style: TextStyle(
            fontSize: 18,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Mutasi deposit pada rentang yang dipilih',
          style: TextStyle(fontSize: 12, color: AppPalette.muted),
        ),
        const SizedBox(height: 10),
        _activityMetric(
          'Top Up',
          Icons.add_rounded,
          h.totalTopUpRupiah,
          h.totalTopUpKg,
          const Color(0xFF16A765),
        ),
        const SizedBox(height: 8),
        _activityMetric(
          'Pemakaian',
          Icons.shopping_bag_outlined,
          h.totalUsageRupiah,
          h.totalUsageKg,
          AppPalette.primary,
        ),
        const SizedBox(height: 8),
        _activityMetric(
          'Pengembalian',
          Icons.replay_rounded,
          h.totalRefundRupiah,
          h.totalRefundKg,
          const Color(0xFF5B7CFA),
        ),
      ],
    );
  }

  Widget _activityMetric(
    String label,
    IconData icon,
    double rupiah,
    double kg,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .14)),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: color.withValues(alpha: .1),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: _activityValue(
                  label: 'Rupiah',
                  value: _money.format(rupiah),
                  color: color,
                ),
              ),
              Container(width: 1, height: 30, color: const Color(0xFFE8EDF0)),
              Expanded(
                child: _activityValue(
                  label: 'Kiloan',
                  value: '${formatCompactQuantity(kg)} Kg',
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activityValue({
    required String label,
    required String value,
    required Color color,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppPalette.muted),
      ),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: AppFont.w900,
            color: color,
          ),
        ),
      ),
    ],
  );

  // Kept temporarily while the shared card is rolled out to every deposit list.
  // ignore: unused_element
  Widget _buildEntry(DepositReportEntry item) {
    final type = item.activityType.toUpperCase();
    final isTopUp = type == 'TOP_UP';
    final isRefund = type == 'REFUND';
    final isUsage = type == 'USAGE';
    final isKnownActivity = isTopUp || isRefund || isUsage;
    final isPositive = isTopUp || isRefund;
    final color = isPositive
        ? const Color(0xFF16A765)
        : const Color(0xFFE65345);
    final label = isTopUp
        ? 'Top Up Deposit'
        : isRefund
        ? 'Pengembalian Deposit'
        : isUsage
        ? 'Pemakaian Deposit'
        : 'Aktivitas Deposit';
    final amount = !isKnownActivity
        ? 'Perlu dicek'
        : item.depositType.toUpperCase() == 'KG'
        ? '${isPositive ? '+' : '-'}${formatCompactQuantity(item.amount)} Kg'
        : '${isPositive ? '+' : '-'}${_money.format(item.amount)}';
    return InkWell(
      onTap: isKnownActivity ? () => _openEntry(item) : null,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppShadows.cardSoft,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: color.withValues(alpha: .1),
              child: Icon(
                type == 'TOP_UP'
                    ? Icons.add_rounded
                    : type == 'REFUND'
                    ? Icons.replay_rounded
                    : Icons.shopping_bag_outlined,
                color: color,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: AppFont.w700,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        amount,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$label • ${item.depositType == 'KG' ? 'Deposit Kg' : 'Deposit Rupiah'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.createdAt == null
                            ? '-'
                            : DateFormat(
                                'dd MMM yyyy, HH:mm',
                                'id_ID',
                              ).format(item.createdAt!),
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 14,
                        color: AppPalette.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Dibuat oleh ${item.createdByName.trim().isEmpty ? 'Sistem' : item.createdByName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.muted,
                          ),
                        ),
                      ),
                      if (isKnownActivity)
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 17,
                          color: AppPalette.muted,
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

  Future<void> _openEntry(DepositReportEntry item) async {
    if (item.customerId.isEmpty) return;
    final customer = Customer(
      id: item.customerId,
      outletId: '',
      kode: '',
      name: item.customerName,
      phone: '',
      gender: '',
      address: '',
      status: 1,
    );
    final entry = CustomerDepositLedgerEntry(
      entryType: item.activityType,
      depositType: item.depositType,
      referenceId: item.referenceId,
      note: item.note,
      paymentMethod: item.paymentMethod,
      createdBy: '',
      createdByName: item.createdByName,
      createdByType: '',
      amount: item.amount,
      paidAmount: item.paidAmount,
      discountAmount: item.discountAmount,
      balanceBefore: item.balanceBefore,
      balanceAfter: item.balanceAfter,
      createdAt: item.createdAt,
    );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CustomerDepositDetailScreen(customer: customer, entry: entry),
      ),
    );
  }
}
