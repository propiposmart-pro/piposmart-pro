import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final NumberFormat piutangRp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

const List<BoxShadow> piutangShadow = [
  BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
];
