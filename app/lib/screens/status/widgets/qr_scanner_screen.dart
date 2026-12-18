import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _controller;
  bool _hasScanned = false;
  bool _torchOn = false; // ← ganti pakai state biasa

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      returnImage: false,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _extractId(String raw) {
    debugPrint('=== QR RAW VALUE: $raw');
    final trimmed = raw.trim();

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.pathSegments.isNotEmpty) {
        var segment = uri.pathSegments.last.trim();
        // Token nota baru: "<base64(trxID)>.<tanda tangan>". Yang dipakai
        // hanya bagian ID; tanda tangan tidak perlu untuk pencarian.
        if (segment.contains('.')) segment = segment.split('.').first;
        final id = _decodeTrxId(segment);
        if (id != null) return id;
        return segment;
      }
    }

    return _decodeTrxId(trimmed) ?? trimmed;
  }

  /// Mengubah base64 (url-safe, tanpa padding) menjadi kode nota, mis.
  /// "VFJYLzMuMDAxLzE5" -> "TRX/3.001/19". Hanya dipakai bila hasilnya
  /// berbentuk kode nota (mengandung "/" dan tanpa spasi).
  String? _decodeTrxId(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]+={0,2}$').hasMatch(value)) return null;
    try {
      final decoded = utf8
          .decode(base64Url.decode(base64Url.normalize(value)))
          .trim();
      if (decoded.contains('/') && !decoded.contains(' ')) {
        debugPrint('=== BASE64 DECODED: $decoded');
        return decoded;
      }
    } catch (_) {}
    return null;
  }

  void _toggleTorch() {
    _controller.toggleTorch();
    setState(() => _torchOn = !_torchOn);
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;

    final candidates = capture.barcodes
        .where((b) => b.rawValue != null && b.rawValue!.isNotEmpty)
        .toList();

    if (candidates.isEmpty) return;

    final barcode = candidates.first;
    setState(() => _hasScanned = true);

    final result = _extractId(barcode.rawValue!);
    debugPrint('=== FINAL RESULT DIKIRIM: $result');

    if (result.isEmpty) {
      setState(() => _hasScanned = false);
      return;
    }

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text(
          'Scan QR Struk',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: Icon(
              _torchOn ? Icons.flash_on : Icons.flash_off,
              color: _torchOn ? AppPalette.primary : Colors.white,
            ),
            onPressed: _toggleTorch,
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: AppPalette.primary, width: 3),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (_hasScanned)
            const Center(
              child: CircularProgressIndicator(color: AppPalette.primary),
            ),
          const Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: Text(
              'Arahkan kamera ke QR Code pada struk',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mengubah isi QR (link nota atau base64 kode nota) menjadi kode transaksi.
/// Nilai yang tidak dikenali dikembalikan apa adanya.
String decodeScannedNotaCode(String raw) {
  final value = raw.trim();
  String? decodeB64(String v) {
    if (!RegExp(r'^[A-Za-z0-9_+/-]+={0,2}$').hasMatch(v)) return null;
    try {
      final d = utf8
          .decode(
            base64Url.decode(
              base64Url.normalize(v.replaceAll('+', '-').replaceAll('/', '_')),
            ),
          )
          .trim();
      if (d.contains('/') && !d.contains(' ')) return d;
    } catch (_) {}
    return null;
  }

  if (value.startsWith('http://') || value.startsWith('https://')) {
    final uri = Uri.tryParse(value);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      var seg = uri.pathSegments.last.trim();
      if (seg.contains('.')) seg = seg.split('.').first;
      return decodeB64(seg) ?? seg;
    }
  }
  return decodeB64(value) ?? value;
}
