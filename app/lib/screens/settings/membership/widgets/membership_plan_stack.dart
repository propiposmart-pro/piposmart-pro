part of '../membership_screen.dart';

/// Pilihan durasi di dalam halaman paket.
class _DurationChoice {
  final int months;
  final int bonusMonths;
  final String? price;

  const _DurationChoice({
    required this.months,
    required this.bonusMonths,
    this.price,
  });
}

const Color _kInk = Color(0xFF17181C);
const Color _kMuted = Color(0xFF6B6F76);
const Color _kGreen = Color(0xFF16A34A);

/// Warna utama per urutan paket: Basic oranye, Business kuning, Pro merah.
Color _toneAccent(int tone) => switch (tone % 3) {
  0 => const Color(0xFFE8801F),
  1 => const Color(0xFFF5C518),
  _ => const Color(0xFFD7263D),
};

/// Teks di atas warna aksen: gelap untuk emas, putih untuk yang lain.
Color _onAccent(int tone) => tone % 3 == 1 ? _kInk : Colors.white;

/// Gradasi kartu paket.
LinearGradient _toneGradient(int tone) {
  final colors = switch (tone % 3) {
    0 => const [Color(0xFFF59E3B), Color(0xFFD9641A)],
    1 => const [Color(0xFFFFD84D), Color(0xFFE0A800)],
    _ => const [Color(0xFFE8464F), Color(0xFFB3202A)],
  };
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  );
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: AppFont.w800,
        color: _kInk,
      ),
    );
  }
}

/// Tab paket: Basic | Business | Pro. Paket yang dipilih berwarna aksennya.
class _PlanTabs extends StatelessWidget {
  final List<SubscriptionPlan> plans;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _PlanTabs({
    required this.plans,
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kLine),
      ),
      child: Row(
        children: [
          for (var i = 0; i < plans.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selectedIndex
                        ? _toneAccent(i)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    plans[i].nama.toUpperCase(),
                    style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 0.4,
                      fontWeight: AppFont.w800,
                      color: i == selectedIndex
                          ? _onAccent(i)
                          : _kMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kartu besar untuk paket yang dipilih: nama, deskripsi, ringkasan, dan harga.
class _PlanHeroCard extends StatelessWidget {
  final SubscriptionPlan plan;
  final int tone;
  final bool isCurrent;
  final String? priceLabel;
  final int months;
  final int bonusMonths;
  final int featureCount;
  final int durationCount;
  final String? promoLabel;
  final String? originalPrice;

  const _PlanHeroCard({
    this.promoLabel,
    this.originalPrice,
    required this.plan,
    required this.tone,
    required this.isCurrent,
    required this.priceLabel,
    required this.months,
    required this.bonusMonths,
    required this.featureCount,
    required this.durationCount,
  });

  @override
  Widget build(BuildContext context) {
    final fg = _onAccent(tone);
    final muted = fg.withValues(alpha: 0.85);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Positioned(right: -44, top: -44, child: _decorCircle(170)),
          Positioned(right: 26, bottom: -58, child: _decorCircle(120)),
          Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        gradient: _toneGradient(tone),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _toneAccent(tone).withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: fg.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  color: fg,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  plan.nama,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: AppFont.w800,
                    color: fg,
                  ),
                ),
              ),
              if (isCurrent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: fg.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Aktif',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                      color: fg,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (promoLabel != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                promoLabel!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: AppFont.w800,
                  letterSpacing: 0.4,
                  color: fg,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              Text(
                priceLabel ?? 'Harga belum tersedia',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: AppFont.w800,
                  color: fg,
                ),
              ),
              if (originalPrice != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    originalPrice!,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: AppFont.w600,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: muted,
                      color: muted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '$months bulan${bonusMonths > 0 ? '  +$bonusMonths bulan bonus' : ''}',
            style: TextStyle(fontSize: 13, color: muted),
          ),
        ],
      ),
    ),
        ],
      ),
    );
  }
}

/// Lingkaran dekoratif samar di latar kartu paket.
Widget _decorCircle(double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: Colors.white.withValues(alpha: 0.14),
  ),
);

/// Pilihan durasi dalam kotak-kotak berukuran sama, tiga per baris.
class _DurationGrid extends StatelessWidget {
  final List<_DurationChoice> durations;
  final int months;
  final int tone;
  final ValueChanged<int> onPick;

  const _DurationGrid({
    required this.durations,
    required this.months,
    required this.tone,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 0.78,
      children: [for (final d in durations) _tile(d)],
    );
  }

  Widget _tile(_DurationChoice d) {
    final on = d.months == months;
    final accent = _toneAccent(tone);
    final fg = on ? _onAccent(tone) : _kInk;
    return GestureDetector(
      onTap: () => onPick(d.months),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: on ? accent : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? accent : _kLine, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${d.months}',
              style: TextStyle(
                fontSize: 22,
                height: 1.1,
                fontWeight: AppFont.w800,
                color: fg,
              ),
            ),
            Text(
              'bulan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFont.w600,
                color: fg.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              d.price ?? '-',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: AppFont.w700,
                color: fg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              d.bonusMonths > 0 ? '+${d.bonusMonths} bonus' : ' ',
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: AppFont.w800,
                color: on ? fg : _kGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daftar fitur paket dalam kartu putih: centang untuk yang termasuk, gembok untuk yang belum.
class _FeatureList extends StatelessWidget {
  final SubscriptionPlan plan;
  final int tone;
  final List<String> allFeatures;
  final String? highlight;

  const _FeatureList({
    required this.plan,
    required this.tone,
    required this.allFeatures,
    required this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final included = plan.features.toSet();
    final accent = _toneAccent(tone);
    final pegawai = plan.maxPegawai == 0
        ? 'Pegawai tanpa batas'
        : 'Hingga ${plan.maxPegawai} pegawai';
    final rows = [
      (pegawai, true, false),
      for (final f in allFeatures)
        (featureLabels[f] ?? f, included.contains(f), f == highlight),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kLine),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 52, color: _kLine),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 13,
              ),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: rows[i].$2
                          ? accent
                          : const Color(0xFFF1F2F4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      rows[i].$2
                          ? Icons.check_rounded
                          : Icons.lock_outline_rounded,
                      size: 15,
                      color: rows[i].$2
                          ? _onAccent(tone)
                          : const Color(0xFF9AA0A8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: rows[i].$3
                            ? AppFont.w800
                            : AppFont.w600,
                        color: rows[i].$2 ? _kInk : const Color(0xFF9AA0A8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
