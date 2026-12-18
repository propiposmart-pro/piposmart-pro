import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import 'report_export_builder.dart';
import '../../shared/widgets/custom_toast.dart';

class ReportExportService {
  static Future<Uint8List?> loadLogoBytes() async {
    try {
      final data = await rootBundle.load(
        'assets/asset_piposmartPro/logos/Refined_Piposmart_Pro_red_monogram.png',
      );
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Melengkapi dokumen dengan identitas outlet aktif (kartu merah laporan).
  static ReportPdfDocument _withOutlet(
    BuildContext context,
    ReportPdfDocument document,
  ) {
    try {
      final outlet = context.read<AppProvider>().outlet;
      if (outlet == null) return document;
      final parts = <String>[
        if ((outlet.alamat ?? '').trim().isNotEmpty) outlet.alamat!.trim(),
        if ((outlet.kecamatan ?? '').trim().isNotEmpty)
          outlet.kecamatan!.trim(),
        if ((outlet.kota ?? '').trim().isNotEmpty) outlet.kota!.trim(),
        if ((outlet.provinsi ?? '').trim().isNotEmpty) outlet.provinsi!.trim(),
      ];
      return document.withOutlet(
        name: outlet.nama,
        phone: outlet.noHp,
        address: parts.join(', '),
      );
    } catch (_) {
      return document;
    }
  }

  static Future<void> exportPdf({
    required BuildContext context,
    required ReportPdfDocument document,
    required String fileName,
    required String shareTitle,
  }) async {
    final bytes = await ReportExportBuilder.buildPdf(
      _withOutlet(context, document),
    );
    if (!context.mounted) return;
    await exportPdfBytes(
      context: context,
      bytes: bytes,
      fileName: fileName,
      shareTitle: shareTitle,
    );
  }

  /// Membuka dialog cetak sistem (printer yang terhubung ke HP).
  static Future<void> printPdf({
    required BuildContext context,
    required ReportPdfDocument document,
    required String jobName,
  }) async {
    final bytes = await ReportExportBuilder.buildPdf(
      _withOutlet(context, document),
    );
    await Printing.layoutPdf(name: jobName, onLayout: (_) async => bytes);
  }

  static Future<void> exportPdfBytes({
    required BuildContext context,
    required Uint8List bytes,
    required String fileName,
    required String shareTitle,
  }) async {
    final directory = await _resolveExportDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        text: shareTitle,
        subject: shareTitle,
      ),
    );

    if (shareResult.status == ShareResultStatus.success) {
      CustomToast.show(context, message: 'PDF berhasil dibuat dan dibagikan');
    }
  }

  static Future<void> exportCsv({
    required BuildContext context,
    required ReportPdfDocument document,
    required String fileName,
    required String shareTitle,
  }) async {
    final csv = ReportExportBuilder.buildCsv(document);
    final directory = await _resolveExportDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsString(csv, flush: true);

    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        text: shareTitle,
        subject: shareTitle,
      ),
    );

    if (shareResult.status == ShareResultStatus.success) {
      CustomToast.show(context, message: 'CSV berhasil dibuat dan dibagikan');
    }
  }

  static Future<void> exportExcel({
    required BuildContext context,
    required ReportPdfDocument document,
    required String fileName,
    required String shareTitle,
    bool compact = false,
  }) async {
    final bytes = ReportExportBuilder.buildExcel(
      _withOutlet(context, document),
      compact: compact,
    );
    final directory = await _resolveExportDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType:
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        text: shareTitle,
        subject: shareTitle,
      ),
    );

    if (shareResult.status == ShareResultStatus.success) {
      CustomToast.show(context, message: 'Excel berhasil dibuat dan dibagikan');
    }
  }

  static Future<Directory> _resolveExportDirectory() async {
    final candidates = <Directory>[];

    final appDir = await getApplicationDocumentsDirectory();
    candidates.add(Directory('${appDir.path}/exports'));

    final tempDir = await getTemporaryDirectory();
    candidates.add(Directory('${tempDir.path}/exports'));

    for (final candidate in candidates) {
      try {
        await candidate.create(recursive: true);
        final probe = File('${candidate.path}/.write_test');
        await probe.writeAsString('ok');
        if (await probe.exists()) {
          await probe.delete();
        }
        return candidate;
      } catch (_) {
        continue;
      }
    }

    return await Directory.systemTemp.createTemp('piposmart_exports_');
  }
}
