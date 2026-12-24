import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:piposmart_pro/core/theme/app_palette.dart';

part 'report_export/pdf_section_widgets.dart';
part 'report_export/pdf_table_widgets.dart';
part 'report_export/excel_writers.dart';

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

  /// Indeks kolom yang dibuat rata kiri (kolom lain rata tengah).
  final Set<int> leftAlignedColumns;

  const ReportPdfTable({
    required this.title,
    this.subtitle,
    required this.headers,
    required this.rows,
    this.leftAlignedColumns = const {},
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
        ExcelWriters._columnWidthFor(
          i,
          documentData.tables,
          totalColumns,
          compact: compact,
        ),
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
      leftBorder: ExcelWriters._thinBorder('FFF3C9D0'),
      rightBorder: ExcelWriters._thinBorder('FFF3C9D0'),
      topBorder: ExcelWriters._thinBorder('FFF3C9D0'),
      bottomBorder: ExcelWriters._thinBorder('FFF3C9D0'),
    );
    final bodyStyle = CellStyle(
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('FF2A211F'),
      horizontalAlign: compact ? HorizontalAlign.Center : HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
      textWrapping: TextWrapping.WrapText,
      leftBorder: ExcelWriters._thinBorder('FFEFE6E8'),
      rightBorder: ExcelWriters._thinBorder('FFEFE6E8'),
      topBorder: ExcelWriters._thinBorder('FFEFE6E8'),
      bottomBorder: ExcelWriters._thinBorder('FFEFE6E8'),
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
    ExcelWriters._mergeWrite(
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
    ExcelWriters._mergeWrite(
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
      ExcelWriters._mergeWrite(
        sheet,
        row,
        0,
        row,
        lastColumnIndex,
        line,
        outletInfoStyle,
      );
      sheet.setRowHeight(row, 18);
      row++;
    }
    row++;

    final periodText = documentData.periodLabel.trim();
    final rangeText = documentData.rangeLabel?.trim() ?? '';
    final hasDistinctRange =
        rangeText.isNotEmpty &&
        !PdfTableWidgets._sameMetadataValue(rangeText, periodText);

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
      ExcelWriters._writeCell(sheet, row, 0, item[0], labelStyle);
      ExcelWriters._mergeWrite(
        sheet,
        row,
        1,
        row,
        lastColumnIndex,
        item[1],
        valueStyle,
      );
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
      row = ExcelWriters._writeMetricGridRow(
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
      final paired = PdfTableWidgets._isPairedSummaryTable(table);
      if (!paired) {
        ExcelWriters._mergeWrite(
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
        ExcelWriters._mergeWrite(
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
      if (PdfTableWidgets._isPairedSummaryTable(table)) {
        row = ExcelWriters._writePairedSummaryExcelTable(
          sheet,
          row,
          table,
          headerStyle,
          bodyStyle,
        );
      } else {
        ExcelWriters._writeRow(sheet, row, table.headers, headerStyle);
        row++;
        for (final tableRow in table.rows) {
          ExcelWriters._writeRow(sheet, row, tableRow, bodyStyle);
          row++;
        }
      }
      row++;
    }

    // Disclaimer.
    final notes = documentData.disclaimers.isNotEmpty
        ? documentData.disclaimers
        : ReportPdfDocument.defaultDisclaimers;
    ExcelWriters._mergeWrite(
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
      ExcelWriters._mergeWrite(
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
          PdfSectionWidgets._buildTopBar(documentData, image),
          pw.SizedBox(height: 12),
          PdfSectionWidgets._buildHero(documentData),
          for (final table in documentData.tables) ...[
            pw.SizedBox(height: 14),
            if (!PdfTableWidgets._isPairedSummaryTable(table))
              PdfTableWidgets._buildTableHeader(table),
            PdfTableWidgets._buildTableBody(table),
          ],
          if (documentData.conclusion != null) ...[
            pw.SizedBox(height: 16),
            PdfSectionWidgets._buildConclusion(documentData.conclusion!),
          ],
          pw.SizedBox(height: 16),
          PdfSectionWidgets._buildDisclaimer(documentData),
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

  static String _escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';
}
