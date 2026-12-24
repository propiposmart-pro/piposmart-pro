import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/constants/api_endpoints.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/shared/widgets/nota_text_builder.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// QR link nota online. Mengambil token bertanda tangan dulu, supaya link
/// yang dipindai berisi alamat dan catatan. Link lama hanya ringkasan.
/// Menambahkan token nota bertanda tangan ke snapshot (bila belum ada), supaya
/// link nota yang dikirim atau dipindai berisi alamat dan catatan. Kalau gagal,
/// snapshot dikembalikan apa adanya (link lama, hanya ringkasan).
Future<Map> resolveNotaToken(Map snapshot) async {
  // Token dan rincian deposit diambil bersama dari server. Lewati hanya jika
  // keduanya sudah ada di snapshot.
  final hasToken = (snapshot['nota_token']?.toString() ?? '').isNotEmpty;
  if (hasToken && snapshot['deposit_info'] is Map) return snapshot;
  final trxId =
      snapshot['tr_id']?.toString() ??
      snapshot['transaction_id']?.toString() ??
      snapshot['tr_code']?.toString() ??
      snapshot['transaction_code']?.toString();
  if (trxId == null || trxId.isEmpty || trxId == '-') return snapshot;
  try {
    final response = await ApiClient.get(
      ApiEndpoints.notaToken(trxId),
      token: AuthStorage.token,
    );
    final body = jsonDecode(response.body);
    final data = body is Map<String, dynamic> ? body['data'] : null;
    final token = data is Map<String, dynamic> ? data['token'] : null;
    final deposit = data is Map<String, dynamic> ? data['deposit'] : null;
    final merged = <String, dynamic>{...snapshot};
    if (token is String && token.isNotEmpty) {
      merged['nota_token'] = token;
    }
    if (deposit is Map && deposit['tipe'] != null) {
      merged['deposit_info'] = deposit;
      merged['metode_pembayaran_nama'] = deposit['tipe'] == 'KG'
          ? 'Deposit Kg'
          : 'Deposit Rupiah';
    }
    return merged;
  } catch (_) {
    // Abaikan: pakai data yang sudah ada.
  }
  return snapshot;
}

class NotaQr extends StatefulWidget {
  final Map snapshot;
  final double size;
  final double padding;

  const NotaQr({
    super.key,
    required this.snapshot,
    required this.size,
    this.padding = 0,
  });

  @override
  State<NotaQr> createState() => _NotaQrState();
}

class _NotaQrState extends State<NotaQr> {
  late Map _snapshot;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.snapshot;
    _resolveToken();
  }

  @override
  void didUpdateWidget(covariant NotaQr oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot != widget.snapshot) {
      _snapshot = widget.snapshot;
      _resolveToken();
    }
  }

  Future<void> _resolveToken() async {
    if ((_snapshot['nota_token']?.toString() ?? '').isNotEmpty) return;
    final trxId =
        _snapshot['tr_id']?.toString() ??
        _snapshot['transaction_id']?.toString() ??
        _snapshot['tr_code']?.toString() ??
        _snapshot['transaction_code']?.toString();
    if (trxId == null || trxId.isEmpty || trxId == '-') return;
    try {
      final response = await ApiClient.get(
        ApiEndpoints.notaToken(trxId),
        token: AuthStorage.token,
      );
      final body = jsonDecode(response.body);
      final data = body is Map<String, dynamic> ? body['data'] : null;
      final token = data is Map<String, dynamic> ? data['token'] : null;
      if (token is String && token.isNotEmpty && mounted) {
        setState(() => _snapshot = {..._snapshot, 'nota_token': token});
      }
    } catch (_) {
      // Tetap pakai link lama bila gagal.
    }
  }

  @override
  Widget build(BuildContext context) {
    return QrImageView(
      data: NotaTextBuilder.getLinkNota(_snapshot),
      size: widget.size,
      padding: EdgeInsets.all(widget.padding),
      backgroundColor: Colors.white,
      semanticsLabel: 'QR nota online',
    );
  }
}
