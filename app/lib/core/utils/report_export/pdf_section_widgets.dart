part of '../report_export_builder.dart';

class PdfSectionWidgets {
  PdfSectionWidgets._();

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
                  color: ReportExportBuilder._ink,
                ),
              ),
              pw.Text(
                doc.title,
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: ReportExportBuilder._red,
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
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    color: ReportExportBuilder._muted,
                  ),
                ),
                pw.Text(
                  doc.generatedAtLabel!,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: ReportExportBuilder._red,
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
            ReportExportBuilder._red,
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
                      ReportExportBuilder.sanitizeText(
                        doc.outletName ?? '',
                        fallback: doc.appName,
                      ),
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
              color: ReportExportBuilder._red,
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
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      color: ReportExportBuilder._muted,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      n,
                      style: pw.TextStyle(
                        fontSize: 7.8,
                        color: ReportExportBuilder._muted,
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
}
