import 'package:flutter/material.dart';

/// Palet warna untuk rak. Warna dipilih dari nama rak, jadi rak yang sama
/// selalu berwarna sama di mana pun ditampilkan (pilihan rak & detail order).
const List<Color> rakPalette = [
  Color(0xFF2563EB), // biru
  Color(0xFF16A34A), // hijau
  Color(0xFFF59E0B), // kuning
  Color(0xFF7C3AED), // ungu
  Color(0xFF0891B2), // teal
  Color(0xFFDB2777), // pink
];

Color rakColorFor(String name) {
  var hash = 0;
  for (final unit in name.trim().toLowerCase().codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return rakPalette[hash % rakPalette.length];
}

/// Bentuk ikon per rak, dipilih dari nama rak (sama seperti warnanya).
const List<IconData> rakIcons = [
  Icons.inventory_2_rounded,
  Icons.storage_rounded,
  Icons.view_module_rounded,
  Icons.layers_rounded,
  Icons.category_rounded,
  Icons.archive_rounded,
  Icons.dns_rounded,
  Icons.widgets_rounded,
];

IconData rakIconFor(String name) {
  var hash = 7;
  for (final unit in name.trim().toLowerCase().codeUnits) {
    hash = (hash * 37 + unit) & 0x7fffffff;
  }
  return rakIcons[hash % rakIcons.length];
}
