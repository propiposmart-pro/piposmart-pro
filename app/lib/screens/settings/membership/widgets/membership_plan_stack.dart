part of '../membership_screen.dart';

/// Pilihan durasi di dalam halaman paket.
class _DurationChoice {
  final int months;
  final int bonusMonths;
  final String? price;
  final String? perMonth;
  final int savingPercent;

  /// Harga coret, sudah diformat.
  final String? compare;
  final String badge;

  const _DurationChoice({
    required this.months,
    required this.bonusMonths,
    this.price,
    this.perMonth,
    this.savingPercent = 0,
    this.compare,
    this.badge = '',
  });
}

const Color _kInk = Color(0xFF17181C);
const Color _kMuted = Color(0xFF6B6F76);
const Color _kGreen = Color(0xFF16A34A);

/// Warna utama per tingkat paket, bernuansa logam: Basic perunggu,
/// Business perak, Pro emas.
Color _toneAccent(int tone) => switch (tone % 3) {
  0 => const Color(0xFF9C5428),
  1 => const Color(0xFF7A766A),
  _ => const Color(0xFFA27411),
};

/// Bayangan tipis supaya teks putih tetap terbaca di atas kilap logam.
const List<Shadow> _kTextShadow = [
  Shadow(color: Color(0x59000000), blurRadius: 6, offset: Offset(0, 1)),
];

/// Teks di atas warna aksen selalu putih.
Color _onAccent(int tone) => Colors.white;

/// Gradasi logam kartu & tab paket: gelap di tepi, kilap di tengah.
LinearGradient _toneGradient(int tone) {
  final colors = switch (tone % 3) {
    // Perunggu
    0 => const [
      Color(0xFF94502A),
      Color(0xFFB8733F),
      Color(0xFFD99A68),
      Color(0xFFBC7A47),
      Color(0xFF8E4B26),
    ],
    // Perak
    1 => const [
      Color(0xFF7F7B6F),
      Color(0xFF9F9B8E),
      Color(0xFFCBC8BC),
      Color(0xFFA6A295),
      Color(0xFF79756A),
    ],
    // Emas
    _ => const [
      Color(0xFFA27411),
      Color(0xFFC99A22),
      Color(0xFFEBC64F),
      Color(0xFFD0A12C),
      Color(0xFF9A6D0E),
    ],
  };
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
    stops: const [0.0, 0.4, 0.66, 0.84, 1.0],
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
/// Tab paket dengan indikator yang bergeser ke tab terpilih.
class _PlanTabs extends StatelessWidget {
  final List<SubscriptionPlan> plans;
  final int selectedIndex;
  final String? currentCode;
  final ValueChanged<int> onTap;

  /// Warna tiap tab mengikuti tingkat paket, bukan posisinya.
  final int Function(SubscriptionPlan plan) toneOf;

  const _PlanTabs({
    required this.plans,
    required this.selectedIndex,
    required this.onTap,
    required this.toneOf,
    this.currentCode,
  });

  static const _duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final n = plans.length;
    final sel = selectedIndex.clamp(0, n - 1);
    final selTone = toneOf(plans[sel]);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kLine),
      ),
      child: Stack(
        children: [
          // Indikator: bergeser (slide) sambil berganti warna paket.
          Positioned.fill(
            child: AnimatedAlign(
              duration: _duration,
              curve: Curves.easeOutCubic,
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * sel / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: AnimatedContainer(
                  duration: _duration,
                  decoration: BoxDecoration(
                    gradient: _toneGradient(selTone),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: _toneAccent(selTone).withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: const CustomPaint(painter: _ShinePainter()),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: _duration,
                            style: TextStyle(
                              fontSize: 13,
                              letterSpacing: 0.4,
                              fontWeight: AppFont.w800,
                              color: i == sel ? _onAccent(selTone) : _kMuted,
                            ),
                            child: Text(plans[i].nama.toUpperCase()),
                          ),
                          if (plans[i].code == currentCode) ...[
                            const SizedBox(width: 6),
                            AnimatedContainer(
                              duration: _duration,
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i == sel ? Colors.white : _kGreen,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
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
  final String? pricePrefix;
  final int months;
  final int bonusMonths;
  final int optionCount;

  const _PlanHeroCard({
    required this.plan,
    required this.tone,
    required this.isCurrent,
    required this.priceLabel,
    required this.months,
    required this.bonusMonths,
    required this.optionCount,
    this.pricePrefix,
  });

  @override
  Widget build(BuildContext context) {
    final fg = _onAccent(tone);
    final muted = fg.withValues(alpha: 0.92);
    final pegawai = plan.maxPegawai == 0
        ? 'Karyawan tanpa batas'
        : 'Hingga ${plan.maxPegawai} karyawan';
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              gradient: _toneGradient(tone),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, color: fg, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        plan.nama.toUpperCase(),
                        style: TextStyle(
                          fontSize: 17,
                          letterSpacing: 0.8,
                          fontWeight: AppFont.w800,
                          color: fg,
                          shadows: _kTextShadow,
                        ),
                      ),
                    ),
                    if (isCurrent)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Paket kamu',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: AppFont.w800,
                            color: fg,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${pegawai.toUpperCase()}  ·  $optionCount PILIHAN DURASI',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.9,
                    fontWeight: AppFont.w700,
                    color: muted,
                    shadows: _kTextShadow,
                  ),
                ),
                const SizedBox(height: 14),
                if (pricePrefix != null && priceLabel != null)
                  Text(
                    pricePrefix!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: muted,
                      shadows: _kTextShadow,
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      priceLabel ?? 'Harga belum tersedia',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: AppFont.w800,
                        color: fg,
                        shadows: _kTextShadow,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '/ $months bln${bonusMonths > 0 ? ' +$bonusMonths bonus' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: muted,
                          shadows: _kTextShadow,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _ShinePainter())),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _TrendLinePainter()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kilap logam minimalis: satu pita cahaya miring yang lembut dan garis
/// terang tipis di tepi atas, tanpa mengganggu teks.
class _ShinePainter extends CustomPainter {
  const _ShinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final band = Path()
      ..moveTo(w * 0.30, 0)
      ..lineTo(w * 0.46, 0)
      ..lineTo(w * 0.30, h)
      ..lineTo(w * 0.14, h)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(w * 0.14, 0, w * 0.32, h)),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 1.2),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Garis tren samar di kanan bawah kartu paket.
class _TrendLinePainter extends CustomPainter {
  const _TrendLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * 0.52, h * 0.92)
      ..lineTo(w * 0.66, h * 0.72)
      ..lineTo(w * 0.76, h * 0.84)
      ..lineTo(w * 0.9, h * 0.56)
      ..lineTo(w * 1.02, h * 0.66);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pilihan durasi sebagai daftar: total bulan, harga per bulan, dan hemat.
class _DurationList extends StatelessWidget {
  final List<_DurationChoice> choices;
  final int months;
  final int tone;
  final ValueChanged<int> onPick;

  const _DurationList({
    required this.choices,
    required this.months,
    required this.tone,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in choices)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(c)),
      ],
    );
  }

  Widget _tile(_DurationChoice c) {
    final on = c.months == months;
    final accent = _toneAccent(tone);
    final badge = switch (c.badge) {
      PlanProduct.badgeRecommended => ('REKOMENDASI', accent),
      PlanProduct.badgeBestSeller => ('TERLARIS', const Color(0xFFD97706)),
      _ => null,
    };
    final tile = Material(
      color: on ? accent.withValues(alpha: 0.06) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onPick(c.months),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on ? accent : _kLine,
              width: on ? 1.8 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                on
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: on ? accent : const Color(0xFFB8BDC5),
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Satu baris: di layar sempit diperkecil, tidak turun.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Bonus ikut di judul ("12 + 1 bulan") supaya tidak
                          // butuh chip terpisah yang memakan lebar.
                          Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: AppFont.w800,
                                color: _kInk,
                              ),
                              children: [
                                TextSpan(text: '${c.months}'),
                                if (c.bonusMonths > 0)
                                  TextSpan(
                                    text: ' + ${c.bonusMonths}',
                                    style: const TextStyle(color: _kGreen),
                                  ),
                                const TextSpan(text: ' bulan'),
                              ],
                            ),
                          ),
                          if (c.savingPercent > 0) ...[
                            const SizedBox(width: 6),
                            _pill('Hemat ${c.savingPercent}%', accent),
                          ],
                        ],
                      ),
                    ),
                    if (c.perMonth != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${c.perMonth} / bulan',
                        style: const TextStyle(fontSize: 12, color: _kMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (c.compare != null)
                    Text(
                      c.compare!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _kMuted,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    c.price ?? 'Belum tersedia',
                    style: TextStyle(
                      fontSize: c.price == null ? 12 : 15,
                      fontWeight: c.price == null ? AppFont.w600 : AppFont.w800,
                      color: c.price == null ? _kMuted : _kInk,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (badge == null) return tile;
    // Label menempel di tepi atas kartu.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(padding: const EdgeInsets.only(top: 8), child: tile),
        Positioned(
          left: 46,
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badge.$2,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge.$1,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 0.4,
                fontWeight: AppFont.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, fontWeight: AppFont.w800, color: color),
    ),
  );
}

/// Daftar fitur paket dalam kartu putih: centang untuk yang termasuk, gembok untuk yang belum.
/// Kartu "Benefit" yang bisa dilipat. Terlipat: dua benefit pertama dan
/// tautan "Lihat Detail". Terbuka langsung bila datang dari fitur terkunci.
class _FeatureList extends StatefulWidget {
  final SubscriptionPlan plan;
  final int tone;
  final List<String> allFeatures;
  final String? highlight;

  const _FeatureList({
    super.key,
    required this.plan,
    required this.tone,
    required this.allFeatures,
    required this.highlight,
  });

  @override
  State<_FeatureList> createState() => _FeatureListState();
}

class _FeatureListState extends State<_FeatureList> {
  late bool _open = widget.highlight != null;

  static const _collapsedCount = 2;
  static const _red = Color(0xFFDC2626);

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final included = plan.features.toSet();
    final accent = _toneAccent(widget.tone);
    final pegawai = plan.maxPegawai == 0
        ? 'Karyawan tanpa batas'
        : 'Hingga ${plan.maxPegawai} karyawan';
    // Yang termasuk paket di atas, yang belum di bawah.
    final rows = [
      (pegawai, true, false),
      for (final b in coreBenefits) (b, true, false),
      for (final f in widget.allFeatures.where(included.contains))
        (featureLabels[f] ?? f, true, f == widget.highlight),
      for (final f in widget.allFeatures.where((f) => !included.contains(f)))
        (featureLabels[f] ?? f, false, f == widget.highlight),
    ];
    final visible = _open ? rows : rows.take(_collapsedCount).toList();
    final includedCount = rows.where((r) => r.$2).length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: accent.withValues(alpha: 0.06),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
            child: InkWell(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(19),
              ),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.workspace_premium_rounded,
                        size: 22,
                        color: _onAccent(widget.tone),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Benefit ${plan.nama}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: AppFont.w800,
                              color: _kInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$includedCount dari ${rows.length} fitur termasuk',
                            style: const TextStyle(
                              fontSize: 12,
                              color: _kMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                for (final r in visible)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 5, 14, 5),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: r.$2
                                ? _kGreen.withValues(alpha: 0.12)
                                : _red.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            r.$2 ? Icons.check_rounded : Icons.close_rounded,
                            size: 14,
                            color: r.$2 ? _kGreen : _red,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            r.$1,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.3,
                              fontWeight: r.$3
                                  ? AppFont.w800
                                  : (r.$2 ? AppFont.w600 : AppFont.w500),
                              color: r.$2 ? _kInk : const Color(0xFF9AA0A8),
                              decoration: r.$2
                                  ? null
                                  : TextDecoration.lineThrough,
                              decorationColor: const Color(0xFFC4C8CE),
                            ),
                          ),
                        ),
                        if (r.$3)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Dicari',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: AppFont.w800,
                                color: _onAccent(widget.tone),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (!_open && rows.length > _collapsedCount)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: Material(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _open = true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Lihat ${rows.length - _collapsedCount} benefit lainnya',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w800,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.expand_more_rounded,
                          size: 18,
                          color: accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 12),
        ],
      ),
    );
  }
}
