import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';
import 'package:piposmart_pro/core/utils/customer_report_pdf_builder.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/customer_export_data.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/widgets/report_filter_action.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/screens/status/detail/detail_orderan_sereen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_common.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_report_summary.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_transaction_card.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_filter_sheet.dart';
import 'package:piposmart_pro/screens/report/laporan%20pelanggan/detail%20laporan/widgets/customer_new_list_card.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';

class CustomerDetailReportScreen extends StatefulWidget {
  const CustomerDetailReportScreen({super.key});

  @override
  State<CustomerDetailReportScreen> createState() =>
      _CustomerDetailReportScreenState();
}

class _CustomerMonthlyActivityCard extends StatefulWidget {
  final int active;
  final int inactive;
  final int male;
  final int female;
  final List<TopCustomerItem> activeCustomers;
  final List<TopCustomerItem> inactiveCustomers;

  const _CustomerMonthlyActivityCard({
    required this.active,
    required this.inactive,
    required this.male,
    required this.female,
    required this.activeCustomers,
    required this.inactiveCustomers,
  });

  @override
  State<_CustomerMonthlyActivityCard> createState() =>
      _CustomerMonthlyActivityCardState();
}

class _CustomerMonthlyActivityCardState
    extends State<_CustomerMonthlyActivityCard> {
  bool _showActive = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.people_alt_outlined,
                  color: AppPalette.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pelanggan Bulan Ini',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: AppFont.w800,
                        color: crInk,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Pantau aktivitas pelanggan',
                      style: TextStyle(fontSize: 12, color: crMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(child: _tab('Bertransaksi', _showActive)),
                Expanded(child: _tab('Belum transaksi', !_showActive)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _customerListSection(
            _showActive ? widget.activeCustomers : widget.inactiveCustomers,
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, bool selected) => InkWell(
    onTap: () => setState(() => _showActive = label == 'Bertransaksi'),
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: selected ? AppPalette.primary : const Color(0xFFF8F5F2),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: AppFont.w700,
          color: selected ? Colors.white : crMuted,
        ),
      ),
    ),
  );

  Widget _customerListSection(List<TopCustomerItem> customers) {
    if (customers.isEmpty) {
      return Container(
        height: 76,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEDEFF3)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 18, color: crMuted),
            SizedBox(width: 8),
            Text(
              'Belum ada data pelanggan',
              style: TextStyle(fontSize: 12, color: crMuted),
            ),
          ],
        ),
      );
    }

    return Column(children: customers.take(5).map(_customerRow).toList());
  }

  Widget _customerRow(TopCustomerItem customer) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDEFF3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppPalette.primarySoft,
            child: Text(
              customer.nama.isEmpty ? '?' : customer.nama[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 16,
                color: AppPalette.primary,
                fontWeight: AppFont.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customer.nama,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                    color: crInk,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.phone_outlined, size: 12, color: crMuted),
                    const SizedBox(width: 4),
                    Text(
                      customer.noHp,
                      style: const TextStyle(fontSize: 11, color: crMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${customer.totalOrder} order',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppPalette.primary,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _formatRupiah(customer.totalNominal),
                style: const TextStyle(
                  fontSize: 12,
                  color: crInk,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  String _formatRupiah(num value) {
    final formatted = NumberFormat('#,##0', 'id_ID').format(value);
    return 'Rp ${formatted.replaceAll(',', '.')}';
  }
}

class _CustomerDetailReportScreenState
    extends State<CustomerDetailReportScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  CustomerQuickRange _quick = CustomerQuickRange.today;
  String? _payStatus;
  TopCustomerItem? _customer;

  final ScrollController _scroll = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _searchQuery = '';
  bool _isExporting = false;
  bool _hasRequestedInitialLoad = false;
  bool _initialLoading = true;
  CustomerGrowthSummary? _cachedSummary;
  TransactionHeader? _cachedHeader;
  List<OmsetDetail> _cachedItems = const [];
  int _loadSeq = 0;

  /// Daftar pelanggan bertransaksi (untuk pemilih pelanggan + gender kartu).
  List<TopCustomerItem> _customers = const [];
  List<TopCustomerItem> _monthlyActiveCustomers = const [];
  List<TopCustomerItem> _monthlyInactiveCustomers = const [];
  Map<String, String> _genderByName = const {};

  @override
  void initState() {
    super.initState();
    _applyQuick(CustomerQuickRange.month);
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 160) {
        context.read<LaporanProvider>().loadMoreAllTransactions();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canRead = context.read<AuthProvider>().canReadReportAction(
      'read_customer',
    );
    if (canRead && !_hasRequestedInitialLoad) {
      _hasRequestedInitialLoad = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _fetchData();
        _loadCustomers();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  void _applyQuick(CustomerQuickRange range) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _quick = range;
    switch (range) {
      case CustomerQuickRange.today:
        _startDate = today;
        _endDate = today;
      case CustomerQuickRange.week:
        _startDate = today.subtract(Duration(days: today.weekday - 1));
        _endDate = today;
      case CustomerQuickRange.month:
        _startDate = DateTime(now.year, now.month);
        _endDate = today;
      case CustomerQuickRange.custom:
        break;
    }
  }

  Future<void> _fetchData() async {
    final token = context.read<AuthProvider>().token ?? '';
    final provider = context.read<LaporanProvider>();
    final seq = ++_loadSeq;
    setState(() => _initialLoading = true);
    await Future.wait([
      provider.fetchCustomerGrowthReport(
        token,
        startDate: _ymd(_startDate),
        endDate: _ymd(_endDate),
      ),
      provider.fetchAllTransactions(
        token,
        startDate: _ymd(_startDate),
        endDate: _ymd(_endDate),
        customerId: _customer?.id,
        statusPembayaran: _payStatus,
        search: _searchQuery.trim(),
      ),
      _loadMonthlyCustomerActivity(token),
    ]);
    if (mounted && seq == _loadSeq) {
      final p = context.read<LaporanProvider>();
      setState(() {
        _initialLoading = false;
        _cachedSummary = p.customerGrowthSummary;
        _cachedHeader = p.allTransactionsHeader;
        _cachedItems = List.of(p.allTransactions);
      });
    }
  }

  Future<void> _loadMonthlyCustomerActivity(String token) async {
    try {
      final results = await Future.wait([
        context.read<LaporanProvider>().fetchAllCustomerDetails(
          token,
          startDate: _ymd(_startDate),
          endDate: _ymd(_endDate),
          activityStatus: 'active',
        ),
        context.read<LaporanProvider>().fetchAllCustomerDetails(
          token,
          startDate: _ymd(_startDate),
          endDate: _ymd(_endDate),
          activityStatus: 'inactive',
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _monthlyActiveCustomers = results[0];
        _monthlyInactiveCustomers = results[1];
      });
    } catch (_) {}
  }

  Future<void> _loadCustomers() async {
    try {
      final token = context.read<AuthProvider>().token ?? '';
      final results = await Future.wait([
        context.read<LaporanProvider>().fetchAllCustomerDetails(
          token,
          startDate: _ymd(_startDate),
          endDate: _ymd(_endDate),
          activityStatus: 'active',
        ),
        context.read<LaporanProvider>().fetchAllCustomerDetails(
          token,
          startDate: _ymd(_startDate),
          endDate: _ymd(_endDate),
          activityStatus: 'inactive',
        ),
      ]);
      final list = results[0];
      if (!mounted) return;
      list.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
      setState(() {
        _customers = list;
        _monthlyActiveCustomers = results[0];
        _monthlyInactiveCustomers = results[1];
        _genderByName = {
          for (final c in list) c.nama.toLowerCase(): c.jenisKelamin,
        };
      });
    } catch (_) {
      // Pemilih pelanggan tetap bisa dipakai setelah dimuat ulang.
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _searchQuery = value;
      _fetchData();
    });
  }

  // -------------------------------------------------------------- format

  static const _bulan = [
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

  String _periodShort(DateTime d) => DateFormat('dd-MM-yy').format(d);

  String _periodLong() {
    String fmt(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';
    return '${fmt(_startDate)} s/d ${fmt(_endDate)}';
  }

  // -------------------------------------------------------------- filter

  Future<void> _openFilter() async {
    final result = await Navigator.push<CustomerFilterResult>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerFilterSheet(
          customers: _customers,
          initialCustomer: _customer,
          initialStart: _startDate,
          initialEnd: _endDate,
          initialQuick: _quick,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _customer = result.customer;
      _startDate = result.start;
      _endDate = result.end;
      _quick = result.quick;
    });
    _fetchData();
  }

  // -------------------------------------------------------------- export

  Future<void> _showExportSheet() async {
    if (blockExportIfExpired(context)) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description: 'Download laporan pelanggan sesuai periode aktif.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _export(pdf: true);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _export(pdf: false);
        },
      ),
    );
  }

  String get _exportFilterLabel {
    final parts = <String>[_customer?.nama ?? 'Semua Pelanggan', ?_payStatus];
    return parts.join(' • ');
  }

  Future<void> _export({required bool pdf}) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final token = context.read<AuthProvider>().token ?? '';
      final outlet = context.read<AppProvider>().outlet;
      final data = await loadCustomerExportData(
        token: token,
        start: _ymd(_startDate),
        end: _ymd(_endDate),
        customerId: _customer?.id,
        statusPembayaran: _payStatus,
        genderByCustomerId: {for (final c in _customers) c.id: c.jenisKelamin},
      );
      if (!mounted) return;
      if (data.rows.isEmpty) {
        CustomToast.show(
          context,
          message: 'Belum ada data pelanggan untuk diunduh',
          isError: true,
        );
        return;
      }
      final baru = _cachedSummary?.newCustomers.length ?? 0;
      final periodLabel = _periodLong();
      final base =
          'laporan_pelanggan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}';
      if (pdf) {
        final logo = await ReportExportService.loadLogoBytes();
        final bytes = await CustomerReportPdfBuilder.build(
          CustomerPdfInput(
            outletName: outlet?.nama ?? 'Outlet',
            outletPhone: outlet?.noHp ?? '-',
            outletAddress: outlet?.alamat ?? '-',
            periodLabel: periodLabel,
            filterLabel: _exportFilterLabel,
            jumlahTransaksi: data.jumlahTransaksi,
            totalPenjualan: data.totalPenjualan,
            jumlahBatal: data.jumlahBatal,
            totalBatal: data.totalBatal,
            totalPria: data.totalPria,
            totalWanita: data.totalWanita,
            baruMendaftar: baru,
            rows: data.rows,
            logoBytes: logo,
          ),
        );
        if (!mounted) return;
        await ReportExportService.exportPdfBytes(
          context: context,
          bytes: bytes,
          fileName: '$base.pdf',
          shareTitle: 'Laporan Pelanggan $periodLabel',
        );
      } else {
        await ReportExportService.exportExcel(
          context: context,
          document: buildCustomerExcelDocument(
            data: data,
            periodLabel: periodLabel,
            filterLabel: _exportFilterLabel,
            baruMendaftar: baru,
          ),
          fileName: '$base.xlsx',
          shareTitle: 'Laporan Pelanggan $periodLabel',
        );
      }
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

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final canRead = context.watch<AuthProvider>().canReadReportAction(
      'read_customer',
    );
    return AppScaffold(
      backgroundColor: crPageBg,
      appBar: _buildAppBar(canRead),
      body: !canRead
          ? const SingleChildScrollView(
              physics: AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(top: 12),
              child: ReportAccessPlaceholder(
                icon: Icons.person_search_outlined,
                title: 'Laporan Pelanggan Terkunci',
                message:
                    'Akun ini belum punya izin untuk melihat laporan pelanggan.',
                compact: true,
              ),
            )
          : RefreshIndicator(
              color: AppPalette.primary,
              onRefresh: _fetchData,
              child: Consumer<LaporanProvider>(
                builder: (context, provider, _) => _buildBody(provider),
              ),
            ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool canRead) {
    return AppBar(
      backgroundColor: crPageBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.chevron_left, color: Colors.black87, size: 30),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'Laporan Pelanggan',
        style: TextStyle(
          color: AppPalette.ink,
          fontSize: 16,
          fontWeight: AppFont.w800,
        ),
      ),
      actions: canRead
          ? [
              ReportFilterAction(
                onPressed: _openFilter,
                active: _customer != null,
              ),
              IconButton(
                tooltip: 'Unduh',
                onPressed: _isExporting ? null : _showExportSheet,
                icon: _isExporting
                    ? const ReportExportIconSkeleton()
                    : const Icon(
                        Icons.description_outlined,
                        size: 24,
                        color: AppPalette.primary,
                      ),
              ),
            ]
          : null,
    );
  }

  Widget _buildBody(LaporanProvider provider) {
    final hasCache = _cachedHeader != null || _cachedItems.isNotEmpty;
    final refreshing = _initialLoading && hasCache;
    final summary = refreshing
        ? _cachedSummary
        : provider.customerGrowthSummary;
    final header = refreshing ? _cachedHeader : provider.allTransactionsHeader;
    final items = refreshing ? _cachedItems : provider.allTransactions;
    final loading = _initialLoading && !hasCache;
    final hasError = !loading && provider.errorMessage != null && items.isEmpty;

    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        CustomerHeroCard(
          periodText: '${_periodShort(_startDate)} - ${_periodShort(_endDate)}',
          total: header?.totalPendapatan ?? 0,
          transactions: header?.totalTransaksi ?? items.length,
          customers: summary?.totalTransactingCustomers,
          newCustomers: summary?.newCustomers.length,
          customerName: _customer?.nama,
          onClearCustomer: () {
            setState(() => _customer = null);
            _fetchData();
          },
          loading: loading,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              CrSearchBox(
                controller: _searchController,
                onChanged: _onSearchChanged,
              ),
              const SizedBox(height: 16),

              // Saat mencari, diagram dan daftar pelanggan baru disembunyikan
              // supaya hasil pencarian langsung terlihat dan mudah di-scroll.
              if (_searchQuery.trim().isEmpty) ...[
                if (!loading && summary != null) ...[
                  const SizedBox(height: 16),
                  _CustomerMonthlyActivityCard(
                    active: summary.totalTransactingCustomers,
                    inactive:
                        (summary.totalPelanggan -
                                summary.totalTransactingCustomers)
                            .clamp(0, summary.totalPelanggan),
                    male: summary.totalPria,
                    female: summary.totalWanita,
                    activeCustomers: _monthlyActiveCustomers,
                    inactiveCustomers: _monthlyInactiveCustomers,
                  ),
                ],
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      size: 16,
                      color: AppPalette.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Transaksi Pelanggan',
                      style: TextStyle(
                        color: AppPalette.ink,
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              CustomerPayStatusBar(
                selected: _payStatus,
                onSelected: (value) {
                  setState(() => _payStatus = value);
                  _fetchData();
                },
              ),
              const SizedBox(height: 14),
              if (loading)
                for (var i = 0; i < 3; i++) const CrCardSkeleton()
              else if (hasError)
                CrInfoBox(
                  icon: Icons.error_outline_rounded,
                  text:
                      'Gagal memuat data. Tarik layar ke bawah untuk mencoba lagi.',
                  onRetry: _fetchData,
                )
              else if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: EmptyStateWidget(
                    imagePath: MascotAssets.emptyTransaksi,
                    imageWidth: 120,
                    title: 'Belum Ada Transaksi',
                    message: 'Tidak ada transaksi pelanggan pada periode ini.',
                  ),
                )
              else ...[
                for (final item in items)
                  CustomerTransactionCard(
                    item: item,
                    gender: _genderByName[item.namaPelanggan.toLowerCase()],
                    onOpen: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              DetailPesananScreen(transactionId: item.id),
                        ),
                      );
                    },
                  ),
                if (provider.isLoadingMore)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
