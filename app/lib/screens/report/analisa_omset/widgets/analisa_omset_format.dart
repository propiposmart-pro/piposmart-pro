part of '../analisa_omset_screen.dart';

String _signed(double v) {
  final s = v.abs().toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  if (v > 0) return '+$s';
  if (v < 0) return '-$s';
  return '0';
}

String _signedRupiah(double v) {
  final formatted = CurrencyFormatter.formatToRupiah(v.abs());
  if (v > 0) return '+$formatted';
  if (v < 0) return '-$formatted';
  return formatted;
}
