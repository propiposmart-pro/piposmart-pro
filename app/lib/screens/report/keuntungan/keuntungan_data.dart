import 'dart:convert';

import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';

num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class KeuntunganMetode {
  final String nama;
  final double total;
  const KeuntunganMetode(this.nama, this.total);
}

class KeuntunganKategori {
  final String id;
  final String nama;
  final double total;
  const KeuntunganKategori(this.id, this.nama, this.total);
}

/// Ringkasan keuntungan satu periode (gabungan period-summary dan laba-rugi).
class KeuntunganData {
  final int totalTransaksi;
  final int transaksiSelesai;
  final int transaksiBelumLunas;
  final double piutangDp;
  final double piutangBelumLunas;
  final double topUpDeposit;
  final List<KeuntunganMetode> metode;
  final List<KeuntunganKategori> kategoriPengeluaran;
  final double pendapatanKotor;
  final double bebanOperasional;
  final double pembatalan;

  /// Rincian per hari (tanggal, pendapatan, pengeluaran, laba/rugi).
  final List<Map<String, dynamic>> harian;

  const KeuntunganData({
    required this.totalTransaksi,
    required this.transaksiSelesai,
    required this.transaksiBelumLunas,
    required this.piutangDp,
    required this.piutangBelumLunas,
    required this.topUpDeposit,
    required this.metode,
    this.kategoriPengeluaran = const [],
    required this.pendapatanKotor,
    required this.bebanOperasional,
    required this.pembatalan,
    this.harian = const [],
  });

  double get piutangTotal => piutangDp + piutangBelumLunas;
  // Nota batal sudah tidak ada di pendapatan kotor, jadi tidak dikurangkan lagi.
  double get pendapatanBersih => pendapatanKotor - bebanOperasional;
}

Future<Map<String, dynamic>> _get(
  String path,
  Map<String, String> query,
  String token,
) async {
  final url = Uri(path: path, queryParameters: query).toString();
  final response = await ApiClient.get(url, token: token);
  final Map<String, dynamic> body;
  try {
    body = jsonDecode(response.body) as Map<String, dynamic>;
  } on FormatException {
    throw Exception('Respons server tidak valid (HTTP ${response.statusCode})');
  }
  if (response.statusCode != 200 || body['status'] != true) {
    throw Exception(body['message'] ?? 'Gagal memuat laporan keuntungan');
  }
  return _map(body['data']);
}

Future<KeuntunganData> loadKeuntungan({
  required String token,
  required String start,
  required String end,
}) async {
  final q = {'start_date': start, 'end_date': end};
  final res = await Future.wait([
    _get(ApiEndpoints.reportOmsetPeriodSummary, q, token),
    _get(ApiEndpoints.reportProfitLoss, q, token),
  ]);
  final keu = _map(res[0]['keuangan']);
  final trx = _map(res[0]['transaksi']);
  final pl = res[1];
  final sum = _map(pl['summary']);

  final metode = <KeuntunganMetode>[];
  for (final e in (pl['metode_pembayaran'] as List? ?? const [])) {
    final m = _map(e);
    final nama = '${m['nama'] ?? m['metode_nama'] ?? '-'}';
    final total = _n(m['nominal'] ?? m['total']).toDouble();
    metode.add(KeuntunganMetode(nama, total));
  }
  final topUp = _n(sum['total_deposit_topup']).toDouble();
  // Top Up Deposit ditampilkan terpisah, jadi keluarkan dari daftar metode.
  metode.removeWhere((m) => m.nama.toLowerCase().contains('top up'));

  final kategori = <KeuntunganKategori>[];
  for (final e in (pl['detail_pengeluaran'] as List? ?? const [])) {
    final k = _map(e);
    final id = '${k['id'] ?? ''}';
    final nama = '${k['nama'] ?? k['kategori'] ?? 'Umum'}';
    final total = _n(k['nominal'] ?? k['total']).toDouble();
    if (total != 0) kategori.add(KeuntunganKategori(id, nama, total));
  }
  kategori.sort((a, b) => b.total.compareTo(a.total));

  return KeuntunganData(
    totalTransaksi: _n(trx['total']).toInt(),
    transaksiSelesai: _n(trx['lunas']).toInt(),
    transaksiBelumLunas: _n(trx['belum_lunas']).toInt(),
    piutangDp: _n(keu['total_dp']).toDouble(),
    piutangBelumLunas: _n(keu['total_belum_lunas']).toDouble(),
    topUpDeposit: topUp,
    metode: metode,
    kategoriPengeluaran: kategori,
    pendapatanKotor: _n(sum['total_income']).toDouble(),
    bebanOperasional: _n(sum['total_expense']).toDouble(),
    pembatalan: _n(sum['total_refund']).toDouble(),
    harian: [
      for (final e in (pl['detail_pendapatan'] as List? ?? const [])) _map(e),
    ],
  );
}
