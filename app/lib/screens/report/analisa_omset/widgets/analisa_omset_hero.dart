part of '../analisa_omset_screen.dart';

class _HeroCard extends StatelessWidget {
  final AnalisaOmsetItem item;
  final bool isLatest;
  final bool showGrowth;

  const _HeroCard({
    required this.item,
    required this.isLatest,
    this.showGrowth = true,
  });

  @override
  Widget build(BuildContext context) {
    final up = item.growthPersen > 0;
    final down = item.growthPersen < 0;
    final trendColor = up
        ? AppPalette.success
        : down
        ? AppPalette.danger
        : AppPalette.muted;
    final icon = up
        ? Icons.trending_up_rounded
        : down
        ? Icons.trending_down_rounded
        : Icons.trending_flat_rounded;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: AppPalette.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: AppPalette.heroShadow,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            // Watermark ikon grafik tetap, tidak berubah mengikuti tren.
            Positioned(
              right: -18,
              bottom: -22,
              child: Icon(
                Icons.bar_chart_rounded,
                size: 130,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: _heroContent(icon, trendColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroContent(IconData icon, Color trendColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                ),
              ),
            ),
            if (isLatest) const _Pill(text: 'Terbaru'),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          CurrencyFormatter.formatToRupiah(item.totalOmset),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 30,
            fontWeight: AppFont.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 18),
        if (showGrowth)
          Row(
            children: [
              Expanded(
                child: _GrowthMetric(
                  label: 'Pertumbuhan Persen (%)',
                  value: '${_signed(item.growthPersen)}%',
                  icon: icon,
                  color: trendColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GrowthMetric(
                  label: 'Pertumbuhan Nominal (Rp)',
                  value: _signedRupiah(item.growthNominal),
                  icon: icon,
                  color: trendColor,
                ),
              ),
            ],
          )
        else
          Text(
            '${item.totalTransaksi} transaksi',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: AppFont.w700,
        ),
      ),
    );
  }
}

/// Metrik pertumbuhan di hero: label kecil, nilai dengan panah tren.
class _GrowthMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _GrowthMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
