import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';

/// Data untuk PDF Laporan Penjualan (layout kartu total + ringkasan dua kolom
/// + tabel transaksi + kategori layanan).
class SalesPdfInput {
  final String outletName;
  final String outletPhone;
  final String outletAddress;
  final String periodLabel;
  final String filterLabel;

  /// Respons `/finance/report-omset/period-summary` (field `data`).
  final Map<String, dynamic> summary;

  /// Daftar nota dari `/finance/report-omset/detail` (field `data`).
  final List<Map<String, dynamic>> transactions;
  final Uint8List? logoBytes;

  const SalesPdfInput({
    required this.outletName,
    required this.outletPhone,
    required this.outletAddress,
    required this.periodLabel,
    required this.filterLabel,
    required this.summary,
    required this.transactions,
    this.logoBytes,
  });
}

class SalesReportPdfBuilder {
  static const _ink = '#2D3748';
  static const _muted = '#718096';
  static final _qty = NumberFormat('#,##0.###', 'id_ID');

  static num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

  static Map<String, dynamic> _map(dynamic v) =>
      v is Map<String, dynamic> ? v : <String, dynamic>{};

  static Future<Uint8List> build(SalesPdfInput input) async {
    final doc = pw.Document();
    final logo = input.logoBytes != null
        ? pw.MemoryImage(input.logoBytes!)
        : null;
    final keuangan = _map(input.summary['keuangan']);
    final transaksi = _map(input.summary['transaksi']);
    final layanan = (input.summary['layanan'] as List? ?? const [])
        .map((e) => _map(e))
        .toList();

    doc.addPage(
      pw.MultiPage(
        maxPages: 200,
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(22, 22, 22, 22),
          theme: pw.ThemeData.withFont(
            base: pw.Font.helvetica(),
            bold: pw.Font.helveticaBold(),
          ),
        ),
        build: (context) => [
          _header(input, logo),
          pw.SizedBox(height: 12),
          _summaryCard(input, keuangan, transaksi),
          pw.SizedBox(height: 12),
          _summaryColumns(keuangan, transaksi),
          pw.SizedBox(height: 12),
          _sectionTitle('Daftar Transaksi'),
          pw.SizedBox(height: 6),
          _transactionTable(input.transactions),
          pw.SizedBox(height: 12),
          _categoryCard(layanan),
          pw.SizedBox(height: 12),
          _disclaimer(),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _header(SalesPdfInput input, pw.MemoryImage? logo) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Row(
            children: [
              if (logo != null) ...[
                pw.SizedBox(
                  width: 30,
                  height: 30,
                  child: pw.Image(logo, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 8),
              ],
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Piposmart',
                    style: pw.TextStyle(
                      color: PdfColor.fromHex(AppPalette.primaryHex),
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Laporan Penjualan',
                    style: pw.TextStyle(
                      color: PdfColor.fromHex(_ink),
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.Container(
          width: 150,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#FFF0F1'),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Dicetak pada:',
                style: pw.TextStyle(
                  color: PdfColor.fromHex(_muted),
                  fontSize: 8,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                ReportExportBuilder.formatGeneratedAt(),
                style: pw.TextStyle(
                  color: PdfColor.fromHex(AppPalette.primaryHex),
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget _summaryCard(
    SalesPdfInput input,
    Map<String, dynamic> keuangan,
    Map<String, dynamic> transaksi,
  ) {
    pw.Widget stat(String label, String value) => pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#C8304F'),
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(color: PdfColors.white, fontSize: 7.5),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );

    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        gradient: pw.LinearGradient(
          begin: pw.Alignment.topLeft,
          end: pw.Alignment.bottomRight,
          colors: [
            PdfColor.fromHex(AppPalette.primaryHex),
            PdfColor.fromHex('#BA2146'),
          ],
        ),
        borderRadius: pw.BorderRadius.circular(18),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      input.outletName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Container(
                width: 170,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#C8304F'),
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Periode Laporan :',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 7.5,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      input.periodLabel,
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            'Filter Aktif: ${input.filterLabel}',
            style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              stat(
                'TOTAL PENJUALAN',
                ReportExportBuilder.formatRupiah(
                  _n(keuangan['total_penjualan']),
                ),
              ),
              pw.SizedBox(width: 8),
              stat(
                'TOTAL PENDAPATAN KOTOR',
                ReportExportBuilder.formatRupiah(
                  _n(keuangan['pendapatan_kotor']),
                ),
              ),
              pw.SizedBox(width: 8),
              stat('TOTAL TRANSAKSI', '${_n(transaksi['total'])}'),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryColumns(
    Map<String, dynamic> keuangan,
    Map<String, dynamic> transaksi,
  ) {
    final left = <(String, String)>[
      (
        'Total Diskon',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_diskon'])),
      ),
      (
        'DP Diterima',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_dp'])),
      ),
      (
        'Total Lunas',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_lunas'])),
      ),
      (
        'Total Belum Lunas',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_belum_lunas'])),
      ),
      (
        'Deposit',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_deposit'])),
      ),
      (
        'Total Batal Lunas (Refund)',
        ReportExportBuilder.formatRupiah(_n(keuangan['total_batal_lunas'])),
      ),
      (
        'Total Batal Belum Lunas',
        ReportExportBuilder.formatRupiah(
          _n(keuangan['total_batal_belum_lunas']),
        ),
      ),
    ];
    final right = <(String, String)>[
      ('Transaksi Diskon', '${_n(transaksi['diskon'])} Transaksi'),
      ('Transaksi DP', '${_n(transaksi['dp'])} Transaksi'),
      ('Transaksi Lunas', '${_n(transaksi['lunas'])} Transaksi'),
      ('Transaksi Belum Lunas', '${_n(transaksi['belum_lunas'])} Transaksi'),
      ('Transaksi Deposit', '${_n(transaksi['deposit'])} Transaksi'),
      ('Batal Lunas', '${_n(transaksi['batal_lunas'])} Transaksi'),
      ('Batal Belum Lunas', '${_n(transaksi['batal_belum_lunas'])} Transaksi'),
    ];
    pw.Widget column(String title, List<(String, String)> rows) => pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColor.fromHex('#EDF2F7')),
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                color: PdfColor.fromHex(_ink),
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Row(
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            rows[i].$1,
                            style: pw.TextStyle(
                              color: PdfColor.fromHex(_muted),
                              fontSize: 8,
                            ),
                          ),
                        ),
                        pw.Text(
                          rows[i].$2,
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            color: PdfColor.fromHex(_ink),
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < rows.length - 1)
                    pw.Divider(
                      height: 1,
                      thickness: 0.5,
                      color: PdfColor.fromHex('#EDF2F7'),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    // `stretch` membuat tinggi tak terbatas di dalam MultiPage (error
    // "height (Infinity)"), jadi kolom kiri/kanan diatur `start`.
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        column('Rincian Keuangan', left),
        pw.SizedBox(width: 12),
        column('Rincian Transaksi', right),
      ],
    );
  }

  static pw.Widget _sectionTitle(String text) => pw.Text(
    text,
    style: pw.TextStyle(
      color: PdfColor.fromHex(_ink),
      fontSize: 9.5,
      fontWeight: pw.FontWeight.bold,
    ),
  );

  static pw.Widget _transactionTable(List<Map<String, dynamic>> rows) {
    const headers = [
      'Nomor Transaksi',
      'Tanggal Transaksi',
      'Pelanggan',
      'Status Pesanan',
      'Status Pembayaran',
      'DP',
      'Diskon',
      'Harga Penjualan',
      'Metode Bayar',
    ];
    final data = rows
        .map(
          (r) => [
            '${r['tr_invoice'] ?? r['id'] ?? '-'}',
            ReportExportBuilder.formatTableDate(r['created_at']),
            '${r['pelanggan_nama'] ?? '-'}',
            '${r['status_order'] ?? '-'}',
            '${r['status_pembayaran'] ?? '-'}',
            ReportExportBuilder.formatRupiah(_n(r['dp_amount'])),
            ReportExportBuilder.formatRupiah(_n(r['potongan_diskon'])),
            ReportExportBuilder.formatRupiah(_n(r['total_akhir'])),
            '${r['metode_pembayaran'] ?? '-'}',
          ],
        )
        .toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      headerStyle: pw.TextStyle(
        color: PdfColors.white,
        fontSize: 6.5,
        fontWeight: pw.FontWeight.bold,
      ),
      headerDecoration: pw.BoxDecoration(
        color: PdfColor.fromHex(AppPalette.primaryHex),
      ),
      cellStyle: pw.TextStyle(color: PdfColor.fromHex(_ink), fontSize: 6.5),
      oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#FAFAFA')),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      // Garis abu-abu halus (bukan hitam default).
      border: pw.TableBorder.all(
        color: PdfColor.fromHex('#E5E7EB'),
        width: 0.5,
      ),
      // Lebar relatif agar tabel tidak melebihi margin halaman.
      columnWidths: {
        0: const pw.FlexColumnWidth(2.2),
        1: const pw.FlexColumnWidth(1.9),
        2: const pw.FlexColumnWidth(1.4),
        3: const pw.FlexColumnWidth(1.4),
        4: const pw.FlexColumnWidth(1.7),
        5: const pw.FlexColumnWidth(1.2),
        6: const pw.FlexColumnWidth(1.1),
        7: const pw.FlexColumnWidth(1.6),
        8: const pw.FlexColumnWidth(1.5),
      },
      cellAlignments: {
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
        8: pw.Alignment.center,
      },
      headerAlignments: {
        3: pw.Alignment.center,
        4: pw.Alignment.center,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
        8: pw.Alignment.center,
      },
    );
  }

  static pw.Widget _categoryCard(List<Map<String, dynamic>> layanan) {
    final totals = <String, double>{};
    for (final item in layanan) {
      final satuan = '${item['satuan'] ?? ''}'.trim().toLowerCase();
      if (satuan.isEmpty) continue;
      totals[satuan] = (totals[satuan] ?? 0) + _n(item['qty']).toDouble();
    }

    pw.Widget line(Map<String, dynamic> item) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              'Total ${item['nama'] ?? '-'}',
              style: pw.TextStyle(color: PdfColor.fromHex(_ink), fontSize: 7.5),
            ),
          ),
          pw.Text(
            '${_qty.format(_n(item['qty']))} ${item['satuan'] ?? ''}',
            style: pw.TextStyle(
              color: PdfColor.fromHex(_ink),
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );

    final half = (layanan.length / 2).ceil();
    final left = layanan.take(half).toList();
    final right = layanan.skip(half).toList();

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromHex('#EDF2F7')),
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Total Penjualan dalam Kategori Layanan',
            style: pw.TextStyle(
              color: PdfColor.fromHex(_ink),
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Rekapitulasi volume cucian berdasarkan jenis layanan',
            style: pw.TextStyle(color: PdfColor.fromHex(_muted), fontSize: 7),
          ),
          pw.SizedBox(height: 8),
          if (layanan.isEmpty)
            pw.Text(
              'Belum ada data layanan pada periode ini.',
              style: pw.TextStyle(color: PdfColor.fromHex(_muted), fontSize: 8),
            )
          else
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(children: [for (final e in left) line(e)]),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Column(children: [for (final e in right) line(e)]),
                ),
              ],
            ),
          if (totals.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#FFF0F1'),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                children: [
                  for (final entry in totals.entries)
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'TOTAL ${entry.key.toUpperCase()}',
                            style: pw.TextStyle(
                              color: PdfColor.fromHex(AppPalette.primaryHex),
                              fontSize: 6.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            _qty.format(entry.value),
                            style: pw.TextStyle(
                              color: PdfColor.fromHex(AppPalette.primaryHex),
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _disclaimer() {
    const lines = [
      'Laporan ini dibuat otomatis oleh sistem Piposmart berdasarkan data transaksi yang tercatat pada periode yang tertera.',
      'Keakuratan data bergantung pada input pengguna. Kesalahan input dapat memengaruhi hasil laporan.',
      'Laporan ini bersifat konfidensial dan hanya ditujukan untuk keperluan internal usaha.',
      'Filter aktif saat ekspor mempengaruhi kelengkapan data, pastikan filter sesuai kebutuhan sebelum mengekspor.',
    ];
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromHex('#EDF2F7')),
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'DISCLAIMER',
            style: pw.TextStyle(
              color: PdfColor.fromHex(_ink),
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          for (final line in lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: 3,
                    height: 3,
                    margin: const pw.EdgeInsets.only(top: 3, right: 5),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex(_muted),
                      shape: pw.BoxShape.circle,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      line,
                      style: pw.TextStyle(
                        color: PdfColor.fromHex(_muted),
                        fontSize: 7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
