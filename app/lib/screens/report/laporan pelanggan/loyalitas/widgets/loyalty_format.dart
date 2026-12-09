import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Format rupiah yang dipakai di semua widget Loyalitas.
final NumberFormat loyaltyRupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

/// Warna medali untuk peringkat 1-3. Peringkat lain memakai warna utama.
const Color loyaltyGold = Color(0xFFE0A526);
const Color loyaltySilver = Color(0xFF9AA5B1);
const Color loyaltyBronze = Color(0xFFC07A45);

Color loyaltyRankColor(int rank) => switch (rank) {
  1 => loyaltyGold,
  2 => loyaltySilver,
  3 => loyaltyBronze,
  _ => const Color(0xFF1B2A4A),
};

/// Dua huruf awal dari nama, misalnya "Muhammad Ali" menjadi "MA".
String loyaltyInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}

/// Kartu putih standar untuk widget Loyalitas.
BoxDecoration loyaltyCardDecoration({double radius = 20}) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(radius),
  boxShadow: const [
    BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
  ],
);
