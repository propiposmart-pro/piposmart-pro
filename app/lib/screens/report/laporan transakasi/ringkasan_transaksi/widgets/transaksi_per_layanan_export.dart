part of '../transaksi_per_layanan_screen.dart';

extension _LayananExport on _TransaksiPerLayananScreenState {
  Future<void> _showExportSheet(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (blockExportIfExpired(context)) return;
    if (items.isEmpty) {
      CustomToast.show(
        context,
        message: 'Belum ada data layanan untuk diunduh',
        isError: true,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportDownloadSheet(
        isExporting: _isExporting,
        description:
            'Download laporan transaksi per layanan dengan branding Piposmart Pro.',
        onExportPdf: () {
          Navigator.of(sheetContext).pop();
          _exportPdf(items, header);
        },
        onExportExcel: () {
          Navigator.of(sheetContext).pop();
          _exportExcel(items, header);
        },
      ),
    );
  }

  ReportPdfDocument _buildExportDocument(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
    Uint8List? logoBytes,
  ) {
    return ReportPdfDocument(
      title: 'Transaksi Per Layanan',
      subtitle:
          'Analisa performa layanan berdasarkan jumlah pesanan, kuantitas, dan kontribusi penjualan.',
      periodLabel: _exportPeriodLabel,
      rangeLabel: ReportExportBuilder.formatDateRange(_startDate, _endDate),
      filterLabel: _filter.filterBerdasarkan,
      generatedAtLabel: ReportExportBuilder.formatGeneratedAt(),
      primaryValue: ReportExportBuilder.formatRupiah(header.totalHarga),
      primaryCaption: 'Total penjualan layanan periode ini',
      metrics: [
        ReportPdfMetric(
          title: 'Total Layanan',
          value: '${header.totalLayanan} layanan',
          background: PdfColor.fromHex(AppPalette.primaryPaleHex),
          accent: PdfColor.fromHex(AppPalette.primaryHex),
        ),
        ReportPdfMetric(
          title: 'Total Pesanan',
          value: '${header.totalPesanan} pesanan',
          background: PdfColor.fromHex('#F5F8FF'),
          accent: PdfColor.fromHex('#3B82F6'),
        ),
        ReportPdfMetric(
          title: 'Total Quantity',
          value: header.totalQuantityText,
          background: PdfColor.fromHex('#F3FBF6'),
          accent: PdfColor.fromHex('#10B981'),
        ),
      ],
      tables: [
        ReportPdfTable(
          title: 'Tabel Layanan',
          subtitle: 'Urut dari kontribusi penjualan terbesar.',
          headers: const ['Layanan', 'Kategori', 'Pesanan', 'Qty', 'Harga'],
          rows: items
              .map(
                (item) => [
                  item.namaLayanan,
                  item.subLabel,
                  '${item.totalPesanan}',
                  item.totalQty,
                  ReportExportBuilder.formatRupiah(item.totalHarga),
                ],
              )
              .toList(),
        ),
      ],
      logoBytes: logoBytes,
    );
  }

  Future<void> _exportPdf(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = context.read<LaporanProvider>();
      await provider.completeExportPages('layanan');
      final exportItems = _buildRankedItems(provider.transaksiPerLayanan);
      final exportHeader = _buildHeader(provider, exportItems);
      final logoBytes = await ReportExportService.loadLogoBytes();
      final document = _buildExportDocument(
        exportItems,
        exportHeader,
        logoBytes,
      );
      if (!mounted) return;
      await ReportExportService.exportPdf(
        context: context,
        document: document,
        fileName:
            'transaksi_per_layanan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.pdf',
        shareTitle: 'Transaksi Per Layanan $_dateLabel',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = context.read<LaporanProvider>();
      await provider.completeExportPages('layanan');
      final exportItems = _buildRankedItems(provider.transaksiPerLayanan);
      final exportHeader = _buildHeader(provider, exportItems);
      final document = _buildExportDocument(exportItems, exportHeader, null);
      if (!mounted) return;
      await ReportExportService.exportExcel(
        context: context,
        document: document,
        fileName:
            'transaksi_per_layanan_${ReportExportBuilder.formatFileDate(_startDate)}_sd_${ReportExportBuilder.formatFileDate(_endDate)}.xlsx',
        shareTitle: 'Transaksi Per Layanan $_dateLabel',
        compact: true,
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: 'Gagal export laporan: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}
