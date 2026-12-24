import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';

/// Satu baris pelanggan pada tabel laporan.
class CustomerExportRow {
  final String id;
  final String nama;
  final String noHp;
  final String gender; // 'L' / 'P' / ''
  final int jumlahTransaksi;
  final double totalPenjualan;
  final int jumlahBatal;
  final double totalBatal;

  const CustomerExportRow({
    required this.id,
    required this.nama,
    required this.noHp,
    required this.gender,
    required this.jumlahTransaksi,
    required this.totalPenjualan,
    required this.jumlahBatal,
    required this.totalBatal,
  });
}

/// Data untuk PDF Laporan Pelanggan.
class CustomerPdfInput {
  final String outletName;
  final String outletPhone;
  final String outletAddress;
  final String periodLabel;
  final String filterLabel;
  final int jumlahTransaksi;
  final double totalPenjualan;
  final int jumlahBatal;
  final double totalBatal;
  final int totalPria;
  final int totalWanita;
  final int baruMendaftar;
  final List<CustomerExportRow> rows;
  final Uint8List? logoBytes;

  const CustomerPdfInput({
    required this.outletName,
    required this.outletPhone,
    required this.outletAddress,
    required this.periodLabel,
    required this.filterLabel,
    required this.jumlahTransaksi,
    required this.totalPenjualan,
    required this.jumlahBatal,
    required this.totalBatal,
    required this.totalPria,
    required this.totalWanita,
    required this.baruMendaftar,
    required this.rows,
    this.logoBytes,
  });

  String get pelangganSetia => rows.isEmpty ? '-' : rows.first.nama;
}

class CustomerReportPdfBuilder {
  static const _ink = '#2D3748';
  static const _muted = '#718096';

  static Future<Uint8List> build(CustomerPdfInput input) async {
    final doc = pw.Document();
    final logo = input.logoBytes != null
        ? pw.MemoryImage(input.logoBytes!)
        : null;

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
          _header(logo),
          pw.SizedBox(height: 12),
          _summaryCard(input),
          pw.SizedBox(height: 12),
          _summaryColumns(input),
          pw.SizedBox(height: 12),
          _customerTable(input.rows),
          pw.SizedBox(height: 12),
          _disclaimer(),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _header(pw.MemoryImage? logo) {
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
                    'Laporan Pelanggan',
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

  static pw.Widget _summaryCard(CustomerPdfInput input) {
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
                    pw.SizedBox(height: 2),
                    pw.Text(
                      input.outletPhone,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8.5,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      input.outletAddress,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8.5,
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
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFF0F1'),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Text(
              'Filter Aktif: ${input.filterLabel}',
              style: pw.TextStyle(
                color: PdfColor.fromHex(AppPalette.primaryHex),
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            children: [
              stat('JUMLAH TRANSAKSI', '${input.jumlahTransaksi}'),
              pw.SizedBox(width: 8),
              stat(
                'TOTAL PENJUALAN',
                ReportExportBuilder.formatRupiah(input.totalPenjualan),
              ),
              pw.SizedBox(width: 8),
              stat('JUMLAH TRANSAKSI BATAL', '${input.jumlahBatal}'),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryColumns(CustomerPdfInput input) {
    final left = <(String, String)>[
      (
        'Laki-laki / Perempuan',
        '${input.totalPria} (L) / ${input.totalWanita} (P)',
      ),
      ('Baru Mendaftar', '${input.baruMendaftar} Orang'),
      (
        'Rata-rata Transaksi per Pelanggan',
        input.rows.isEmpty
            ? '0'
            : (input.jumlahTransaksi / input.rows.length).toStringAsFixed(1),
      ),
    ];
    final right = <(String, String)>[
      ('Total Pelanggan', '${input.rows.length} Orang'),
      ('Pelanggan Setia', input.pelangganSetia),
      ('Total Pembatalan', ReportExportBuilder.formatRupiah(input.totalBatal)),
    ];
    pw.Widget column(List<(String, String)> rows) => pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColor.fromHex('#EDF2F7')),
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Column(
          children: [
            for (final row in rows)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        row.$1,
                        style: pw.TextStyle(
                          color: PdfColor.fromHex(_muted),
                          fontSize: 8,
                        ),
                      ),
                    ),
                    pw.Text(
                      row.$2,
                      style: pw.TextStyle(
                        color: PdfColor.fromHex(_ink),
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [column(left), pw.SizedBox(width: 12), column(right)],
    );
  }

  static pw.Widget _customerTable(List<CustomerExportRow> rows) {
    const headers = [
      'Nomor',
      'Nama Pelanggan',
      'Nomor Telepon',
      'Gender',
      'Jumlah Transaksi',
      'Total Harga Penjualan',
      'Jumlah Pembatalan',
      'Total Harga Pembatalan',
    ];
    final data = <List<String>>[
      for (var i = 0; i < rows.length; i++)
        [
          '${i + 1}',
          ReportExportBuilder.sanitizeText(
            rows[i].nama,
            fallback: 'Tanpa Nama',
          ),
          rows[i].noHp.isEmpty ? '-' : rows[i].noHp,
          rows[i].gender == 'P'
              ? 'Perempuan'
              : rows[i].gender == 'L'
              ? 'Laki-laki'
              : '-',
          '${rows[i].jumlahTransaksi}',
          ReportExportBuilder.formatRupiah(rows[i].totalPenjualan),
          '${rows[i].jumlahBatal}',
          ReportExportBuilder.formatRupiah(rows[i].totalBatal),
        ],
    ];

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
      headerAlignments: _customerTableAlignments(_customerHeaderAlign),
      cellStyle: pw.TextStyle(color: PdfColor.fromHex(_ink), fontSize: 6.5),
      // Rata per sel: angka 0 tetap di tengah, angka lain rata kanan.
      cellBuilder: (index, data, rowNum) => pw.Align(
        alignment: _customerCellAlign(index, '$data'),
        child: pw.Text(
          '$data',
          style: pw.TextStyle(color: PdfColor.fromHex(_ink), fontSize: 6.5),
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: PdfColor.fromHex(AppPalette.primaryPaleHex),
      ),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      // Garis tipis dan lembut, sama dengan PDF laporan lain.
      border: pw.TableBorder(
        left: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2'), width: 0.5),
        right: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2'), width: 0.5),
        bottom: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2'), width: 0.5),
        horizontalInside: pw.BorderSide(
          color: PdfColor.fromHex('#F5E4DE'),
          width: 0.5,
        ),
      ),
      columnWidths: {
        0: const pw.FlexColumnWidth(0.8),
        1: const pw.FlexColumnWidth(2.2),
        2: const pw.FlexColumnWidth(1.8),
        3: const pw.FlexColumnWidth(1.3),
        4: const pw.FlexColumnWidth(1.4),
        5: const pw.FlexColumnWidth(1.9),
        6: const pw.FlexColumnWidth(1.5),
        7: const pw.FlexColumnWidth(1.9),
      },
      cellAlignments: _customerTableAlignments(
        (i) => _customerCellAlign(i, '1'),
      ),
    );
  }

  /// Rata kiri untuk teks, kanan untuk angka, tengah untuk nomor urut.
  static pw.Alignment _customerHeaderAlign(int index) {
    if (index == 0) return pw.Alignment.center;
    if (index <= 3) return pw.Alignment.centerLeft;
    return pw.Alignment.centerRight;
  }

  static pw.Alignment _customerCellAlign(int index, String value) {
    if (index == 0) return pw.Alignment.center;
    if (index <= 3) return pw.Alignment.centerLeft;
    final angka = value.replaceAll(RegExp(r'[^0-9]'), '');
    // Nilai nol tetap di tengah seperti kolom lainnya.
    if (angka.isEmpty || int.tryParse(angka) == 0) return pw.Alignment.center;
    return pw.Alignment.centerRight;
  }

  static Map<int, pw.Alignment> _customerTableAlignments(
    pw.Alignment Function(int index) align,
  ) => {for (var i = 0; i < 8; i++) i: align(i)};

  static pw.Widget _disclaimer() {
    const lines = [
      'Laporan ini dibuat otomatis oleh sistem Piposmart berdasarkan data pelanggan yang tercatat pada periode yang tertera.',
      'Data pelanggan hanya boleh digunakan untuk keperluan operasional dan analisis internal usaha laundry.',
      'Keakuratan data pelanggan bergantung pada informasi yang diinput saat pendaftaran. Pastikan data selalu diperbarui.',
      'Laporan ini mengandung data pribadi pelanggan. Penyebaran kepada pihak yang tidak berwenang merupakan pelanggaran privasi.',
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
