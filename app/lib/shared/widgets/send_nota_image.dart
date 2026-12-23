import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/shared/widgets/nota_text_builder.dart';
import 'package:piposmart_pro/shared/widgets/nota_digital_invoice.dart';
import 'package:piposmart_pro/shared/widgets/nota_preview_widget.dart';
import 'package:piposmart_pro/shared/widgets/nota_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SendNotaImage {
  static const MethodChannel _channel = MethodChannel(
    'com.piposmart/file_provider',
  );

  /// Render widget ke PNG tanpa dibatasi tinggi layar. Paket screenshot
  /// me-layout ulang struk dengan tinggi view perangkat, sehingga struk yang
  /// lebih tinggi dari layar overflow dan tercetak garis kuning-hitam.
  static Future<Uint8List> _captureUnbounded(
    BuildContext context,
    Widget child,
  ) async {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      throw StateError('Overlay tidak ditemukan untuk membuat gambar nota');
    }
    final key = GlobalKey();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -10000,
        top: 0,
        child: Material(
          color: Colors.white,
          child: UnconstrainedBox(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: key,
              child: MediaQuery(data: MediaQuery.of(context), child: child),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    try {
      // Beri waktu untuk layout dan memuat gambar jaringan (logo, QR).
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    } finally {
      entry.remove();
    }
  }

  static Future<void> share({
    required BuildContext context,
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
    bool? isBusiness,
    bool directToWhatsApp = false,
    bool physicalReceipt = false,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final renderBox = context.findRenderObject();
    final origin = renderBox is RenderBox && renderBox.hasSize
        ? renderBox.localToGlobal(Offset.zero) & renderBox.size
        : null;
    final loading = PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      barrierColor: Colors.black38,
      pageBuilder: (_, _, _) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    navigator.push(loading);

    void dismissLoading() {
      if (navigator.mounted && loading.isActive) {
        navigator.removeRoute(loading);
      }
    }

    try {
      // Token dulu, supaya QR di gambar dan link di caption sama-sama lengkap.
      snapshot = await resolveNotaToken(snapshot);

      final imageBytes = await _captureUnbounded(
        context,
        // Struk Digital model invoice (seperti Piposmart lama).
        physicalReceipt
            ? NotaPreviewWidget(
                snapshot: snapshot,
                customer: customer,
                nota: nota,
                digital: false,
              )
            : NotaDigitalInvoice(
                snapshot: snapshot,
                customer: customer,
                nota: nota,
              ),
      );

      final dir = await getTemporaryDirectory();
      final receiptDir = await dir.createTemp('nota_');
      final file = File('${receiptDir.path}/nota.png');
      await file.writeAsBytes(imageBytes);

      dismissLoading();
      if (!context.mounted) return;

      final caption = _buildCaption(
        snapshot: snapshot,
        customer: customer,
        nota: nota,
      );

      if (directToWhatsApp && Platform.isAndroid) {
        try {
          await _channel.invokeMethod('shareImageToWhatsApp', {
            'path': file.path,
            'isBusiness': isBusiness,
            'text': caption,
            'phone': _normalizeWhatsAppPhone(customer?.phone),
          });
          return;
        } catch (_) {
          // Fallback ke share sheet jika intent direct gagal di device tertentu.
        }
      }

      // Fallback generic share sheet
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: caption,
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      dismissLoading();
      if (context.mounted) {
        CustomToast.show(
          context,
          message: 'Gagal menyiapkan nota untuk dibagikan.',
          isError: true,
        );
      }
      debugPrint('Receipt share failed: $e');
    }
  }

  static String? _normalizeWhatsAppPhone(String? raw) {
    if (raw == null) return null;
    var phone = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.startsWith('+')) phone = phone.substring(1);
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';
    if (!phone.startsWith('62') || phone.length < 10) return null;
    return phone;
  }

  // Caption hanya pengantar singkat — rincian nota sudah tercetak di gambar,
  // jadi tidak perlu diulang sebagai teks.
  /// Kirim isi nota sebagai pesan teks (tanpa gambar). Isi pesan memakai
  /// perakit pesan WhatsApp yang sama dengan semua entry-point lain.
  static Future<void> shareText({
    required BuildContext context,
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
  }) async {
    final renderBox = context.findRenderObject();
    final origin = renderBox is RenderBox && renderBox.hasSize
        ? renderBox.localToGlobal(Offset.zero) & renderBox.size
        : null;
    final text = NotaTextBuilder.buildWhatsAppMessage(
      snapshot: snapshot,
      customer: customer,
      nota: nota,
    );
    // Langsung ke chat customer lewat wa.me; kalau nomor kosong atau gagal
    // dibuka, pakai share sheet.
    final phone = _normalizeWhatsAppPhone(customer?.phone);
    if (phone != null) {
      final uri = Uri.https('wa.me', '/$phone', {'text': text});
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    }
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
  }

  static String _buildCaption({
    required Map snapshot,
    required Customer? customer,
    NotaSettings? nota,
  }) {
    final outletName = nota?.cnNamaOutlet ?? 'Piposmart Pro Laundry';
    final rawName = customer?.name.trim().isNotEmpty == true
        ? customer!.name.trim()
        : (snapshot['customer_name'] ?? snapshot['pelanggan'] ?? '')
              .toString()
              .trim();
    final greetName = rawName.isNotEmpty ? ' $rawName' : '';

    final lines = <String>[
      'Halo Kak$greetName 👋',
      '🧺 Terima kasih sudah mempercayakan cucian ke $outletName.',
      'Rincian pesanan bisa dilihat pada gambar nota di atas ya.',
      'Lihat nota online: ${NotaTextBuilder.getLinkNota(snapshot)}',
    ];

    final footerText = nota?.whatsappFooterText ?? '';
    if (footerText.isNotEmpty) {
      lines.add(footerText);
    }

    return lines.join('\n\n');
  }
}
