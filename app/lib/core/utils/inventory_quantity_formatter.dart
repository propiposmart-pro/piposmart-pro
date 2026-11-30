import 'quantity_formatter.dart';

String formatInventoryMovementAmount(
  Map<String, dynamic> row, {
  required String fallbackUnit,
  String inputQuantityKey = 'input_quantity',
  String inputUnitKey = 'input_unit',
  String beforeKey = 'stock_before',
  String afterKey = 'stock_after',
  String typeKey = 'type',
}) {
  final type = row[typeKey]?.toString() ?? '';
  final sign = type == 'out' ? '-' : '+';
  final inputQuantity = (row[inputQuantityKey] as num?)?.toDouble();
  final inputUnit = row[inputUnitKey]?.toString().trim() ?? '';
  if (inputQuantity != null && inputQuantity > 0 && inputUnit.isNotEmpty) {
    return '$sign${formatCompactQuantity(inputQuantity, maxDecimalDigits: 3)} $inputUnit';
  }
  final before = (row[beforeKey] as num?)?.toDouble() ?? 0;
  final after = (row[afterKey] as num?)?.toDouble() ?? 0;
  final delta = after - before;
  final deltaSign = delta > 0 ? '+' : '';
  return '$deltaSign${formatCompactQuantity(delta, maxDecimalDigits: 3)} $fallbackUnit';
}
