import 'package:intl/intl.dart';
import 'package:piposmart_pro/data/models/transaction_model.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';

/// Isi label cucian: no transaksi, nama customer, status pembayaran,
/// tanggal pengambilan, dan harga. Penataan (judul, huruf tebal, rata kiri)
/// dilakukan di PermissionProvider.printLabel.
class LabelTextBuilder {
  LabelTextBuilder._();

  static const String title = 'LABEL CUCIAN';

  /// Label yang dicetak dengan nilai besar dan tebal.
  static const String bigFieldKey = 'Harga Cucian';

  static const List<String> _hari = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static List<MapEntry<String, String>> fields(TransactionModel trx) {
    final pickup = trx.estimateAt != null
        ? _formatPickup(trx.estimateAt!)
        : '-';
    final services = trx.items
        .map((item) => item.serviceName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    return [
      MapEntry('No Transaksi', trx.id ?? '-'),
      MapEntry('Nama Customer', trx.customer?.name ?? '-'),
      MapEntry('Layanan', services.isEmpty ? '-' : services.join(', ')),
      MapEntry('Status Pembayaran', trx.paymentStatus),
      MapEntry('Tanggal Pengambilan', pickup),
      MapEntry(bigFieldKey, CurrencyFormatter.formatToRupiah(trx.totalPrice)),
    ];
  }

  static String _formatPickup(DateTime date) {
    final local = date.toLocal();
    final day = _hari[local.weekday - 1];
    return '$day, ${DateFormat('dd/MM/yyyy HH:mm').format(local)}';
  }

  /// Memecah teks per kata agar muat dalam [width] karakter.
  static List<String> wrap(String text, int width) {
    final out = <String>[];
    var current = '';
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      if (current.isEmpty) {
        current = word;
      } else if (current.length + 1 + word.length <= width) {
        current = '$current $word';
      } else {
        out.add(current);
        current = word;
      }
    }
    if (current.isNotEmpty) out.add(current);
    return out.isEmpty ? ['-'] : out;
  }
}
