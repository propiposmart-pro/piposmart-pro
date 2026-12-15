/// Satu bulan pada Analisa Omset (dari /finance/omset-growth).
class AnalisaOmsetItem {
  final String periode;
  final String label;
  final double totalOmset;
  final int totalTransaksi;
  final double growthNominal;
  final double growthPersen;

  const AnalisaOmsetItem({
    required this.periode,
    required this.label,
    required this.totalOmset,
    required this.totalTransaksi,
    required this.growthNominal,
    required this.growthPersen,
  });

  factory AnalisaOmsetItem.fromJson(Map<String, dynamic> json) {
    double d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    int i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return AnalisaOmsetItem(
      periode: json['periode']?.toString() ?? '',
      label: json['label']?.toString() ?? '-',
      totalOmset: d(json['total_omset']),
      totalTransaksi: i(json['total_transaksi']),
      growthNominal: d(json['growth_nominal']),
      growthPersen: d(json['growth_persen']),
    );
  }
}
