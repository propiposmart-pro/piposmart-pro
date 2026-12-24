class ApiEndpoints {
  ApiEndpoints._();

  // Core Business
  static String get transactions => '/transactions';
  static String get performanceTransactions => '/transactions/performance';
  static String get nobuQris => '/transactions/qris/nobu';
  static String get items => '/items';

  // Master Data
  static String get diskon => '/discounts';
  static String get paymentMethods => '/payment-methods';
  static String get notaSettings => '/nota-setting';
  static String get notaLogo => '/nota-setting/logo';

  static String notaPublic(String encodedId) => '/nota/public/$encodedId';
  static const transaksiDeletions = '/transactions/deletions';
  static String notaToken(String trxId) =>
      '/transactions/nota-token?id=${Uri.encodeQueryComponent(trxId)}';

  // Finance Dashboard
  static String get financeDashboardSummary => '/finance/dashboard/summary';
  static String get financeDashboardChart => '/finance/dashboard/chart';

  // Omset
  static String get reportOmset => '/finance/report-omset';
  static String get reportOmsetDetail => '/finance/report-omset/detail';
  static String get omsetGrowth => '/finance/omset-growth';
  static String get reportOmsetSummary => '/finance/report-omset/summary';
  static String get reportAntarJemput => '/finance/antar-jemput';
  static String get reportDiskonUsage => '/finance/diskon-usage';
  static String get reportOmsetPeriodSummary =>
      '/finance/report-omset/period-summary';
  static String get reportOmsetMetode => '/finance/report-omset/metode';

  // Pengeluaran
  static String get reportExpense => '/finance/report-expense';
  static String get reportExpenseDetail => '/finance/report-expense/detail';
  static String get reportExpenseCategory => '/finance/report-expense/category';

  // Pendapatan
  static String get reportIncome => '/finance/report-income';
  static String get reportIncomeMethods => '/finance/report-income/methods';

  // Laporan Transaksi
  static String get reportTransactions => '/report/transactions';

  // Transaksi Per Layanan
  static String get reportTransaksiPerLayanan => '/report/services';

  // Piutang
  static String get reportPiutang => '/finance/report-piutang';

  // Laba Rugi
  static String get reportProfitLoss => '/finance/report-profit-loss';
  static String get reportProfitLossDetailMetode =>
      '/finance/report-profit-loss/detail-metode';
  static String get reportProfitLossDetailExpense =>
      '/finance/report-profit-loss/detail-expense';

  // Customer Reports
  static String get customerGrowthSummary => '/report-customer/growth';
  static String get customerTopCustomer => '/report-customer/top';
  static String get customerInactive => '/report-customer/inactive';
  static String get customerCoverage => '/report-customer/coverage';
}
