import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:piposmart_pro/core/theme/app_palette.dart';

class ReportPdfMetric {
  final String title;
  final String value;
  final PdfColor background;
  final PdfColor accent;

  const ReportPdfMetric({
    required this.title,
    required this.value,
    required this.background,
    required this.accent,
  });
}

class ReportPdfTable {
  final String title;
  final String? subtitle;
  final List<String> headers;
  final List<List<String>> rows;

  const ReportPdfTable({
    required this.title,
    this.subtitle,
    required this.headers,
    required this.rows,
  });
}

/// Blok "Kesimpulan" di akhir PDF: nilai utama dan margin.
class ReportPdfConclusion {
  final String title;
  final String label;
  final String value;
  final String? marginLabel;
  final String? marginValue;

  const ReportPdfConclusion({
    this.title = 'Kesimpulan',
    required this.label,
    required this.value,
    this.marginLabel,
    this.marginValue,
  });
}

class ReportPdfDocument {
  final String appName;
  final String title;
  final String subtitle;
  final String periodLabel;
  final String? rangeLabel;
  final String? filterLabel;
  final String? generatedAtLabel;
  final String primaryValue;
  final String primaryCaption;
  final List<ReportPdfMetric> metrics;
  final List<ReportPdfTable> tables;
  final Uint8List? logoBytes;
  final bool landscape;

  /// Identitas outlet untuk kartu merah di bagian atas laporan.
  final String? outletName;
  final String? outletPhone;
  final String? outletAddress;

  /// Catatan kaki. Bila kosong dipakai [defaultDisclaimers].
  final List<String> disclaimers;

  /// Kesimpulan di akhir laporan. Kosong = tidak ditampilkan.
  final ReportPdfConclusion? conclusion;

  static const List<String> defaultDisclaimers = [
    'Laporan ini dibuat otomatis oleh Piposmart Pro berdasarkan data pada periode dan filter yang dipilih.',
    'Seluruh nominal ditampilkan dalam Rupiah (IDR). Angka dapat berubah apabila ada transaksi yang diubah setelah laporan dicetak.',
    'Dokumen ini digunakan untuk keperluan internal usaha dan bukan merupakan bukti pembayaran resmi.',
  ];

  const ReportPdfDocument({
    this.appName = 'Piposmart Pro',
    required this.title,
    required this.subtitle,
    required this.periodLabel,
    this.rangeLabel,
    this.filterLabel,
    this.generatedAtLabel,
    required this.primaryValue,
    required this.primaryCaption,
    required this.metrics,
    required this.tables,
    this.logoBytes,
    this.landscape = false,
    this.outletName,
    this.outletPhone,
    this.outletAddress,
    this.disclaimers = const [],
    this.conclusion,
  });

  ReportPdfDocument withOutlet({
    String? name,
    String? phone,
    String? address,
  }) => ReportPdfDocument(
    appName: appName,
    title: title,
    subtitle: subtitle,
    periodLabel: periodLabel,
    rangeLabel: rangeLabel,
    filterLabel: filterLabel,
    generatedAtLabel: generatedAtLabel,
    primaryValue: primaryValue,
    primaryCaption: primaryCaption,
    metrics: metrics,
    tables: tables,
    logoBytes: logoBytes,
    landscape: landscape,
    outletName: outletName ?? name,
    outletPhone: outletPhone ?? phone,
    outletAddress: outletAddress ?? address,
    disclaimers: disclaimers,
  );
}

class ReportExportBuilder {
  static String sanitizeText(String raw, {String fallback = '-'}) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\uFE00-\uFE0F]'), '')
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s.,:/@+\-()&]', unicode: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String formatTableDate(dynamic raw) {
    if (raw == null) return '-';
    final text = raw.toString().trim();
    if (text.isEmpty || text == '-') return '-';

    try {
      final normalized = text.replaceFirst(' ', 'T');
      final parsed = DateTime.tryParse(normalized);
      if (parsed != null) {
        return DateFormat('dd MMM yyyy', 'id_ID').format(parsed.toLocal());
      }
    } catch (_) {}

    try {
      final dateOnly = text.contains('T')
          ? text.split('T').first
          : text.contains(' ')
          ? text.split(' ').first
          : text;
      final parts = dateOnly.split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year != null && month != null && day != null) {
          return DateFormat(
            'dd MMM yyyy',
            'id_ID',
          ).format(DateTime(year, month, day));
        }
      }
    } catch (_) {}

    return text;
  }

  static String formatShortTableDate(dynamic raw) {
    if (raw == null) return '-';
    final text = raw.toString().trim();
    if (text.isEmpty || text == '-') return '-';

    DateTime? parsed;
    try {
      parsed = DateTime.tryParse(text.replaceFirst(' ', 'T'));
    } catch (_) {}

    parsed ??= _parseIndonesianDisplayDate(text);
    if (parsed != null) {
      return DateFormat('dd/MM/yy', 'id_ID').format(parsed.toLocal());
    }

    return text;
  }

  static DateTime? _parseIndonesianDisplayDate(String text) {
    final normalized = text.trim();
    final slashMatch = RegExp(
      r'^(\d{1,2})/(\d{1,2})/(\d{2,4})$',
    ).firstMatch(normalized);
    if (slashMatch != null) {
      final day = int.tryParse(slashMatch.group(1)!);
      final month = int.tryParse(slashMatch.group(2)!);
      var year = int.tryParse(slashMatch.group(3)!);
      if (year != null && year < 100) year += 2000;
      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    }

    final monthNames = <String, int>{
      'jan': 1,
      'januari': 1,
      'feb': 2,
      'februari': 2,
      'mar': 3,
      'maret': 3,
      'apr': 4,
      'april': 4,
      'mei': 5,
      'jun': 6,
      'juni': 6,
      'jul': 7,
      'juli': 7,
      'agu': 8,
      'agustus': 8,
      'sep': 9,
      'september': 9,
      'okt': 10,
      'oktober': 10,
      'nov': 11,
      'november': 11,
      'des': 12,
      'desember': 12,
    };
    final parts = normalized.toLowerCase().split(RegExp(r'\s+'));
    if (parts.length >= 3) {
      final day = int.tryParse(parts[0]);
      final month = monthNames[parts[1]];
      final year = int.tryParse(parts[2]);
      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  /// [compact]: sheet rapat untuk tabel sederhana (mis. Ringkasan Per Layanan).
  /// Jumlah kolom mengikuti tabel (tidak dipaksa minimal 6), lebar kolom
  /// khusus, dan isi tabel rata tengah.
  static Uint8List buildExcel(
    ReportPdfDocument documentData, {
    bool compact = false,
  }) {
    final excel = Excel.createExcel();
    const defaultSheetName = 'Sheet1';
    final sheetName = _sanitizeSheetName(documentData.title);
    if (sheetName != defaultSheetName) {
      excel.rename(defaultSheetName, sheetName);
    }
    final sheet = excel[sheetName];

    final maxTableColumns = documentData.tables.fold<int>(
      0,
      (max, table) => table.headers.length > max ? table.headers.length : max,
    );
    final totalColumns = compact
        ? (maxTableColumns > 0 ? maxTableColumns : 1)
        : (maxTableColumns >= 6 ? maxTableColumns : 6);
    final lastColumnIndex = totalColumns - 1;

    for (var i = 0; i < totalColumns; i++) {
      sheet.setColumnWidth(
        i,
        _columnWidthFor(i, documentData.tables, totalColumns, compact: compact),
      );
    }

    final titleStyle = CellStyle(
      bold: true,
      fontSize: 18,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('FFC91C39'),
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );
    final subtitleStyle = CellStyle(
      fontSize: 11,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('FFC91C39'),
      textWrapping: TextWrapping.WrapText,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );
    final sectionStyle = CellStyle(
      bold: true,
      fontSize: 12,
      fontColorHex: ExcelColor.fromHexString('FF2A211F'),
      backgroundColorHex: ExcelColor.fromHexString('FFFDECEF'),
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );
    final labelStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('FF7A7A7A'),
      backgroundColorHex: ExcelColor.fromHexString('FFFFF7F8'),
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );
    final valueStyle = CellStyle(
      fontSize: 11,
      fontColorHex: ExcelColor.fromHexString('FF2A211F'),
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
    );
    final headerStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('FFC91C39'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      leftBorder: _thinBorder('FFF3C9D0'),
      rightBorder: _thinBorder('FFF3C9D0'),
      topBorder: _thinBorder('FFF3C9D0'),
      bottomBorder: _thinBorder('FFF3C9D0'),
    );
    final bodyStyle = CellStyle(
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('FF2A211F'),
      horizontalAlign: compact ? HorizontalAlign.Center : HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
      leftBorder: _thinBorder('FFEFE6E8'),
      rightBorder: _thinBorder('FFEFE6E8'),
      topBorder: _thinBorder('FFEFE6E8'),
      bottomBorder: _thinBorder('FFEFE6E8'),
    );

    var row = 0;
    final deepRed = ExcelColor.fromHexString('FFA3162D');
    final outletStyle = subtitleStyle.copyWith(
      boldVal: true,
      fontSizeVal: 14,
      backgroundColorHexVal: ExcelColor.fromHexString('FFC91C39'),
    );
    final outletInfoStyle = subtitleStyle.copyWith(
      fontSizeVal: 10,
      backgroundColorHexVal: ExcelColor.fromHexString('FFC91C39'),
    );

    // Judul: merek + nama laporan (merah penuh).
    _mergeWrite(
      sheet,
      row,
      0,
      row,
      lastColumnIndex,
      '${documentData.appName}  |  ${documentData.title}',
      titleStyle.copyWith(backgroundColorHexVal: deepRed),
    );
    sheet.setRowHeight(row, 30);
    row++;

    // Identitas outlet.
    _mergeWrite(
      sheet,
      row,
      0,
      row,
      lastColumnIndex,
      sanitizeText(
        documentData.outletName ?? '',
        fallback: documentData.appName,
      ),
      outletStyle,
    );
    sheet.setRowHeight(row, 24);
    row++;
    final outletLines = <String>[
      if ((documentData.outletPhone ?? '').trim().isNotEmpty)
        documentData.outletPhone!.trim(),
      if ((documentData.outletAddress ?? '').trim().isNotEmpty)
        documentData.outletAddress!.trim(),
    ];
    for (final line in outletLines) {
      _mergeWrite(sheet, row, 0, row, lastColumnIndex, line, outletInfoStyle);
      sheet.setRowHeight(row, 18);
      row++;
    }
    row++;

    final periodText = documentData.periodLabel.trim();
    final rangeText = documentData.rangeLabel?.trim() ?? '';
    final hasDistinctRange =
        rangeText.isNotEmpty && !_sameMetadataValue(rangeText, periodText);

    final metadata = <List<String>>[
      [
        'Periode Laporan',
        hasDistinctRange ? documentData.rangeLabel! : documentData.periodLabel,
      ],
      if (hasDistinctRange) ['Filter Periode', documentData.periodLabel],
      if (documentData.filterLabel != null &&
          documentData.filterLabel!.isNotEmpty)
        ['Filter Aktif', documentData.filterLabel!],
      if (documentData.generatedAtLabel != null &&
          documentData.generatedAtLabel!.isNotEmpty)
        ['Dicetak Pada', documentData.generatedAtLabel!],
    ];

    for (final item in metadata) {
      _writeCell(sheet, row, 0, item[0], labelStyle);
      _mergeWrite(sheet, row, 1, row, lastColumnIndex, item[1], valueStyle);
      row++;
    }

    row++;

    // Tile total: nilai utama + metrik, tiga per baris.
    final tiles = <ReportPdfMetric>[
      ReportPdfMetric(
        title: documentData.primaryCaption.toUpperCase(),
        value: documentData.primaryValue,
        background: PdfColors.white,
        accent: PdfColors.white,
      ),
      ...documentData.metrics.map(
        (m) => ReportPdfMetric(
          title: m.title.toUpperCase(),
          value: m.value,
          background: PdfColors.white,
          accent: PdfColors.white,
        ),
      ),
    ];
    final tilesPerRow = tiles.length >= 4 ? 4 : 3;
    for (var i = 0; i < tiles.length; i += tilesPerRow) {
      final chunk = tiles.skip(i).take(tilesPerRow).toList();
      row = _writeMetricGridRow(
        sheet,
        row,
        chunk,
        totalColumns,
        headerStyle,
        bodyStyle,
        metricsPerRow: tilesPerRow,
      );
      row++;
    }
    row++;

    for (final table in documentData.tables) {
      final paired = _isPairedSummaryTable(table);
      if (!paired) {
        _mergeWrite(
          sheet,
          row,
          0,
          row,
          lastColumnIndex,
          table.title,
          sectionStyle,
        );
        row++;
      }
      if (!paired && table.subtitle != null && table.subtitle!.isNotEmpty) {
        _mergeWrite(
          sheet,
          row,
          0,
          row,
          lastColumnIndex,
          table.subtitle!,
          valueStyle.copyWith(
            fontSizeVal: 10,
            fontColorHexVal: ExcelColor.fromHexString('FF7A7A7A'),
          ),
        );
        row++;
      }
      if (_isPairedSummaryTable(table)) {
        row = _writePairedSummaryExcelTable(
          sheet,
          row,
          table,
          headerStyle,
          bodyStyle,
        );
      } else {
        _writeRow(sheet, row, table.headers, headerStyle);
        row++;
        for (final tableRow in table.rows) {
          _writeRow(sheet, row, tableRow, bodyStyle);
          row++;
        }
      }
      row++;
    }

    // Disclaimer.
    final notes = documentData.disclaimers.isNotEmpty
        ? documentData.disclaimers
        : ReportPdfDocument.defaultDisclaimers;
    _mergeWrite(
      sheet,
      row,
      0,
      row,
      lastColumnIndex,
      'DISCLAIMER',
      sectionStyle,
    );
    row++;
    for (final n in notes) {
      _mergeWrite(
        sheet,
        row,
        0,
        row,
        lastColumnIndex,
        '- $n',
        valueStyle.copyWith(
          fontSizeVal: 9,
          fontColorHexVal: ExcelColor.fromHexString('FF7A7A7A'),
        ),
      );
      sheet.setRowHeight(row, 26);
      row++;
    }

    final bytes = excel.save();
    return Uint8List.fromList(bytes ?? const <int>[]);
  }

  static String buildCsv(ReportPdfDocument documentData) {
    final buffer = StringBuffer();

    void writeRow(List<String> values) {
      buffer.writeln(values.map(_escapeCsv).join(','));
    }

    writeRow([documentData.appName]);
    writeRow([documentData.title]);
    writeRow(['Periode', documentData.periodLabel]);
    if (documentData.rangeLabel != null &&
        documentData.rangeLabel!.isNotEmpty) {
      writeRow(['Rentang Tanggal', documentData.rangeLabel!]);
    }
    if (documentData.filterLabel != null &&
        documentData.filterLabel!.isNotEmpty) {
      writeRow(['Filter Aktif', documentData.filterLabel!]);
    }
    if (documentData.generatedAtLabel != null &&
        documentData.generatedAtLabel!.isNotEmpty) {
      writeRow(['Diekspor Pada', documentData.generatedAtLabel!]);
    }
    writeRow([documentData.primaryCaption, documentData.primaryValue]);

    if (documentData.metrics.isNotEmpty) {
      buffer.writeln();
      writeRow(['Ringkasan']);
      writeRow(['Label', 'Nilai']);
      for (final metric in documentData.metrics) {
        writeRow([metric.title, metric.value]);
      }
    }

    for (final table in documentData.tables) {
      buffer.writeln();
      writeRow([table.title]);
      if (table.subtitle != null && table.subtitle!.isNotEmpty) {
        writeRow([table.subtitle!]);
      }
      writeRow(table.headers);
      for (final row in table.rows) {
        writeRow(row);
      }
    }

    return buffer.toString();
  }

  static Future<Uint8List> buildPdf(ReportPdfDocument documentData) async {
    final document = pw.Document();
    final image = documentData.logoBytes != null
        ? pw.MemoryImage(documentData.logoBytes!)
        : null;

    document.addPage(
      pw.MultiPage(
        maxPages: 200,
        pageTheme: pw.PageTheme(
          pageFormat: documentData.landscape
              ? PdfPageFormat.a4.landscape
              : PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 24),
          theme: pw.ThemeData.withFont(
            base: pw.Font.helvetica(),
            bold: pw.Font.helveticaBold(),
          ),
        ),
        build: (context) => [
          _buildTopBar(documentData, image),
          pw.SizedBox(height: 12),
          _buildHero(documentData),
          for (final table in documentData.tables) ...[
            pw.SizedBox(height: 14),
            if (!_isPairedSummaryTable(table)) _buildTableHeader(table),
            _buildTableBody(table),
          ],
          if (documentData.conclusion != null) ...[
            pw.SizedBox(height: 16),
            _buildConclusion(documentData.conclusion!),
          ],
          pw.SizedBox(height: 16),
          _buildDisclaimer(documentData),
        ],
      ),
    );

    return document.save();
  }

  static final PdfColor _ink = PdfColor.fromHex('#2B2B2B');
  static final PdfColor _muted = PdfColor.fromHex('#7A7A7A');
  static final PdfColor _red = PdfColor.fromHex(AppPalette.primaryHex);
  // Warna header tabel: merah yang lebih terang agar tidak terlihat hitam.
  static final PdfColor _tableHeader = PdfColor.fromHex('#E0455F');

  /// Baris atas: logo + nama aplikasi + judul laporan, chip "Dicetak pada".
  static pw.Widget _buildTopBar(ReportPdfDocument doc, pw.MemoryImage? logo) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Container(
          width: 44,
          height: 44,
          child: logo != null
              ? pw.Image(logo, fit: pw.BoxFit.contain)
              : pw.SizedBox(),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                doc.appName,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
              pw.Text(
                doc.title,
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _red,
                ),
              ),
            ],
          ),
        ),
        if (doc.generatedAtLabel != null && doc.generatedAtLabel!.isNotEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex(AppPalette.primaryPaleHex),
              borderRadius: pw.BorderRadius.circular(9),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Dicetak pada',
                  style: pw.TextStyle(fontSize: 7.5, color: _muted),
                ),
                pw.Text(
                  doc.generatedAtLabel!,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _red,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static List<String> _filterChips(ReportPdfDocument doc) {
    final chips = <String>[];
    final period = doc.periodLabel.trim();
    if (period.isNotEmpty) chips.add(period);
    final f = doc.filterLabel?.trim() ?? '';
    if (f.isNotEmpty) {
      for (final part in f.split(RegExp(r'\s*[|,]\s*'))) {
        if (part.trim().isNotEmpty) chips.add(part.trim());
      }
    }
    return chips;
  }

  static pw.Widget _heroChip(String text) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
    decoration: pw.BoxDecoration(
      color: PdfColor.fromHex('#D8455F'),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.white),
    ),
  );

  /// Kartu merah: identitas outlet, periode, filter aktif, dan tile total.
  static pw.Widget _buildHero(ReportPdfDocument doc) {
    final rangeText = (doc.rangeLabel?.trim().isNotEmpty ?? false)
        ? doc.rangeLabel!.trim()
        : doc.periodLabel.trim();
    final tiles = <ReportPdfMetric>[
      ReportPdfMetric(
        title: doc.primaryCaption,
        value: doc.primaryValue,
        background: PdfColors.white,
        accent: PdfColors.white,
      ),
      ...doc.metrics,
    ];
    final chips = _filterChips(doc);
    final white70 = PdfColor.fromHex('#F9D9DF');

    final tileRows = <pw.Widget>[];
    for (var i = 0; i < tiles.length; i += 3) {
      final chunk = tiles.skip(i).take(3).toList();
      tileRows.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(top: i == 0 ? 0 : 8),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Baris terakhir yang tidak penuh dibagi rata ke lebar baris,
              // supaya kartu tidak menyisakan ruang kosong.
              for (var j = 0; j < chunk.length; j++) ...[
                pw.Expanded(child: _heroTile(chunk[j])),
                if (j < chunk.length - 1) pw.SizedBox(width: 8),
              ],
            ],
          ),
        ),
      );
    }

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        gradient: pw.LinearGradient(
          begin: pw.Alignment.topLeft,
          end: pw.Alignment.bottomRight,
          colors: [
            PdfColor.fromHex('#A3162D'),
            _red,
            PdfColor.fromHex('#E0334F'),
          ],
        ),
        borderRadius: pw.BorderRadius.circular(20),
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
                      sanitizeText(doc.outletName ?? '', fallback: doc.appName),
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    if ((doc.outletPhone ?? '').trim().isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        doc.outletPhone!.trim(),
                        style: pw.TextStyle(fontSize: 8.5, color: white70),
                      ),
                    ],
                    if ((doc.outletAddress ?? '').trim().isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        doc.outletAddress!.trim(),
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          color: white70,
                          lineSpacing: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Container(
                width: 160,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#D8455F'),
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Periode Laporan',
                      style: pw.TextStyle(fontSize: 7.5, color: white70),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      rangeText,
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Wrap(
              spacing: 5,
              runSpacing: 5,
              crossAxisAlignment: pw.WrapCrossAlignment.center,
              children: [
                pw.Text(
                  'FILTER AKTIF',
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: white70,
                  ),
                ),
                for (final c in chips) _heroChip(c),
              ],
            ),
          ],
          pw.SizedBox(height: 14),
          ...tileRows,
        ],
      ),
    );
  }

  static pw.Widget _heroTile(ReportPdfMetric m) => pw.Container(
    padding: const pw.EdgeInsets.fromLTRB(10, 9, 10, 10),
    decoration: pw.BoxDecoration(
      color: PdfColor.fromHex('#D23A55'),
      borderRadius: pw.BorderRadius.circular(12),
      border: pw.Border.all(color: PdfColor.fromHex('#E27C8F'), width: 0.6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          m.title.toUpperCase(),
          maxLines: 2,
          style: pw.TextStyle(fontSize: 7, color: PdfColor.fromHex('#F9D9DF')),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          m.value,
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      ],
    ),
  );

  static pw.Widget _buildConclusion(ReportPdfConclusion c) {
    final hasMargin = c.marginLabel != null && c.marginValue != null;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: PdfColors.red50,
        borderRadius: pw.BorderRadius.circular(14),
        border: pw.Border.all(color: PdfColors.red100),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  c.title,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.red700,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  c.label,
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  c.value,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.red700,
                  ),
                ),
              ],
            ),
          ),
          if (hasMargin)
            pw.Expanded(
              flex: 2,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    c.marginLabel!,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    c.marginValue!,
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildDisclaimer(ReportPdfDocument doc) {
    final notes = doc.disclaimers.isNotEmpty
        ? doc.disclaimers
        : ReportPdfDocument.defaultDisclaimers;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColor.fromHex('#E7E1E3')),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'DISCLAIMER',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _red,
            ),
          ),
          pw.SizedBox(height: 5),
          for (final n in notes)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2.5),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '- ',
                    style: pw.TextStyle(fontSize: 7.8, color: _muted),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      n,
                      style: pw.TextStyle(
                        fontSize: 7.8,
                        color: _muted,
                        lineSpacing: 1.3,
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

  /// Judul bagian tabel di atas header merah.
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
              color: _ink,
            ),
          ),
          if (table.subtitle != null && table.subtitle!.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              table.subtitle!,
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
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
            color: _red,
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
              style: pw.TextStyle(fontSize: 8.5, color: _muted),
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

    return pw.TableHelper.fromTextArray(
      headers: table.headers,
      data: table.rows,
      columnWidths: columnWidths,
      cellAlignment: pw.Alignment.center,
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
                style: pw.TextStyle(fontSize: 8.5, color: _muted),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 8.8,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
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

  static String formatRupiah(num amount) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);

  static String formatGeneratedAt([DateTime? value]) {
    final date = value ?? DateTime.now();
    try {
      return DateFormat('dd MMM yyyy HH:mm', 'id_ID').format(date);
    } catch (_) {
      return DateFormat('dd MMM yyyy HH:mm').format(date);
    }
  }

  static String formatDateRange(dynamic start, dynamic end) {
    return '${formatTableDate(start)} s/d ${formatTableDate(end)}';
  }

  static String formatFileDate(dynamic raw) {
    if (raw == null) return 'unknown-date';
    if (raw is DateTime) {
      return DateFormat('yyyy-MM-dd').format(raw);
    }

    final text = raw.toString().trim();
    if (text.isEmpty) return 'unknown-date';

    final parsed = DateTime.tryParse(text.replaceFirst(' ', 'T'));
    if (parsed != null) {
      return DateFormat('yyyy-MM-dd').format(parsed);
    }

    final dateOnly = text.contains('T')
        ? text.split('T').first
        : text.contains(' ')
        ? text.split(' ').first
        : text;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateOnly)) {
      return dateOnly;
    }

    return text
        .replaceAll(RegExp(r'[^0-9A-Za-z._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  static String _sanitizeSheetName(String value) {
    final cleaned = value.replaceAll(RegExp(r'[\\/*?:\[\]]'), ' ').trim();
    if (cleaned.isEmpty) return 'Laporan';
    return cleaned.length > 31 ? cleaned.substring(0, 31) : cleaned;
  }

  static double _columnWidthFor(
    int index,
    List<ReportPdfTable> tables,
    int totalColumns, {
    bool compact = false,
  }) {
    if (compact) {
      // Layanan | Kategori | Pesanan | Qty | Harga
      const compactWidths = [30.0, 20.0, 14.0, 14.0, 20.0];
      return index < compactWidths.length ? compactWidths[index] : 16;
    }
    final hasWideTransactionTable = tables.any(
      (table) =>
          table.headers.length >= 8 ||
          (table.headers.isNotEmpty && table.headers.first == 'Nota'),
    );
    if (hasWideTransactionTable) {
      switch (index) {
        case 0:
          return 22;
        case 1:
        case 2:
          return 12;
        case 3:
          return 18;
        case 4:
        case 5:
          return 13;
        case 6:
          return 14;
        default:
          return 15;
      }
    }

    if (totalColumns <= 6) {
      switch (index) {
        case 0:
          return 24;
        case 1:
          return 20;
        case 2:
          return 22;
        case 3:
          return 20;
        case 4:
          return 18;
        default:
          return 18;
      }
    }

    switch (index) {
      case 0:
        return 22;
      case 1:
        return 22;
      case 2:
        return 18;
      case 3:
        return 20;
      case 4:
        return 18;
      default:
        return 16;
    }
  }

  static Border _thinBorder(String colorHex) {
    return Border(
      borderStyle: BorderStyle.Thin,
      borderColorHex: ExcelColor.fromHexString(colorHex),
    );
  }

  static void _writeRow(
    Sheet sheet,
    int row,
    List<String> values,
    CellStyle style,
  ) {
    for (var col = 0; col < values.length; col++) {
      _writeCell(sheet, row, col, values[col], style);
    }
  }

  static int _writeMetricGridRow(
    Sheet sheet,
    int startRow,
    List<ReportPdfMetric> metrics,
    int totalColumns,
    CellStyle headerStyle,
    CellStyle bodyStyle, {
    int metricsPerRow = 3,
  }) {
    final columnsPerMetric = totalColumns ~/ metricsPerRow;
    final remainder = totalColumns % metricsPerRow;
    var currentColumn = 0;

    for (var i = 0; i < metricsPerRow; i++) {
      final span = columnsPerMetric + (i < remainder ? 1 : 0);
      final endColumn = currentColumn + span - 1;
      if (i < metrics.length) {
        final metric = metrics[i];
        _mergeWrite(
          sheet,
          startRow,
          currentColumn,
          startRow,
          endColumn,
          metric.title,
          headerStyle.copyWith(
            fontColorHexVal: ExcelColor.fromHexString('FFFFE3E6'),
            backgroundColorHexVal: ExcelColor.fromHexString('FFC91C39'),
            horizontalAlignVal: HorizontalAlign.Left,
          ),
        );
        _mergeWrite(
          sheet,
          startRow + 1,
          currentColumn,
          startRow + 1,
          endColumn,
          metric.value,
          bodyStyle.copyWith(
            boldVal: true,
            fontSizeVal: 14,
            fontColorHexVal: ExcelColor.fromHexString('FFFFFFFF'),
            backgroundColorHexVal: ExcelColor.fromHexString('FFC91C39'),
            horizontalAlignVal: HorizontalAlign.Left,
          ),
        );
      } else {
        _mergeWrite(
          sheet,
          startRow,
          currentColumn,
          startRow + 1,
          endColumn,
          '',
          bodyStyle,
        );
      }
      currentColumn = endColumn + 1;
    }

    sheet.setRowHeight(startRow, 22);
    sheet.setRowHeight(startRow + 1, 28);
    return startRow + 2;
  }

  static int _writePairedSummaryExcelTable(
    Sheet sheet,
    int startRow,
    ReportPdfTable table,
    CellStyle headerStyle,
    CellStyle bodyStyle,
  ) {
    final middleBorder = Border(
      borderStyle: BorderStyle.Thin,
      borderColorHex: ExcelColor.fromHexString('FFE6B7AA'),
    );
    final leftHeaderStyle = headerStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Left,
    );
    final valueHeaderStyle = headerStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Left,
    );
    final labelBodyStyle = bodyStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Left,
    );
    final valueBodyStyle = bodyStyle.copyWith(
      horizontalAlignVal: HorizontalAlign.Left,
    );

    void writeSummaryRow(
      int row,
      List<String> values,
      bool isHeader,
      bool odd,
    ) {
      final styles = isHeader
          ? [
              leftHeaderStyle,
              valueHeaderStyle.copyWith(rightBorderVal: middleBorder),
              leftHeaderStyle,
              valueHeaderStyle,
            ]
          : [
              labelBodyStyle.copyWith(
                backgroundColorHexVal: odd
                    ? ExcelColor.fromHexString('FFFFF8F5')
                    : null,
              ),
              valueBodyStyle.copyWith(
                rightBorderVal: middleBorder,
                backgroundColorHexVal: odd
                    ? ExcelColor.fromHexString('FFFFF8F5')
                    : null,
              ),
              labelBodyStyle.copyWith(
                backgroundColorHexVal: odd
                    ? ExcelColor.fromHexString('FFFFF8F5')
                    : null,
              ),
              valueBodyStyle.copyWith(
                backgroundColorHexVal: odd
                    ? ExcelColor.fromHexString('FFFFF8F5')
                    : null,
              ),
            ];

      for (var col = 0; col < 4; col++) {
        _writeCell(sheet, row, col, values[col], styles[col]);
      }
    }

    var row = startRow;
    for (var i = 0; i < table.rows.length; i++) {
      writeSummaryRow(row, table.rows[i], false, i.isOdd);
      row++;
    }
    return row;
  }

  static void _writeCell(
    Sheet sheet,
    int row,
    int column,
    String value,
    CellStyle style,
  ) {
    final cell = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
    );
    cell.value = TextCellValue(value);
    cell.cellStyle = style;
  }

  static void _mergeWrite(
    Sheet sheet,
    int startRow,
    int startColumn,
    int endRow,
    int endColumn,
    String value,
    CellStyle style,
  ) {
    final start = CellIndex.indexByColumnRow(
      columnIndex: startColumn,
      rowIndex: startRow,
    );
    final end = CellIndex.indexByColumnRow(
      columnIndex: endColumn,
      rowIndex: endRow,
    );
    sheet.merge(start, end);
    final cell = sheet.cell(start);
    cell.value = TextCellValue(value);
    cell.cellStyle = style;
    if (startRow != endRow || startColumn != endColumn) {
      sheet.setMergedCellStyle(start, style);
    }
  }

  static String _escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';
}
