/// Data halaman Ringkasan (GET /finance/ringkasan).
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class RingkasanChartPoint {
  final DateTime date;
  final double penjualan;
  final double pendapatan;
  final double pengeluaran;

  const RingkasanChartPoint({
    required this.date,
    required this.penjualan,
    required this.pendapatan,
    required this.pengeluaran,
  });

  factory RingkasanChartPoint.fromJson(Map<String, dynamic> j) =>
      RingkasanChartPoint(
        date:
            DateTime.tryParse('${j['date']}'.split('T').first) ??
            DateTime.now(),
        penjualan: _d(j['omset']),
        pendapatan: _d(j['income']),
        pengeluaran: _d(j['expense']),
      );
}

class RingkasanKeuangan {
  final double penjualan;
  final double lunasLangsung;
  final double pelunasan;
  final double dp;
  final double topUpDeposit;
  final double pendapatanTransaksi;
  final double pendapatanKotor;
  final double piutangBelumLunas;
  final double piutangTagihan;
  final double piutangDeposit;
  final double akanDidapat;
  final double pengeluaran;
  final double pembatalan;
  final double totalPengeluaran;
  final double pendapatanBersih;

  const RingkasanKeuangan({
    this.penjualan = 0,
    this.lunasLangsung = 0,
    this.pelunasan = 0,
    this.dp = 0,
    this.topUpDeposit = 0,
    this.pendapatanTransaksi = 0,
    this.pendapatanKotor = 0,
    this.piutangBelumLunas = 0,
    this.piutangTagihan = 0,
    this.piutangDeposit = 0,
    this.akanDidapat = 0,
    this.pengeluaran = 0,
    this.pembatalan = 0,
    this.totalPengeluaran = 0,
    this.pendapatanBersih = 0,
  });

  factory RingkasanKeuangan.fromJson(Map<String, dynamic> j) =>
      RingkasanKeuangan(
        penjualan: _d(j['penjualan']),
        lunasLangsung: _d(j['lunas_langsung']),
        pelunasan: _d(j['pelunasan']),
        dp: _d(j['dp']),
        topUpDeposit: _d(j['top_up_deposit']),
        pendapatanTransaksi: _d(j['pendapatan_transaksi']),
        pendapatanKotor: _d(j['pendapatan_kotor']),
        piutangBelumLunas: _d(j['piutang_belum_lunas']),
        piutangTagihan: _d(j['piutang_tagihan']),
        piutangDeposit: _d(j['piutang_deposit']),
        akanDidapat: _d(j['akan_didapat']),
        pengeluaran: _d(j['pengeluaran']),
        pembatalan: _d(j['pembatalan']),
        totalPengeluaran: _d(j['total_pengeluaran']),
        pendapatanBersih: _d(j['pendapatan_bersih']),
      );
}

class RingkasanTransaksi {
  final int reguler;
  final int lunasDibatalkan;
  final int tidakLunas;
  final int dp;
  final int depositSatuan;
  final int depositNominal;
  final int total;
  final int topUpDeposit;
  final int konsumenBaru;
  final int konsumenLama;

  const RingkasanTransaksi({
    this.reguler = 0,
    this.lunasDibatalkan = 0,
    this.tidakLunas = 0,
    this.dp = 0,
    this.depositSatuan = 0,
    this.depositNominal = 0,
    this.total = 0,
    this.topUpDeposit = 0,
    this.konsumenBaru = 0,
    this.konsumenLama = 0,
  });

  factory RingkasanTransaksi.fromJson(Map<String, dynamic> j) =>
      RingkasanTransaksi(
        reguler: _i(j['reguler']),
        lunasDibatalkan: _i(j['lunas_dibatalkan']),
        tidakLunas: _i(j['tidak_lunas']),
        dp: _i(j['dp']),
        depositSatuan: _i(j['deposit_satuan']),
        depositNominal: _i(j['deposit_nominal']),
        total: _i(j['total']),
        topUpDeposit: _i(j['top_up_deposit']),
        konsumenBaru: _i(j['konsumen_baru']),
        konsumenLama: _i(j['konsumen_lama']),
      );
}

class RingkasanData {
  final List<RingkasanChartPoint> chart;
  final RingkasanKeuangan keuangan;
  final RingkasanTransaksi transaksi;

  const RingkasanData({
    required this.chart,
    required this.keuangan,
    required this.transaksi,
  });

  factory RingkasanData.fromJson(Map<String, dynamic> j) => RingkasanData(
    chart: (j['chart'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => RingkasanChartPoint.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    keuangan: RingkasanKeuangan.fromJson(
      Map<String, dynamic>.from(j['keuangan'] as Map? ?? const {}),
    ),
    transaksi: RingkasanTransaksi.fromJson(
      Map<String, dynamic>.from(j['transaksi'] as Map? ?? const {}),
    ),
  );
}
