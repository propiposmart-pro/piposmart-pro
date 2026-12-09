class PendapatanFilter {
  final String? metodePembayaran;
  final String filterBerdasarkan;
  final int? bulan;
  final int? tahun;
  final DateTime? startDate;
  final DateTime? endDate;

  const PendapatanFilter({
    this.metodePembayaran,
    this.filterBerdasarkan = 'Bulanan',
    this.bulan,
    this.tahun,
    this.startDate,
    this.endDate,
  });

  static const Object _sentinel = Object();

  PendapatanFilter copyWith({
    Object? metodePembayaran = _sentinel,
    String? filterBerdasarkan,
    int? bulan,
    int? tahun,
    Object? startDate = _sentinel,
    Object? endDate = _sentinel,
  }) {
    return PendapatanFilter(
      metodePembayaran: metodePembayaran == _sentinel
          ? this.metodePembayaran
          : metodePembayaran as String?,
      filterBerdasarkan: filterBerdasarkan ?? this.filterBerdasarkan,
      bulan: bulan ?? this.bulan,
      tahun: tahun ?? this.tahun,
      startDate: startDate == _sentinel
          ? this.startDate
          : startDate as DateTime?,
      endDate: endDate == _sentinel ? this.endDate : endDate as DateTime?,
    );
  }
}
