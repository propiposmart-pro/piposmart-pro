import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';

/// Unggah icon kustom produk. Server mengompres gambar, lalu mengembalikan
/// path/URL icon yang disimpan sebagai `iconPath`.
Future<String> uploadLayananIcon(File file) async {
  final request = http.MultipartRequest(
    'POST',
    Uri.parse('${ApiClient.baseUrl}/layanan/icon'),
  );
  request.headers['Authorization'] = 'Bearer ${AuthStorage.token}';
  request.files.add(await http.MultipartFile.fromPath('icon', file.path));

  final streamed = await request.send().timeout(const Duration(seconds: 30));
  final raw = await streamed.stream.bytesToString();

  // Server yang belum memuat endpoint ini membalas teks biasa (404), bukan JSON.
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    throw Exception(
      streamed.statusCode == 404
          ? 'Fitur upload icon belum tersedia di server. Hubungi admin.'
          : 'Gagal mengunggah icon (kode ${streamed.statusCode})',
    );
  }
  final body = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  if (streamed.statusCode == 200 && body['status'] == true) {
    final url = body['data']?['url']?.toString() ?? '';
    if (url.isNotEmpty) return url;
  }
  throw Exception(body['message']?.toString() ?? 'Gagal mengunggah icon');
}
