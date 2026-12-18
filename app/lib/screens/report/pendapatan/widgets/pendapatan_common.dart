import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/finance_model.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/core/utils/payment_name_helper.dart';

final pendapatanRp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String pendapatanDayLabel(String tanggal) {
  try {
    final dt = parseReportDate(tanggal);
    if (dt == null) return tanggal;
    return DateFormat('EEE, dd MMM yy', 'id_ID').format(dt);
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
