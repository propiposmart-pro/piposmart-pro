/// Nomor referensi pendek untuk ditampilkan, mis. "#0001" dari
/// kode "PG.12.001.2026120001". Kode asli tetap dipakai di sistem.
String shortExpenseRef(String id) {
  final digits = id.length > 4 ? id.substring(id.length - 4) : id;
  if (int.tryParse(digits) == null) return id;
  return '#${digits.padLeft(4, '0')}';
}
