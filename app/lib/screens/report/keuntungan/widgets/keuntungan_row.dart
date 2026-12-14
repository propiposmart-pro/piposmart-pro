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
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_common.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_ring_painter.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_ring_card.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_mini_tile.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_hero_trend.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_section.dart';
import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_filter_sheet.dart';

class KeuntunganRow {
  final String label;
  final String value;
  final bool bold;
  final VoidCallback? onTap;
  const KeuntunganRow(this.label, this.value, {this.bold = false, this.onTap});
}
