import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:typed_data';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/laporan_provider.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_skeleton.dart';
import 'package:piposmart_pro/screens/report/pendapatan/laporan_pendapatan_detail_screen.dart';
import 'package:piposmart_pro/screens/report/widgets/report_loading_skeletons.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/report_access_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/report_download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/report_export_builder.dart';
import 'package:piposmart_pro/core/utils/report_export_service.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/core/utils/payment_icon_helper.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

final pendapatanRp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String pendapatanDayLabel(String tanggal) {
    try {
      final dt = parseReportDate(tanggal);
      if (dt == null) return tanggal;
      return DateFormat('EEE, dd MMM yyyy', 'id_ID').format(dt);
    } catch (_) {
      return tanggal;
    }
  }

String pendapatanDetectKategori(String nama) {
    final n = nama.toLowerCase();
    if (n.contains('qris')) {
      return 'QRIS';
    }
    if (n.contains('transfer') ||
        n.contains('bank') ||
        n.contains('bca') ||
        n.contains('bni') ||
        n.contains('bri')) {
      return 'Transfer';
    }
    if (n.contains('gopay') || n.contains('ovo') || n.contains('dana')) {
      return 'E-Wallet';
    }
    return 'Cash';
  }

String pendapatanResolveDisplayName(String nama, String kategori) {
    switch (kategori) {
      case 'Transfer':
        return PaymentNameHelper.getBankDisplayName(nama);
      case 'E-Wallet':
        return PaymentNameHelper.getEwalletDisplayName(nama);
      default:
        return PaymentNameHelper.getCategoryDisplayName(nama);
    }
  }

String pendapatanResolveAsset(String nama, String kategori) {
    String? path;
    if (kategori == 'Transfer') {
      path = PaymentAssetUtil.getBankLogo(nama);
    } else if (kategori == 'E-Wallet') {
      path = PaymentAssetUtil.getEwalletLogo(nama);
    }
    return path ?? PaymentAssetUtil.getCategoryImage(kategori);
  }
