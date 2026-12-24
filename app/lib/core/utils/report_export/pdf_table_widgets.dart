part of '../report_export_builder.dart';

class PdfTableWidgets {
  PdfTableWidgets._();

  static pw.Widget _buildTableHeader(ReportPdfTable table) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            table.title,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: ReportExportBuilder._ink,
            ),
          ),
          if (table.subtitle != null && table.subtitle!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              table.subtitle!,
              style: pw.TextStyle(
                fontSize: 8.5,
                color: ReportExportBuilder._muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildTableBody(ReportPdfTable table) {
    if (_isPairedSummaryTable(table)) {
      return _buildPairedSummaryTable(table);
    }

    if (table.rows.isEmpty) {
      return pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            color: ReportExportBuilder._red,
            child: pw.Row(
              children: [
                for (final h in table.headers)
                  pw.Expanded(
                    child: pw.Text(
                      h,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 7.6,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 14),
            color: PdfColor.fromHex(AppPalette.primaryPaleHex),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'Tidak ada data pada periode ini',
              style: pw.TextStyle(
                fontSize: 8.5,
                color: ReportExportBuilder._muted,
              ),
            ),
          ),
        ],
      );
    }

    final isWideTable = table.headers.length >= 8;
    final tableFontSize = isWideTable ? 7.6 : 9.5;
    final headerFontSize = isWideTable ? 8.0 : 10.0;
    final horizontalPadding = isWideTable ? 5.0 : 10.0;
    final verticalPadding = isWideTable ? 7.0 : 9.0;
    final columnWidths = _columnWidthsForPdfTable(table);

    final alignments = <int, pw.Alignment>{
      for (var i = 0; i < table.headers.length; i++)
        i: table.leftAlignedColumns.contains(i)
            ? pw.Alignment.centerLeft
            : pw.Alignment.center,
    };

    return pw.TableHelper.fromTextArray(
      headers: table.headers,
      data: table.rows,
      columnWidths: columnWidths,
      cellAlignment: pw.Alignment.center,
      cellAlignments: alignments,
      headerAlignments: alignments,
      headerStyle: pw.TextStyle(
        color: PdfColors.white,
        fontWeight: pw.FontWeight.bold,
        fontSize: headerFontSize,
      ),
      headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#E0455F')),
      cellStyle: pw.TextStyle(
        color: PdfColor.fromHex('#2B2B2B'),
        fontSize: tableFontSize,
      ),
      rowDecoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColor.fromHex('#F5E4DE')),
        ),
      ),
      oddRowDecoration: pw.BoxDecoration(
        color: PdfColor.fromHex(AppPalette.primaryPaleHex),
      ),
      headerPadding: pw.EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding + 1,
      ),
      cellPadding: pw.EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      border: pw.TableBorder(
        left: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2')),
        right: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2')),
        bottom: pw.BorderSide(color: PdfColor.fromHex('#F0D9D2')),
        horizontalInside: pw.BorderSide(color: PdfColor.fromHex('#F5E4DE')),
      ),
    );
  }

  static Map<int, pw.TableColumnWidth>? _columnWidthsForPdfTable(
    ReportPdfTable table,
  ) {
    // Detail pengeluaran operasional: nama panjang dibuat lebar, tanggal dan
    // nominal dibuat cukup lebar agar tidak terpotong.
    if (table.headers.length == 5 &&
        table.headers[0] == 'Tanggal' &&
        table.headers[1] == 'Nama Pengeluaran' &&
        table.headers[4] == 'Nominal') {
      return <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(1.3),
        1: const pw.FlexColumnWidth(2.6),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(1.0),
        4: const pw.FlexColumnWidth(1.4),
      };
    }
    if (table.headers.length == 11 &&
        table.headers[0] == 'No' &&
        table.headers[1] == 'Nama Barang' &&
        table.headers[7] == 'Aktivitas Terakhir') {
      return <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(0.42),
        1: const pw.FlexColumnWidth(1.35),
        2: const pw.FlexColumnWidth(1.25),
        3: const pw.FlexColumnWidth(0.62),
        4: const pw.FlexColumnWidth(0.62),
        5: const pw.FlexColumnWidth(0.85),
        6: const pw.FlexColumnWidth(0.72),
        7: const pw.FlexColumnWidth(1.15),
        8: const pw.FlexColumnWidth(0.85),
        9: const pw.FlexColumnWidth(0.95),
        10: const pw.FlexColumnWidth(0.92),
      };
    }
    // Riwayat inventory: lebar kolom diatur agar semua data muat di halaman.
    if (table.headers.length >= 9 &&
        table.headers[0] == 'Tanggal' &&
        table.headers[1] == 'Barang' &&
        table.headers[3] == 'Aktivitas' &&
        table.headers[table.headers.length - 2] == 'Petugas') {
      final withPurchase = table.headers.length == 10;
      return <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(1.3),
        1: const pw.FlexColumnWidth(1.2),
        2: const pw.FlexColumnWidth(1.1),
        3: const pw.FlexColumnWidth(0.95),
        4: const pw.FlexColumnWidth(0.85),
        5: const pw.FlexColumnWidth(0.85),
        6: const pw.FlexColumnWidth(0.85),
        if (withPurchase) 7: const pw.FlexColumnWidth(1.0),
        table.headers.length - 2: const pw.FlexColumnWidth(0.95),
        table.headers.length - 1: const pw.FlexColumnWidth(1.25),
      };
    }
    if (table.headers.length == 10 &&
        table.headers[0] == 'Nota' &&
        table.headers[6] == 'Metode') {
      return <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(1.45),
        1: const pw.FlexColumnWidth(0.88),
        2: const pw.FlexColumnWidth(0.88),
        3: const pw.FlexColumnWidth(1.3),
        4: const pw.FlexColumnWidth(0.82),
        5: const pw.FlexColumnWidth(0.82),
        6: const pw.FlexColumnWidth(0.9),
        7: const pw.FlexColumnWidth(0.95),
        8: const pw.FlexColumnWidth(0.9),
        9: const pw.FlexColumnWidth(0.95),
      };
    }
    if (table.headers.length == 7 &&
        table.headers[0] == 'Tanggal' &&
        table.headers[3] == 'Jam Masuk' &&
        table.headers[6] == 'Status') {
      // Kolom pendek selalu satu baris; hanya nama karyawan yang boleh melebar.
      return <int, pw.TableColumnWidth>{
        0: const pw.IntrinsicColumnWidth(),
        1: const pw.FlexColumnWidth(),
        2: const pw.IntrinsicColumnWidth(),
        3: const pw.IntrinsicColumnWidth(),
        4: const pw.IntrinsicColumnWidth(),
        5: const pw.IntrinsicColumnWidth(),
        6: const pw.IntrinsicColumnWidth(),
      };
    }
    return null;
  }

  static bool _isPairedSummaryTable(ReportPdfTable table) {
    return table.headers.length == 4 &&
        table.headers[0] == 'Daftar' &&
        table.headers[1] == 'Total' &&
        table.headers[2] == 'Daftar' &&
        table.headers[3] == 'Total';
  }

  /// Ringkasan dua kolom: label kiri, nilai kanan, garis tipis. Tanpa header.
  static pw.Widget _buildPairedSummaryTable(ReportPdfTable table) {
    final line = pw.BorderSide(color: PdfColor.fromHex('#EFE6E8'), width: 0.6);

    pw.Widget cell(String label, String value, {required bool left}) {
      return pw.Container(
        padding: pw.EdgeInsets.fromLTRB(left ? 2 : 14, 7, left ? 14 : 2, 7),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: line)),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  color: ReportExportBuilder._muted,
                ),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 8.8,
                fontWeight: pw.FontWeight.bold,
                color: ReportExportBuilder._ink,
              ),
            ),
          ],
        ),
      );
    }

    return pw.Table(
      columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1)},
      children: [
        for (final r in table.rows)
          pw.TableRow(
            children: [
              cell(r[0], r[1], left: true),
              r[2].trim().isEmpty && r[3].trim().isEmpty
                  ? pw.SizedBox()
                  : cell(r[2], r[3], left: false),
            ],
          ),
      ],
    );
  }

  static bool _sameMetadataValue(String a, String b) {
    return _normalizeMetadataValue(a) == _normalizeMetadataValue(b);
  }

  static String _normalizeMetadataValue(String value) {
    return value
        .toLowerCase()
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll(RegExp(r'\s+s/d\s+'), ' - ')
        .replaceAll(RegExp(r'\b0+(\d)\s+'), r'$1 ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
