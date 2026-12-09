import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/customer_report_pdf_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';

/// Hasil olah data untuk export Laporan Pelanggan (PDF dan Excel).
class CustomerExportData {
  final List<CustomerExportRow> rows;
  final int jumlahTransaksi;
  final double totalPenjualan;
  final int jumlahBatal;
  final double totalBatal;
  final int totalPria;
  final int totalWanita;

  const CustomerExportData({
    required this.rows,
    required this.jumlahTransaksi,
    required this.totalPenjualan,
    required this.jumlahBatal,
    required this.totalBatal,
    required this.totalPria,
    required this.totalWanita,
  });
}

num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

bool _isBatal(Map<String, dynamic> r) =>
    '${r['status_order'] ?? ''}'.toLowerCase().contains('batal');

/// Ambil seluruh transaksi pada rentang (semua halaman, mengikuti filter
/// aktif) lalu kelompokkan per pelanggan.
Future<CustomerExportData> loadCustomerExportData({
  required String token,
  required String start,
  required String end,
  String? customerId,
  String? statusPembayaran,
  Map<String, String> genderByCustomerId = const {},
}) async {
  final rows = <Map<String, dynamic>>[];
  var page = 1;
  while (true) {
    final url = Uri(
      path: ApiEndpoints.reportTransactions,
      queryParameters: {
        'start_date': start,
        'end_date': end,
        if (customerId != null && customerId.isNotEmpty)
          'customer_id': customerId,
        if (statusPembayaran != null && statusPembayaran.isNotEmpty)
          'status_pembayaran': statusPembayaran,
        'page': '$page',
        'limit': '200',
      },
    ).toString();
    final response = await ApiClient.get(url, token: token);
    final Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw Exception(
        'Respons server tidak valid (HTTP ${response.statusCode})',
      );
    }
    if (response.statusCode != 200 || body['status'] != true) {
      throw Exception(body['message'] ?? 'Gagal memuat data export');
    }
    final data = (body['data'] as Map<String, dynamic>?) ?? {};
    final list = (data['data'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    rows.addAll(list);
    final total = (data['total'] as num?)?.toInt() ?? 0;
    if (list.isEmpty || rows.length >= total) break;
    page++;
  }

  final byCustomer = <String, _Agg>{};
  var jumlah = 0;
  var penjualan = 0.0;
  var batal = 0;
  var totalBatal = 0.0;
  for (final r in rows) {
    final pel = r['pelanggan'] is Map<String, dynamic>
        ? r['pelanggan'] as Map<String, dynamic>
        : <String, dynamic>{};
    final id = '${r['pelanggan_id'] ?? pel['id'] ?? ''}';
    final agg = byCustomer.putIfAbsent(
      id,
      () => _Agg(
        id: id,
        nama: '${pel['nama'] ?? 'Tanpa Nama'}',
        noHp: '${pel['no_hp'] ?? ''}',
        gender: _genderCode(
          '${pel['jenis_kelamin'] ?? genderByCustomerId[id] ?? ''}',
        ),
      ),
    );
    final amount = _n(r['total_akhir']).toDouble();
    if (_isBatal(r)) {
      agg.batal++;
      agg.totalBatal += amount;
      batal++;
      totalBatal += amount;
    } else {
      agg.jumlah++;
      agg.penjualan += amount;
      jumlah++;
      penjualan += amount;
    }
  }

  final list =
      byCustomer.values
          .map(
            (a) => CustomerExportRow(
              id: a.id,
              nama: a.nama,
              noHp: a.noHp,
              gender: a.gender,
              jumlahTransaksi: a.jumlah,
              totalPenjualan: a.penjualan,
              jumlahBatal: a.batal,
              totalBatal: a.totalBatal,
            ),
          )
          .toList()
        ..sort((a, b) => b.totalPenjualan.compareTo(a.totalPenjualan));

  return CustomerExportData(
    rows: list,
    jumlahTransaksi: jumlah,
    totalPenjualan: penjualan,
    jumlahBatal: batal,
    totalBatal: totalBatal,
    totalPria: list.where((e) => e.gender == 'L').length,
    totalWanita: list.where((e) => e.gender == 'P').length,
  );
}

class _Agg {
  final String id;
  final String nama;
  final String noHp;
  final String gender;
  int jumlah = 0;
  double penjualan = 0;
  int batal = 0;
  double totalBatal = 0;
  _Agg({
    required this.id,
    required this.nama,
    required this.noHp,
    required this.gender,
  });
}

String _genderCode(String raw) {
  final v = raw.trim().toLowerCase();
  if (v == 'p' || v.contains('wanita') || v.contains('perempuan')) return 'P';
  if (v == 'l' || v.contains('pria') || v.contains('laki')) return 'L';
  return '';
}

/// Dokumen Excel Laporan Pelanggan: isi sama dengan PDF.
ReportPdfDocument buildCustomerExcelDocument({
  required CustomerExportData data,
  required String periodLabel,
  required String filterLabel,
  required int baruMendaftar,
}) {
  String rp(num v) => ReportExportBuilder.formatRupiah(v);
  final setia = data.rows.isEmpty ? '-' : data.rows.first.nama;

  return ReportPdfDocument(
    appName: 'Piposmart Pro',
    title: 'Laporan Pelanggan',
    subtitle:
        'Ringkasan pelanggan dan kontribusi transaksi berdasarkan data yang tercatat di aplikasi.',
    periodLabel: periodLabel,
    filterLabel: filterLabel,
    primaryValue: rp(data.totalPenjualan),
    primaryCaption: 'Total penjualan periode ini',
    metrics: [
      ReportPdfMetric(
        title: 'Jumlah Transaksi',
        value: '${data.jumlahTransaksi}',
        background: PdfColor.fromHex(AppPalette.primaryPaleHex),
        accent: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      ReportPdfMetric(
        title: 'Total Penjualan',
        value: rp(data.totalPenjualan),
        background: PdfColor.fromHex('#F5F8FF'),
        accent: PdfColor.fromHex('#3B82F6'),
      ),
      ReportPdfMetric(
        title: 'Jumlah Transaksi Batal',
        value: '${data.jumlahBatal}',
        background: PdfColor.fromHex('#FFF4F2'),
        accent: PdfColor.fromHex('#EF4444'),
      ),
    ],
    tables: [
      ReportPdfTable(
        title: 'Ringkasan',
        headers: const ['Keterangan', 'Nilai'],
        rows: [
          [
            'Laki-laki / Perempuan',
            '${data.totalPria} (L) / ${data.totalWanita} (P)',
          ],
          ['Baru Mendaftar', '$baruMendaftar Orang'],
          ['Total Pelanggan', '${data.rows.length} Orang'],
          ['Pelanggan Setia', setia],
          ['Total Pembatalan', rp(data.totalBatal)],
        ],
      ),
      ReportPdfTable(
        title: 'Daftar Pelanggan',
        headers: const [
          'Nomor',
          'Nama Pelanggan',
          'Nomor Telepon',
          'Gender',
          'Jumlah Transaksi',
          'Total Harga Penjualan',
          'Jumlah Pembatalan',
          'Total Harga Pembatalan',
        ],
        rows: [
          for (var i = 0; i < data.rows.length; i++)
            [
              '${i + 1}',
              ReportExportBuilder.sanitizeText(
                data.rows[i].nama,
                fallback: 'Tanpa Nama',
              ),
              data.rows[i].noHp.isEmpty ? '-' : data.rows[i].noHp,
              data.rows[i].gender == 'P'
                  ? 'Perempuan'
                  : data.rows[i].gender == 'L'
                  ? 'Laki-laki'
                  : '-',
              '${data.rows[i].jumlahTransaksi}',
              rp(data.rows[i].totalPenjualan),
              '${data.rows[i].jumlahBatal}',
              rp(data.rows[i].totalBatal),
            ],
        ],
      ),
    ],
  );
}
