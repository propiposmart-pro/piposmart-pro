part of '../transaksi_per_layanan_screen.dart';

// Warna & bayangan bersama untuk bagian UI Transaksi Per Layanan.
const Color _kBg = Color(0xFFF6F7FB);
const Color _kGreen = Color(0xFF16A34A);
const List<BoxShadow> _shadow = [
  BoxShadow(color: Color(0x0F1B2A4A), blurRadius: 18, offset: Offset(0, 6)),
];
BoxDecoration get _card => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(22),
  boxShadow: _shadow,
);

extension _LayananUi on _TransaksiPerLayananScreenState {
  Widget _iconChip(IconData icon, {Color color = AppPalette.primary}) =>
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 16, color: color),
      );

  Widget _sectionHeader(IconData icon, String title) => Row(
    children: [
      _iconChip(icon),
      const SizedBox(width: 10),
      Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: AppFont.w800,
          color: AppPalette.ink,
        ),
      ),
    ],
  );

  // ---------------------------------------------------------- service row
  Widget _serviceCard(TransaksiLayananItem item, int rank, double share) {
    final isTop = rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isTop ? AppPalette.primary : AppPalette.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w800,
                    color: isTop ? Colors.white : AppPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.namaLayanan,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                    if (item.subLabel.isNotEmpty)
                      Text(
                        item.subLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppPalette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Pendapatan',
                    style: TextStyle(fontSize: 10, color: AppPalette.muted),
                  ),
                  Text(
                    ReportExportBuilder.formatRupiah(item.totalHarga),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: AppFont.w800,
                      color: AppPalette.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Dari total pendapatan',
                  style: TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ),
              Text(
                '${(share * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFont.w800,
                  color: AppPalette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: const Color(0xFFF1F2F6),
              valueColor: const AlwaysStoppedAnimation(AppPalette.primary),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _kBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _miniStat('Jumlah pesanan', '${item.totalPesanan}'),
                ),
                _miniDivider(),
                Expanded(
                  child: _miniStat('Total barang', item.totalQty, end: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, {bool end = false}) {
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppPalette.muted),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: end ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniDivider() => Container(
    width: 1,
    height: 28,
    margin: const EdgeInsets.symmetric(horizontal: 10),
    color: const Color(0xFFE5E7EB),
  );

  Widget _insightCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline_rounded,
            size: 18,
            color: AppPalette.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppPalette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shareCard(List<TransaksiLayananItem> items, double total) {
    const palette = [
      AppPalette.primary,
      Color(0xFF7F1D1D),
      Color(0xFFF08A9B),
      Color(0xFF6B7280),
      Color(0xFFD1D5DB),
      Color(0xFF9CA3AF),
    ];
    final parts = <MapEntry<String, double>>[
      for (final e in items.take(5)) MapEntry(e.namaLayanan, e.totalHarga),
    ];
    final rest = items.skip(5).fold<double>(0, (s, e) => s + e.totalHarga);
    if (rest > 0) parts.add(MapEntry('Lainnya', rest));

    final sections = [
      for (var i = 0; i < parts.length; i++)
        PieChartSectionData(
          value: parts[i].value <= 0 ? 0.0001 : parts[i].value,
          color: palette[i],
          radius: 16,
          showTitle: false,
        ),
    ];

    return Row(
      children: [
        SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 38,
                  sections: sections,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${items.length}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const Text(
                    'layanan',
                    style: TextStyle(fontSize: 10.5, color: AppPalette.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < parts.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette[i],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          parts[i].key,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppPalette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        total > 0
                            ? '${(parts[i].value / total * 100).toStringAsFixed(0)}%'
                            : '0%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: AppFont.w800,
                          color: AppPalette.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _analysisCard(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _shareCard(items, header.totalHarga),
          const Divider(height: 24, color: Color(0xFFF1F2F6)),
          _quickMetrics(items, header),
        ],
      ),
    );
  }

  Widget _metricRow(IconData icon, Color color, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          _iconChip(icon, color: color),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppPalette.muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w800,
                  color: AppPalette.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickMetrics(
    List<TransaksiLayananItem> items,
    TransaksiPerLayananHeader header,
  ) {
    final avg = header.totalPesanan > 0
        ? header.totalHarga / header.totalPesanan
        : 0.0;
    final topOrder = items.reduce(
      (a, b) => a.totalPesanan >= b.totalPesanan ? a : b,
    );
    final topRevenue = items.first;
    final share = header.totalHarga > 0
        ? topRevenue.totalHarga / header.totalHarga * 100
        : 0.0;

    return Column(
      children: [
        _metricRow(
          Icons.payments_rounded,
          AppPalette.primary,
          'Rata-rata per pesanan',
          ReportExportBuilder.formatRupiah(avg),
        ),
        const Divider(height: 1, color: Color(0xFFF1F2F6)),
        _metricRow(
          Icons.local_fire_department_rounded,
          AppPalette.primary,
          'Paling sering dipesan',
          '${topOrder.namaLayanan} (${topOrder.totalPesanan})',
        ),
        const Divider(height: 1, color: Color(0xFFF1F2F6)),
        _metricRow(
          Icons.workspace_premium_rounded,
          _kGreen,
          'Kontributor utama',
          '${topRevenue.namaLayanan} · ${share.toStringAsFixed(0)}%',
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ReportErrorView(message: message, onRetry: onRetry);
  }
}

class _DateTile extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateTile({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Pilih tanggal'
        : DateFormat('d MMMM yyyy', 'id_ID').format(value!);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF8),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF0E3DD)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: AppPalette.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: AppFont.w700,
                      color: Color(0xFF8A7D77),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                      color: Color(0xFF221816),
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Color(0xFF9E908B),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
