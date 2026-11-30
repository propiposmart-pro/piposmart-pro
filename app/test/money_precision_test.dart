import 'package:flutter_test/flutter_test.dart';
import 'package:piposmart_pro/core/utils/money.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

void main() {
  test('fractional weight and old stored totals display the same rupiah', () {
    final raw = 2.8 * 5500;
    expect(normalizeMoney(raw), 15400);
    expect(CurrencyFormatter.formatToRupiah(raw), 'Rp15.400');
    expect(CurrencyFormatter.formatNumberToInput(raw), '15.400');
    expect(raw.round(), 15400);
  });

  test('normalization preserves discount fractions and outlet boundaries', () {
    final discount = normalizeMoney(15405 * 0.025);
    expect(discount, 385.13);
    expect(normalizeMoney(15405 - discount), 15019.87);
    final total = normalizeMoney(2.8 * 5000);
    expect((total / 500).floor() * 500, 14000);
    expect((total / 500).ceil() * 500, 14000);
  });
}
