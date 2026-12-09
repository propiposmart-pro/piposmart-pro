import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/screens/report/keuntungan/keuntungan_data.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';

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
