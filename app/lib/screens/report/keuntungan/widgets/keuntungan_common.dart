import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final keuntunganRp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);
final keuntunganYmd = DateFormat('yyyy-MM-dd');
final keuntunganDmy = DateFormat('d MMM yyyy', 'id_ID');

enum KeuntunganPeriode { harian, mingguan, bulanan, kustom }

BoxDecoration keuntunganCardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  boxShadow: const [
    BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 5)),
  ],
);
