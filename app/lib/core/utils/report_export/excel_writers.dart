part of '../report_export_builder.dart';

class ExcelWriters {
  ExcelWriters._();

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
}
