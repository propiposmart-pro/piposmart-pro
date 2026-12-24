import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';

/// Data mentah untuk export Laporan Penjualan (PDF dan Excel).
class SalesExportData {
  final Map<String, dynamic> summary;
  final List<Map<String, dynamic>> transactions;

  const SalesExportData({required this.summary, required this.transactions});
}

Future<Map<String, dynamic>> _getData(
  String path,
  Map<String, String> query,
  String token,
) async {
  final url = Uri(path: path, queryParameters: query).toString();
  final response = await ApiClient.get(url, token: token);
  if (response.statusCode == 404) {
    throw Exception(
      'Endpoint $path belum tersedia di server. Deploy backend terbaru.',
    );
  }
  final Map<String, dynamic> body;
  try {
    body = jsonDecode(response.body) as Map<String, dynamic>;
  } on FormatException {
    throw Exception('Respons server tidak valid (HTTP ${response.statusCode})');
  }
  if (response.statusCode != 200 || body['status'] != true) {
    throw Exception(body['message'] ?? 'Gagal memuat data export');
  }
  return (body['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
}

/// Ambil ringkasan dan seluruh nota (semua halaman) pada rentang, dengan
/// filter yang sama dengan layar Laporan Penjualan (summary dan detail).
Future<SalesExportData> loadSalesExportData({
  required String token,
  required String start,
  required String end,
  String? statusBayar,
  String? statusPesanan,
  String? metode,
  String? pelangganId,
}) async {
  final filters = <String, String>{};
  void put(String key, String? value) {
    if (value != null && value.trim().isNotEmpty) filters[key] = value;
  }

  put('status_pembayaran', statusBayar);
  put('status_pesanan', statusPesanan);
  put('metode', metode);
  put('pelanggan_id', pelangganId);

  // Ringkasan memakai endpoint yang sama dengan layar (mendukung filter).
  final summary = await _getData(ApiEndpoints.reportOmsetSummary, {
    'date': start,
    'end_date': end,
    ...filters,
  }, token);

  final rows = <Map<String, dynamic>>[];
  var page = 1;
  while (true) {
    final data = await _getData(ApiEndpoints.reportOmsetDetail, {
      'date': start,
      'end_date': end,
      ...filters,
      'page': '$page',
      'limit': '100',
    }, token);
    // Endpoint detail mengembalikan daftar nota di field `data`, dengan
    // `total` untuk seluruh hasil.
    final list = (data['data'] as List? ?? const []);
    rows.addAll(list.whereType<Map<String, dynamic>>());
    final total = (data['total'] as num?)?.toInt() ?? 0;
    if (list.isEmpty || rows.length >= total) break;
    page++;
  }

  return SalesExportData(summary: summary, transactions: rows);
}

num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

Map<String, dynamic> _map(dynamic v) =>
    v is Map<String, dynamic> ? v : <String, dynamic>{};

/// Dokumen Excel Laporan Penjualan: isi sama dengan PDF (kartu total,
/// ringkasan dua kolom, tabel nota, dan kategori layanan).
ReportPdfDocument buildSalesExcelDocument({
  required SalesExportData data,
  required String periodLabel,
  required String filterLabel,
}) {
  final keuangan = _map(data.summary['keuangan']);
  final transaksi = _map(data.summary['transaksi']);
  final layanan = (data.summary['layanan'] as List? ?? const [])
      .map(_map)
      .toList();

  String rp(dynamic v) => ReportExportBuilder.formatRupiah(_n(v));
  String cnt(dynamic v) => '${_n(v)} Transaksi';

  final left = <List<String>>[
    [
      'Total Diskon',
      rp(keuangan['total_diskon']),
      'Transaksi Diskon',
      cnt(transaksi['diskon']),
    ],
    ['Total Pembulatan', rp(keuangan['total_pembulatan']), '', ''],
    [
      'DP Diterima',
      rp(keuangan['total_dp']),
      'Transaksi DP',
      cnt(transaksi['dp']),
    ],
    [
      'Total Lunas',
      rp(keuangan['total_lunas']),
      'Transaksi Lunas',
      cnt(transaksi['lunas']),
    ],
    [
      'Total Belum Lunas',
      rp(keuangan['total_belum_lunas']),
      'Transaksi Belum Lunas',
      cnt(transaksi['belum_lunas']),
    ],
    [
      'Deposit',
      rp(keuangan['total_deposit']),
      'Transaksi Deposit',
      cnt(transaksi['deposit']),
    ],
    [
      'Total Batal Lunas (Refund)',
      rp(keuangan['total_batal_lunas']),
      'Batal Lunas',
      cnt(transaksi['batal_lunas']),
    ],
    [
      'Total Batal Belum Lunas',
      rp(keuangan['total_batal_belum_lunas']),
      'Batal Belum Lunas',
      cnt(transaksi['batal_belum_lunas']),
    ],
  ];

  final transactionRows = data.transactions
      .map(
        (r) => [
          '${r['tr_invoice'] ?? r['id'] ?? '-'}',
          ReportExportBuilder.formatTableDate(r['created_at']),
          '${r['pelanggan_nama'] ?? '-'}',
          '${r['status_order'] ?? '-'}',
          '${r['status_pembayaran'] ?? '-'}',
          rp(r['dp_amount']),
          rp(r['potongan_diskon']),
          rp(r['total_akhir']),
          '${r['metode_pembayaran'] ?? '-'}',
        ],
      )
      .toList();

  final layananRows = layanan
      .map(
        (e) => [
          '${e['kategori'] ?? '-'}',
          '${e['nama'] ?? '-'}',
          '${_n(e['qty'])}',
          '${e['satuan'] ?? ''}',
        ],
      )
      .toList();

  return ReportPdfDocument(
    appName: 'Piposmart Pro',
    title: 'Laporan Penjualan',
    subtitle:
        'Ringkasan penjualan per periode berdasarkan transaksi yang tercatat di aplikasi.',
    periodLabel: periodLabel,
    filterLabel: filterLabel,
    primaryValue: rp(keuangan['total_penjualan']),
    primaryCaption: 'Total penjualan periode ini',
    metrics: [
      ReportPdfMetric(
        title: 'Total Penjualan',
        value: rp(keuangan['total_penjualan']),
        background: PdfColor.fromHex(AppPalette.primaryPaleHex),
        accent: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      ReportPdfMetric(
        title: 'Total Pendapatan Kotor',
        value: rp(keuangan['pendapatan_kotor']),
        background: PdfColor.fromHex('#F5F8FF'),
        accent: PdfColor.fromHex('#3B82F6'),
      ),
      ReportPdfMetric(
        title: 'Total Transaksi',
        value: '${_n(transaksi['total'])}',
        background: PdfColor.fromHex('#F3FBF6'),
        accent: PdfColor.fromHex('#10B981'),
      ),
    ],
    tables: [
      ReportPdfTable(
        title: 'Ringkasan',
        headers: const ['Daftar', 'Total', 'Daftar', 'Total'],
        rows: left,
      ),
      ReportPdfTable(
        title: 'Daftar Nota',
        headers: const [
          'Nomor Transaksi',
          'Tanggal Transaksi',
          'Pelanggan',
          'Status Pesanan',
          'Status Pembayaran',
          'DP',
          'Diskon',
          'Harga Penjualan',
          'Metode Bayar',
        ],
        rows: transactionRows,
      ),
      ReportPdfTable(
        title: 'Kategori Layanan',
        headers: const ['Kategori', 'Layanan', 'Qty', 'Satuan'],
        rows: layananRows,
      ),
    ],
  );
}
