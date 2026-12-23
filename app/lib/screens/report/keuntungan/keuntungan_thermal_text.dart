import 'package:piposmart_pro/screens/report/keuntungan/widgets/keuntungan_receipt_sheet.dart';

/// Teks struk laporan keuntungan untuk printer thermal (lebar tetap sesuai kertas).
/// Teks struk laporan. Tiga baris pertama (judul, outlet, periode) adalah
/// header yang dicetak rata tengah oleh printer, karena diikuti baris '==='.
/// Judul bagian dipusatkan dengan spasi, sama seperti struk nota.
String keuntunganThermalText({
  required String outletName,
  required String periodLabel,
  required List<KeuntunganReceiptSection> sections,
  required int chars,
  int paperChars = 0,
}) {
  // Blok isi dipusatkan di lebar kertas fisik (paperChars), bukan hanya
  // di lebar kolom chars. Header dan garis tetap dipusatkan printer.
  final physical = paperChars > chars ? paperChars : chars;
  final pad = ' ' * ((physical - chars) ~/ 2);

  final line = '-' * chars;
  final buf = StringBuffer()
    ..writeln('LAPORAN KEUNTUNGAN')
    ..writeln(outletName)
    ..writeln(periodLabel)
    ..writeln('=' * chars);
  for (final section in sections) {
    buf.writeln();
    buf.writeln(fullWidth(centerText(section.title, physical), physical));
    buf.writeln('$pad$line');
    // Nilai satu bagian rata kanan dalam satu kolom yang sama.
    final valueWidth = section.rows.fold<int>(
      0,
      (w, r) => r.value.length > w ? r.value.length : w,
    );
    for (var i = 0; i < section.rows.length; i++) {
      final row = section.rows[i];
      // Baris total (bold) dipisahkan garis dari baris di atasnya.
      if (row.bold && i > 0) buf.writeln('$pad$line');
      final value = row.value.padLeft(valueWidth);
      for (final l in labelValueLines(row.label, value, chars)) {
        buf.writeln(fullWidth('$pad$l', physical));
      }
    }
    if (section.note != null) {
      for (final wrapped in wrapText(section.note!, chars)) {
        buf.writeln(fullWidth('$pad$wrapped', physical));
      }
    }
  }
  return buf.toString().trimRight();
}

/// Printer memusatkan setiap baris biasa, jadi baris dibuat tepat selebar
/// kertas supaya tidak ikut bergeser.
String fullWidth(String text, int width) =>
    text.length >= width ? text : text + ' ' * (width - text.length);

String centerText(String text, int width) {
  if (text.length >= width) return text;
  return ' ' * ((width - text.length) ~/ 2) + text;
}

/// Label kiri dan nilai kanan dalam satu baris. Kalau tidak muat, label
/// dicetak di baris sendiri dan nilai rata kanan di baris berikutnya
/// (label tidak dipotong).
List<String> labelValueLines(String label, String value, int width) {
  final gap = width - label.length - value.length;
  if (gap >= 1) return ['$label${' ' * gap}$value'];
  return [label, '${' ' * (width - value.length)}$value'];
}

List<String> wrapText(String text, int width) {
  final lines = <String>[];
  var current = '';
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    if (current.isEmpty) {
      current = word;
    } else if (current.length + 1 + word.length <= width) {
      current = '$current $word';
    } else {
      lines.add(current);
      current = word;
    }
  }
  if (current.isNotEmpty) lines.add(current);
  return lines;
}
