import 'package:flutter/material.dart';

/// Warna stabil untuk kategori pengeluaran, diturunkan dari id kategori.
///
/// Id yang sama selalu menghasilkan warna yang sama (di daftar kategori maupun
/// di grafik laporan), dan kategori baru mendapat warna berbeda karena hue
/// dibagi rata di roda warna (golden angle).
Color kategoriColor(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
  }
  final hue = (hash * 137.508) % 360;
  return HSLColor.fromAHSL(1, hue, 0.62, 0.48).toColor();
}
