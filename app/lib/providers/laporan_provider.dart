import 'dart:convert';
import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/screens/report/omset/sales_export_data.dart';
import 'package:piposmart_pro/core/utils/api_client.dart' show ApiClient;
import 'package:piposmart_pro/core/utils/user_friendly_error.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'dart:async';
import 'package:piposmart_pro/core/utils/report_export_pagination.dart';
import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/data/models/income_detail_model.dart';

part 'laporan_api_part.dart';

/// Agregat server-side untuk laporan detail berpaginasi (omset/pengeluaran/
/// pendapatan). Berisi total baris & total nominal atas SELURUH data terfilter,
/// sehingga kartu ringkasan tidak perlu menunggu semua halaman dimuat.
class ReportDetailHeader {
  final int totalTransaksi;
  final double totalNominal;

  const ReportDetailHeader({this.totalTransaksi = 0, this.totalNominal = 0});

  factory ReportDetailHeader.fromJson(Map<String, dynamic> json) {
    return ReportDetailHeader(
      totalTransaksi: (json['total_transaksi'] as num?)?.toInt() ?? 0,
      totalNominal: (json['total_nominal'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LaporanProvider extends ChangeNotifier {
  Timer? _refreshDebounce;
  // Data ekspor Laporan Penjualan (ringkasan periode + semua nota), disimpan
  // per rentang agar buka ulang layar dan export tidak memanggil backend lagi.
  String? _salesExportKey;
  Future<SalesExportData>? _salesExportFuture;

  bool _isLoading = false;
  bool _isFetching = false;
  String? _errorMessage;

  // --- Real-time WebSocket Event Subscription & Cache ---
  StreamSubscription? _eventSubscription;
  String? _lastToken;

  // Last Income Report query parameters
  String? _lastIncomeStartDate;
  String? _lastIncomeEndDate;
  String? _lastIncomeMetodePembayaran;

  // Last Income Detail query parameters
  String? _lastDetailStartDate;
  String? _lastDetailEndDate;
  String? _lastDetailMetodeNama;
  String? _lastDetailSumber;

  // Last All Transactions query parameters
  String? _lastAllTransactionsStartDate;
  String? _lastAllTransactionsEndDate;
  String? _lastAllTransactionsStatusOrder;
  String _lastServiceStatus = 'exclude';
  String? _lastAllTransactionsStatusPembayaran;
  String? _lastAllTransactionsSearch;
  String? _lastAllTransactionsCustomerId;
  int _currentAllTransactionsPage = 1;

  // Last Customer Report query parameters
  String? _lastCustomerGrowthStartDate;
  String? _lastCustomerGrowthEndDate;
  String? _lastCustomerGrowthJenisKelamin;
  String? _lastCustomerDetailStartDate;
  String? _lastCustomerDetailEndDate;

  // Beberapa aksi (mis. pembayaran) memancarkan lebih dari satu event dalam
  // waktu berdekatan. Satukan refresh agar laporan tidak menembak endpoint
  // yang sama berulang kali.

  FinanceSummary? _summary;
  List<FinanceChartData> _chartData = [];

  List<OmsetReport> _omsetReport = [];
  Map<String, dynamic> _omsetHeader = {};
  bool _hasMoreOmsetReport = true;
  int _omsetReportPage = 1;
  String? _lastOmsetStart, _lastOmsetEnd, _lastOmsetStatus;
  List<OmsetDetail> _omsetDetail = [];
  ReportDetailHeader? _omsetDetailHeader;
  String? _lastOmsetDetailDate;
  String? _lastOmsetDetailEndDate;
  String? _lastOmsetDetailStatus;
  Map<String, String> _lastOmsetDetailExtra = {};
  String _lastOmsetDetailSearch = '';
  int _currentOmsetDetailPage = 1;

  List<OmsetDetail> _allTransactions = [];
  TransactionHeader? _allTransactionsHeader;

  List<ExpenseAnalisa> _expenseAnalisa = [];
  bool _hasMoreExpenseReport = true;
  int _expenseReportPage = 1;
  String? _lastExpenseStart, _lastExpenseEnd;
  ExpenseSummary? _expenseSummary;
  List<ExpenseByCategory> _expenseByCategory = [];
  List<ExpenseDetail> _expenseDetail = [];
  ReportDetailHeader? _expenseDetailHeader;
  String? _lastExpenseDetailStart, _lastExpenseDetailEnd;
  int _expenseDetailPage = 1;

  double _totalIncome = 0;
  int _incomeTotalDays = 0;
  List<IncomeReport> _incomeReport = [];
  List<IncomeReport> _allIncomeReport = [];
  bool _hasMoreIncomeReport = true;
  int _incomeReportPage = 1;
  List<PaymentMethod> _incomeMethods = [];
  List<IncomeDetailTransaction> _incomeDetailList = [];
  ReportDetailHeader? _incomeDetailHeader;
  bool _hasMoreIncomeDetail = true;

  List<PiutangReport> _piutangReport = [];
  PiutangSummary? _piutangSummary;
  bool _hasMorePiutang = true;
  int _currentPiutangPage = 1;
  String? _lastPiutangToken;
  String? _lastPiutangStartDate;
  String? _lastPiutangEndDate;
  String? _lastPiutangSearch;
  String? _lastPiutangStatus;

  ProfitLossReport? _profitLossReport;
  ProfitLossReport? _profitLossReportLastMonth;
  List<ProfitLossDetailMetode> _profitLossDetailMetode = [];
  List<ProfitLossDetailPengeluaran> _profitLossDetailPengeluaran = [];

  List<TransaksiLayananItem> _transaksiPerLayanan = [];
  TransaksiPerLayananHeader? _transaksiPerLayananHeader;
  bool _hasMoreTransaksiPerLayanan = true;
  int _transaksiPerLayananPage = 1;
  String? _lastServiceToken, _lastServiceStart, _lastServiceEnd;

  CustomerGrowthSummary? _customerGrowthSummary;
  TopCustomerPodiumData? _topCustomerData;
  bool _isLoadingMoreTopCustomer = false;
  TopCustomerPodiumData? _customerDetailActiveData;
  TopCustomerPodiumData? _customerDetailInactiveData;
  String? _customerDetailCacheKey;
  bool _isLoadingMoreCustomer = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool _isLoadingMore = false;
  bool get isLoadingMore => _isLoadingMore;
  bool get isLoadingMoreCustomer => _isLoadingMoreCustomer;

  bool _hasMoreOmset = true;
  bool get hasMoreOmset => _hasMoreOmset;

  bool _hasMoreExpense = true;
  bool get hasMoreExpense => _hasMoreExpense;

  bool _hasMoreTransactions = true;
  bool get hasMoreTransactions => _hasMoreTransactions;

  List<IncomeDetailTransaction> get incomeDetailList => _incomeDetailList;
  ReportDetailHeader? get incomeDetailHeader => _incomeDetailHeader;
  bool get hasMoreIncomeDetail => _hasMoreIncomeDetail;
  bool get hasMorePiutang => _hasMorePiutang;
  bool get hasMoreIncomeReport => _hasMoreIncomeReport;
  bool get hasMoreOmsetReport => _hasMoreOmsetReport;
  bool get hasMoreExpenseReport => _hasMoreExpenseReport;

  FinanceSummary? get summary => _summary;
  List<FinanceChartData> get chartData => _chartData;

  List<OmsetReport> get omsetReport => _omsetReport;
  Map<String, dynamic> get omsetHeader => _omsetHeader;
  List<OmsetDetail> get omsetDetail => _omsetDetail;
  ReportDetailHeader? get omsetDetailHeader => _omsetDetailHeader;

  List<OmsetDetail> get allTransactions => _allTransactions;
  TransactionHeader? get allTransactionsHeader => _allTransactionsHeader;

  List<ExpenseAnalisa> get expenseAnalisa => _expenseAnalisa;
  ExpenseSummary? get expenseSummary => _expenseSummary;
  List<ExpenseByCategory> get expenseByCategory => _expenseByCategory;
  List<ExpenseDetail> get expenseDetail => _expenseDetail;
  ReportDetailHeader? get expenseDetailHeader => _expenseDetailHeader;

  double get totalIncome => _totalIncome;
  List<IncomeReport> get incomeReport => _incomeReport;
  int get incomeTotalDays => _incomeTotalDays;
  List<IncomeReport> get allIncomeReport => _allIncomeReport;
  List<PaymentMethod> get incomeMethods => _incomeMethods;

  List<PiutangReport> get piutangReport => _piutangReport;
  PiutangSummary? get piutangSummary => _piutangSummary;

  ProfitLossReport? get profitLossReport => _profitLossReport;
  ProfitLossReport? get profitLossReportLastMonth => _profitLossReportLastMonth;
  List<ProfitLossDetailMetode> get profitLossDetailMetode =>
      _profitLossDetailMetode;
  List<ProfitLossDetailPengeluaran> get profitLossDetailPengeluaran =>
      _profitLossDetailPengeluaran;

  List<TransaksiLayananItem> get transaksiPerLayanan => _transaksiPerLayanan;
  TransaksiPerLayananHeader? get transaksiPerLayananHeader =>
      _transaksiPerLayananHeader;
  bool get hasMoreTransaksiPerLayanan => _hasMoreTransaksiPerLayanan;

  CustomerGrowthSummary? get customerGrowthSummary => _customerGrowthSummary;
  TopCustomerPodiumData? get topCustomerData => _topCustomerData;
  bool get isLoadingMoreTopCustomer => _isLoadingMoreTopCustomer;
  bool get hasMoreTopCustomer => _topCustomerData?.hasMore ?? false;

  int get customerTotalPelanggan =>
      _customerGrowthSummary?.totalTransactingCustomers ?? 0;
  int get customerTotalPria => _customerGrowthSummary?.transactingPria ?? 0;
  int get customerTotalWanita => _customerGrowthSummary?.transactingWanita ?? 0;
  int get customerGrowthNewTotal => _customerGrowthSummary?.totalPelanggan ?? 0;
  int get customerTransactionOrder => _customerGrowthSummary?.totalOrder ?? 0;
  double get customerTransactionNominal =>
      _customerGrowthSummary?.totalNominal ?? 0;
  List<CustomerGrowthTableRow> get customerGrowthTableRows =>
      _customerGrowthSummary?.detailTable ?? [];
  List<CustomerChartData> get customerChartData =>
      _customerGrowthSummary?.chartData ?? [];
  List<TopCustomerItem> get customerPodium => _topCustomerData?.podium ?? [];
  List<TopCustomerItem> get customerOthers => _topCustomerData?.others ?? [];

  double get percentLabaRugi {
    final current = _profitLossReport;
    final lastMonth = _profitLossReportLastMonth;

    if (current == null || lastMonth == null) return 0.0;
    if (lastMonth.labaRugi == 0) return 0.0;

    final percent =
        ((current.labaRugi - lastMonth.labaRugi) / lastMonth.labaRugi.abs()) *
        100;
    return percent.clamp(-100.0, 100.0);
  }

  String _buildUrl(String base, Map<String, String?> params) {
    params.removeWhere((_, value) => value == null || value.isEmpty);

    if (params.isEmpty) return base;

    return Uri.parse(base).replace(queryParameters: params).toString();
  }

  String? _mapStatusPembayaran(String? uiStatus) {
    if (uiStatus == null) return null;

    switch (uiStatus) {
      case 'lunas':
      case 'Lunas':
        return 'Lunas';
      case 'belum_lunas':
      case 'Belum Lunas':
        return 'Belum Lunas';
      default:
        return uiStatus;
    }
  }

  /// Muat halaman berikutnya untuk daftar "Semua Data Transaksi".
  /// Memakai filter terakhir yang tersimpan agar konsisten dengan page 1.

  /// Muat halaman berikutnya untuk "Detail Omset" (rincian transaksi per hari).
  /// Memakai parameter terakhir agar konsisten dengan page 1.

  /// Distribusi pengeluaran per kategori untuk periode terpilih.

  /// Memuat halaman berikutnya dari daftar pengeluaran terbaru.

  bool get isFetching => _isFetching;

  /// Export reads every page independently of the visible list and its cache.

  LaporanProvider() {
    _listenToEvents();
  }

  void dispose() {
    _refreshDebounce?.cancel();
    _eventSubscription?.cancel();
    super.dispose();
  }
}
