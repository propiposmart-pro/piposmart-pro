/// Model subscription per outlet (lihat API /subscriptions/*).
class OutletAccess {
  final String outletId;
  final String status; // TRIAL, ACTIVE, EXPIRED
  final String planCode;
  final String planNama;
  final List<String> features;
  final int maxPegawai; // 0 = tanpa batas
  final DateTime? expiresAt;
  final int daysLeft;
  final bool canTransact;

  /// Batas transaksi per hari saat langganan habis (0 = tanpa batas) dan
  /// jumlah transaksi hari ini.
  final int dailyTxLimit;
  final int txToday;

  const OutletAccess({
    required this.outletId,
    required this.status,
    required this.planCode,
    required this.planNama,
    required this.features,
    required this.maxPegawai,
    required this.expiresAt,
    required this.daysLeft,
    required this.canTransact,
    this.dailyTxLimit = 0,
    this.txToday = 0,
  });

  /// Sisa transaksi hari ini; null bila tanpa batas.
  int? get txRemaining =>
      dailyTxLimit > 0 ? (dailyTxLimit - txToday).clamp(0, dailyTxLimit) : null;

  bool get isTrial => status == 'TRIAL';
  bool get isActive => status == 'ACTIVE';
  bool get isExpired => status == 'EXPIRED';

  bool hasFeature(String link) => !isExpired && features.contains(link);

  factory OutletAccess.fromJson(Map<String, dynamic> json) {
    return OutletAccess(
      outletId: json['outlet_id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'EXPIRED',
      planCode: json['plan_code']?.toString() ?? '',
      planNama: json['plan_nama']?.toString() ?? '',
      features: (json['features'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      maxPegawai: (json['max_pegawai'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.tryParse(
        json['expires_at']?.toString() ?? '',
      )?.toLocal(),
      daysLeft: (json['days_left'] as num?)?.toInt() ?? 0,
      canTransact: json['can_transact'] == true,
      dailyTxLimit: (json['daily_tx_limit'] as num?)?.toInt() ?? 0,
      txToday: (json['tx_today'] as num?)?.toInt() ?? 0,
    );
  }
}

class PlanProduct {
  final String productId;
  final String planCode;
  final int durationMonths;
  final int bonusMonths;

  /// Harga pembayaran langsung (Duitku / transfer). 0 = tidak dijual langsung.
  final int priceIdr;

  /// Harga coret (harga normal) untuk pembayaran langsung. 0 = tanpa.
  final int compareIdr;

  /// Label promosi: [badgeRecommended], [badgeBestSeller], atau ''.
  final String badge;

  static const badgeRecommended = 'RECOMMENDED';
  static const badgeBestSeller = 'BEST_SELLER';

  const PlanProduct({
    required this.productId,
    required this.planCode,
    required this.durationMonths,
    this.bonusMonths = 0,
    this.priceIdr = 0,
    this.compareIdr = 0,
    this.badge = '',
  });

  /// Masa aktif yang didapat: durasi dasar + bonus promo.
  int get totalMonths => durationMonths + bonusMonths;

  factory PlanProduct.fromJson(Map<String, dynamic> json) => PlanProduct(
    productId: json['product_id']?.toString() ?? '',
    planCode: json['plan_code']?.toString() ?? '',
    durationMonths: (json['duration_months'] as num?)?.toInt() ?? 1,
    bonusMonths: (json['bonus_months'] as num?)?.toInt() ?? 0,
    priceIdr: (json['price_idr'] as num?)?.toInt() ?? 0,
    compareIdr: (json['compare_price_idr'] as num?)?.toInt() ?? 0,
    badge: json['badge']?.toString() ?? '',
  );
}

class SubscriptionPlan {
  final String code;
  final String nama;
  final String deskripsi;
  final List<String> features;
  final int maxPegawai;
  final List<PlanProduct> products;

  const SubscriptionPlan({
    required this.code,
    required this.nama,
    required this.deskripsi,
    required this.features,
    required this.maxPegawai,
    required this.products,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    final products =
        (json['products'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => PlanProduct.fromJson(Map<String, dynamic>.from(e)))
            .toList()
          ..sort((a, b) => a.durationMonths.compareTo(b.durationMonths));
    return SubscriptionPlan(
      code: json['code']?.toString() ?? '',
      nama: json['nama']?.toString() ?? '',
      deskripsi: json['deskripsi']?.toString() ?? '',
      features: (json['features'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      maxPegawai: (json['max_pegawai'] as num?)?.toInt() ?? 0,
      products: products,
    );
  }
}

class SubscriptionPurchaseRecord {
  final String planCode;
  final int durationMonths;
  final String store;
  final DateTime? periodStart;
  final DateTime? periodEnd;

  const SubscriptionPurchaseRecord({
    required this.planCode,
    required this.durationMonths,
    required this.store,
    required this.periodStart,
    required this.periodEnd,
  });

  factory SubscriptionPurchaseRecord.fromJson(Map<String, dynamic> json) =>
      SubscriptionPurchaseRecord(
        planCode: json['plan_code']?.toString() ?? '',
        durationMonths: (json['duration_months'] as num?)?.toInt() ?? 0,
        store: json['store']?.toString() ?? '',
        periodStart: DateTime.tryParse(
          json['period_start']?.toString() ?? '',
        )?.toLocal(),
        periodEnd: DateTime.tryParse(
          json['period_end']?.toString() ?? '',
        )?.toLocal(),
      );
}

/// Label ramah pengguna untuk feature link dari backend.
const Map<String, String> featureLabels = {
  'INVENTORY': 'Inventory & stok',
  'ATTENDANCE': 'Absensi pegawai',
  'REPORT_DEPOSIT': 'Laporan deposit',
  'REPORT_DEBT': 'Laporan hutang/piutang',
  'REPORT_CUSTOMER_GROWTH': 'Laporan pelanggan',
  'REPORT_SERVICE_SUMMARY': 'Laporan per layanan',
  'PAYROLL': 'Payroll / penggajian',
  'REPORT_PROFIT_LOSS': 'Laporan laba-rugi',
  'KARYAWAN_PERFORMANCE': 'Performa karyawan',
};

/// Fitur dasar yang tersedia di semua paket (tidak dikunci per paket).
const List<String> coreBenefits = [
  'Transaksi tanpa batas',
  'Nota digital & cetak struk',
  'Status pesanan & rak',
  'Kelola pelanggan',
  'Layanan, harga, diskon & parfum',
  'Catat pengeluaran',
  'Laporan omset & pendapatan',
];

/// Rekening tujuan transfer manual.
class BankAccount {
  final String bank;
  final String number;
  final String name;

  const BankAccount({
    required this.bank,
    required this.number,
    required this.name,
  });

  factory BankAccount.fromJson(Map<String, dynamic> json) => BankAccount(
    bank: json['bank']?.toString() ?? '',
    number: json['number']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
  );
}

/// Metode pembayaran langsung yang aktif di server.
class PaymentOptions {
  final bool duitkuEnabled;
  final bool manualEnabled;
  final List<BankAccount> bankAccounts;

  const PaymentOptions({
    this.duitkuEnabled = false,
    this.manualEnabled = false,
    this.bankAccounts = const [],
  });

  factory PaymentOptions.fromJson(Map<String, dynamic> json) => PaymentOptions(
    duitkuEnabled: json['duitku_enabled'] == true,
    manualEnabled: json['manual_enabled'] == true,
    bankAccounts: (json['bank_accounts'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => BankAccount.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

/// Order pembayaran membership lewat Duitku atau transfer manual.
class PaymentOrder {
  final String id;
  final String outletId;
  final String productId;
  final String planCode;
  final int durationMonths;
  final int baseAmount;
  final int uniqueCode;
  final int amount;
  final String method; // DUITKU, MANUAL
  final String kind; // MEMBERSHIP, TOPUP
  final int bonus; // top up: bonus saldo
  final String
  status; // PENDING, WAITING_REVIEW, PAID, REJECTED, EXPIRED, CANCELLED
  final String redirectUrl;
  final String proofUrl;
  final String rejectReason;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  const PaymentOrder({
    required this.id,
    required this.outletId,
    required this.productId,
    required this.planCode,
    required this.durationMonths,
    required this.baseAmount,
    required this.uniqueCode,
    required this.amount,
    required this.method,
    required this.status,
    this.kind = 'MEMBERSHIP',
    this.bonus = 0,
    this.redirectUrl = '',
    this.proofUrl = '',
    this.rejectReason = '',
    this.expiresAt,
    this.createdAt,
  });

  bool get isManual => method == 'MANUAL';
  bool get isTopup => kind == 'TOPUP';
  bool get isPending => status == 'PENDING';
  bool get isWaitingReview => status == 'WAITING_REVIEW';
  bool get isRejected => status == 'REJECTED';
  bool get isPaid => status == 'PAID';

  /// Order yang masih perlu tindakan pembeli atau admin.
  bool get isOpen => isPending || isWaitingReview || isRejected;

  /// Pembeli masih boleh mengunggah bukti (pertama kali atau setelah ditolak).
  bool get canUploadProof => isManual && (isPending || isRejected);

  String get statusLabel => switch (status) {
    'PENDING' => isManual ? 'Menunggu transfer' : 'Menunggu pembayaran',
    'WAITING_REVIEW' => 'Bukti sedang diverifikasi',
    'PAID' => 'Lunas',
    'REJECTED' => 'Bukti ditolak',
    'EXPIRED' => 'Kedaluwarsa',
    'CANCELLED' => 'Dibatalkan',
    _ => status,
  };

  String get methodLabel => isManual ? 'Transfer bank' : 'QRIS / VA / e-wallet';

  factory PaymentOrder.fromJson(Map<String, dynamic> json) => PaymentOrder(
    id: json['id']?.toString() ?? '',
    outletId: json['outlet_id']?.toString() ?? '',
    productId: json['product_id']?.toString() ?? '',
    planCode: json['plan_code']?.toString() ?? '',
    durationMonths: (json['duration_months'] as num?)?.toInt() ?? 0,
    baseAmount: (json['base_amount'] as num?)?.toInt() ?? 0,
    uniqueCode: (json['unique_code'] as num?)?.toInt() ?? 0,
    amount: (json['amount'] as num?)?.toInt() ?? 0,
    method: json['method']?.toString() ?? '',
    status: json['status']?.toString() ?? '',
    kind: json['kind']?.toString().isNotEmpty == true
        ? json['kind'].toString()
        : 'MEMBERSHIP',
    bonus: (json['bonus'] as num?)?.toInt() ?? 0,
    redirectUrl: json['redirect_url']?.toString() ?? '',
    proofUrl: json['proof_url']?.toString() ?? '',
    rejectReason: json['reject_reason']?.toString() ?? '',
    expiresAt: DateTime.tryParse(
      json['expires_at']?.toString() ?? '',
    )?.toLocal(),
    createdAt: DateTime.tryParse(
      json['created_at']?.toString() ?? '',
    )?.toLocal(),
  );
}

/// Pratinjau konversi sisa paket lama saat pindah paket (dihitung server).
class UpgradeQuote {
  final String? fromPlan;
  final String toPlan;
  final int remainingDays;
  final int extraDays;
  final bool downgrade;

  const UpgradeQuote({
    this.fromPlan,
    required this.toPlan,
    required this.remainingDays,
    required this.extraDays,
    required this.downgrade,
  });

  factory UpgradeQuote.fromJson(Map<String, dynamic> j) => UpgradeQuote(
    fromPlan: (j['from_plan'] as String?)?.isEmpty ?? true
        ? null
        : j['from_plan'] as String,
    toPlan: j['to_plan']?.toString() ?? '',
    remainingDays: (j['remaining_days'] as num?)?.toInt() ?? 0,
    extraDays: (j['extra_days'] as num?)?.toInt() ?? 0,
    downgrade: j['downgrade'] == true,
  );
}

/// Nominal top up saldo owner (satu katalog untuk semua platform).
class TopupPackage {
  final String id;
  final int amount;
  final int bonus;
  final String iosProductId;

  const TopupPackage({
    required this.id,
    required this.amount,
    required this.bonus,
    required this.iosProductId,
  });

  int get credit => amount + bonus;

  factory TopupPackage.fromJson(Map<String, dynamic> j) => TopupPackage(
    id: j['id']?.toString() ?? '',
    amount: (j['amount'] as num?)?.toInt() ?? 0,
    bonus: (j['bonus'] as num?)?.toInt() ?? 0,
    iosProductId: j['ios_product_id']?.toString() ?? '',
  );
}

/// Satu mutasi saldo owner.
class WalletEntry {
  final int id;
  final String type; // TOPUP, BONUS, PURCHASE, ADJUST, REFUND
  final int amount;
  final int balanceAfter;
  final String outletId;
  final String note;
  final DateTime? createdAt;

  const WalletEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    this.outletId = '',
    this.note = '',
    this.createdAt,
  });

  String get typeLabel => switch (type) {
    'TOPUP' => 'Top up',
    'BONUS' => 'Bonus top up',
    'PURCHASE' => 'Membership',
    'ADJUST' => 'Koreksi admin',
    'REFUND' => 'Refund App Store',
    _ => type,
  };

  factory WalletEntry.fromJson(Map<String, dynamic> j) => WalletEntry(
    id: (j['id'] as num?)?.toInt() ?? 0,
    type: j['type']?.toString() ?? '',
    amount: (j['amount'] as num?)?.toInt() ?? 0,
    balanceAfter: (j['balance_after'] as num?)?.toInt() ?? 0,
    outletId: j['outlet_id']?.toString() ?? '',
    note: j['note']?.toString() ?? '',
    createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal(),
  );
}

/// Saldo owner, paket top up aktif, dan mutasi terakhir.
class WalletSummary {
  final int balance;
  final List<TopupPackage> packages;
  final List<WalletEntry> entries;

  const WalletSummary({
    this.balance = 0,
    this.packages = const [],
    this.entries = const [],
  });

  factory WalletSummary.fromJson(Map<String, dynamic> j) => WalletSummary(
    balance: (j['balance'] as num?)?.toInt() ?? 0,
    packages: (j['packages'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => TopupPackage.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    entries: (j['entries'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => WalletEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

/// Biaya upgrade sisa masa aktif: paket naik, tanggal habis tetap.
class RemainderQuote {
  final bool available;
  final int amount;
  final int remainingDays;
  final DateTime? expiresAt;

  const RemainderQuote({
    required this.available,
    required this.amount,
    required this.remainingDays,
    this.expiresAt,
  });

  factory RemainderQuote.fromJson(Map<String, dynamic> j) => RemainderQuote(
    available: j['available'] == true,
    amount: (j['amount'] as num?)?.toInt() ?? 0,
    remainingDays: (j['remaining_days'] as num?)?.toInt() ?? 0,
    expiresAt: DateTime.tryParse(j['expires_at']?.toString() ?? '')?.toLocal(),
  );
}
