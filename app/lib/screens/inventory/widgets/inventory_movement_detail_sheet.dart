import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

/// Detail satu riwayat stok (stok awal, masuk, keluar, penyesuaian).
/// Dipakai di detail item dan di Riwayat Inventori.

Future<void> showInventoryMovementDetail(
  BuildContext context,
  Map<String, dynamic> row, {
  required String unit,
}) async {
  final unitText = unit.trim();
  final type = row['type']?.toString() ?? '';
  final title = switch (type) {
    'initial' => 'Stok Awal',
    'in' => 'Stok Masuk',
    'out' => 'Stok Keluar',
    _ => 'Penyesuaian Stok',
  };
  final created = DateTime.tryParse(
    row['created_at']?.toString() ?? '',
  )?.toLocal();
  final when = created == null
      ? '-'
      : DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(created);
  final qty = (row['quantity'] as num?)?.toDouble() ?? 0;
  final inputQty = (row['input_quantity'] as num?)?.toDouble() ?? 0;
  final inputUnit = row['input_unit']?.toString() ?? '';
  final purchase = (row['purchase_total'] as num?)?.toDouble() ?? 0;
  final unitCost = (row['unit_cost'] as num?)?.toDouble() ?? 0;
  final supplier = row['supplier']?.toString().trim() ?? '';
  final note = row['note']?.toString().trim() ?? '';
  final before = (row['stock_before'] as num?)?.toDouble();
  final after = (row['stock_after'] as num?)?.toDouble();
  final expenseId = row['expense_id']?.toString() ?? '';

  final lines = <(String, String)>[
    ('Jenis', title),
    ('Waktu', when),
    ('Oleh', _actorText(row)),
    ('Jumlah', '${_qtyText(qty)} $unitText'.trim()),
    if (inputQty > 0 && inputUnit.isNotEmpty)
      ('Jumlah input', '${_qtyText(inputQty)} $inputUnit'),
    if (purchase > 0) ('Total pembelian', _rupiahText(purchase)),
    if (unitCost > 0)
      (
        'Harga/satuan',
        '${_rupiahText(unitCost)}${unitText.isEmpty ? '' : ' / $unitText'}',
      ),
    if (supplier.isNotEmpty) ('Supplier', supplier),
    if (before != null && after != null)
      ('Stok', '${_qtyText(before)} → ${_qtyText(after)} $unitText'.trim()),
    if (note.isNotEmpty) ('Catatan', note),
    if (expenseId.isNotEmpty) ('No. Pengeluaran', expenseId),
  ];

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE1E6),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Detail $title',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
            const SizedBox(height: 12),
            for (final (label, value) in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 130,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppPalette.muted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w600,
                          color: AppPalette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

String _actorText(Map<String, dynamic> row) {
  final name = row['actor_name']?.toString().trim() ?? '';
  return name.isEmpty ? 'Sistem' : name;
}

String _rupiahText(double value) =>
    'Rp${NumberFormat.decimalPattern('id_ID').format(value.round())}';

String _qtyText(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(3)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
