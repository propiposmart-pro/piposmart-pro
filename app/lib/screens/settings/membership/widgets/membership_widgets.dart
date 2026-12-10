part of '../membership_screen.dart';

const Color _kRed = Color(0xFFC91C39);
const Color _kRedDeep = Color(0xFF9F1239);
const Color _kRedSoft = Color(0xFFFDF0F2);
const Color _kLine = Color(0xFFEEF0F3);

IconData _planIcon(String code) {
  switch (code) {
    case 'BUSINESS':
      return Icons.rocket_launch_rounded;
    case 'PRO':
      return Icons.auto_awesome_rounded;
    default:
      return Icons.spa_rounded;
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w800,
          color: AppPalette.muted,
        ),
      ),
    );
  }
}

String? _perMonthText(StoreProduct s, int total) {
  if (total <= 1) return null;
  final idr = s.currencyCode == 'IDR';
  final fmt = NumberFormat.simpleCurrency(
    locale: idr ? 'id_ID' : 'en_US',
    name: s.currencyCode,
    decimalDigits: idr ? 0 : 2,
  );
  return '${fmt.format(s.price / total)} / bulan';
}

class _PlanSwitcher extends StatelessWidget {
  final List<SubscriptionPlan> plans;
  final String? selectedCode;
  final ValueChanged<SubscriptionPlan> onPick;

  const _PlanSwitcher({
    required this.plans,
    required this.selectedCode,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: plans.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final p = plans[i];
          final active = p.code == selectedCode;
          return GestureDetector(
            onTap: () => onPick(p),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? _kRed : Colors.white,
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: active ? _kRed : _kLine),
              ),
              child: Text(
                p.nama,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : AppPalette.ink,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Warna header per paket: Basic coklat, Business teal, Pro emas.
List<Color> _heroColors(String code) {
  switch (code) {
    case 'BUSINESS':
      return const [Color(0xFF0F766E), Color(0xFF14B8A6)];
    case 'PRO':
      return const [Color(0xFFB45309), Color(0xFFD97706)];
    default:
      return const [Color(0xFF7C2D12), Color(0xFF9A3412)];
  }
}

class _PlanHero extends StatelessWidget {
  final SubscriptionPlan plan;
  final bool isCurrent;

  const _PlanHero({required this.plan, required this.isCurrent});

  Widget _stat(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _heroColors(plan.code);
    final maxBonus = plan.products.fold<int>(
      0,
      (m, p) => p.bonusMonths > m ? p.bonusMonths : m,
    );
    final pegawai = plan.maxPegawai == 0 ? '∞' : '${plan.maxPegawai}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(_planIcon(plan.code), size: 22, color: Colors.white),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _pill('MEMBERSHIP PIPOSMART'),
                  if (isCurrent) ...[const SizedBox(width: 6), _pill('AKTIF')],
                ],
              ),
              const SizedBox(height: 14),
              Text(
                plan.nama,
                style: const TextStyle(
                  fontSize: 34,
                  height: 1.0,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 18),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _stat(pegawai, 'Pegawai'),
                    const SizedBox(width: 8),
                    _stat('${plan.features.length}', 'Fitur'),
                    const SizedBox(width: 8),
                    _stat(maxBonus > 0 ? '+$maxBonus' : '-', 'Bonus'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _deco(double size, double alpha) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: Colors.white.withValues(alpha: alpha),
  ),
);

class _FeatureCard extends StatelessWidget {
  final SubscriptionPlan plan;
  final SubscriptionPlan? previous;
  final List<SubscriptionPlan> plans;
  final List<String> allFeatures;
  final String? highlight;

  const _FeatureCard({
    required this.plan,
    required this.previous,
    required this.plans,
    required this.allFeatures,
    required this.highlight,
  });

  Widget _on(String f, Color accent) {
    final prev = previous;
    final isNew = prev != null && !prev.features.contains(f);
    final emph = highlight == f;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _featureIcons[f] ?? Icons.check_rounded,
              size: 17,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              featureLabels[f] ?? f,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: emph ? FontWeight.w800 : FontWeight.w700,
                color: AppPalette.ink,
              ),
            ),
          ),
          if (isNew)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Baru',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            )
          else
            Icon(Icons.check_circle_rounded, size: 18, color: accent),
        ],
      ),
    );
  }

  Widget _locked(String f) {
    final lock =
        plans.where((p) => p.features.contains(f)).firstOrNull?.nama ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.lock_rounded,
              size: 15,
              color: AppPalette.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              featureLabels[f] ?? f,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppPalette.muted,
              ),
            ),
          ),
          if (lock.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Paket $lock',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = _heroColors(plan.code).first;
    final locked = allFeatures
        .where((f) => !plan.features.contains(f))
        .toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kLine),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Yang kamu dapat di ${plan.nama}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${plan.features.length} fitur',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final f in plan.features) _on(f, accent),
          if (locked.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 4),
              child: Text(
                'TERKUNCI · BUTUH PAKET LEBIH TINGGI',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w800,
                  color: AppPalette.muted,
                ),
              ),
            ),
            for (final f in locked) _locked(f),
          ],
        ],
      ),
    );
  }
}

class _DurationOption extends StatelessWidget {
  final int months;
  final int bonusMonths;
  final StoreProduct? store;
  final bool selected;
  final bool best;
  final Color accent;
  final VoidCallback onTap;

  const _DurationOption({
    required this.months,
    required this.bonusMonths,
    required this.store,
    required this.selected,
    required this.best,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final total = months + bonusMonths;
    final s = store;
    final perMonth = s == null ? null : _perMonthText(s, total);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? accent : _kLine, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? accent.withValues(alpha: 0.30)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: selected ? 18 : 8,
              offset: Offset(0, selected ? 8 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? Colors.white : Colors.transparent,
                      border: Border.all(
                        color: selected
                            ? Colors.white
                            : const Color(0xFFCBD2DC),
                        width: 1.6,
                      ),
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded, size: 16, color: accent)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                bonusMonths > 0
                                    ? '$months + $bonusMonths bulan'
                                    : '$months bulan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: selected
                                      ? Colors.white
                                      : AppPalette.ink,
                                ),
                              ),
                            ),
                            if (best) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.22)
                                      : const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Paling hemat',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          perMonth != null
                              ? '$total bulan · sekitar $perMonth'
                              : 'Total $total bulan',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: selected
                                ? Colors.white.withValues(alpha: 0.85)
                                : AppPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    s?.priceString ?? 'Belum tersedia',
                    style: TextStyle(
                      fontSize: s != null ? 16 : 11.5,
                      fontWeight: FontWeight.w900,
                      color: selected
                          ? Colors.white
                          : (s != null ? AppPalette.ink : AppPalette.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Shimmer extends StatefulWidget {
  final Widget child;
  const _Shimmer({required this.child});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(
        begin: 0.45,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

class _Bone extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const _Bone({this.width, required this.height, this.radius = 6});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6E9EE),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _PaywallSkeleton extends StatelessWidget {
  const _PaywallSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget tile() => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kLine),
      ),
      child: const Row(
        children: [
          _Bone(width: 42, height: 42, radius: 13),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bone(width: 90, height: 16),
                SizedBox(height: 8),
                _Bone(width: 140, height: 10),
              ],
            ),
          ),
          _Bone(width: 64, height: 14),
        ],
      ),
    );

    return _Shimmer(
      child: Column(
        children: [
          const _Bone(height: 176, radius: 24),
          const SizedBox(height: 16),
          const _Bone(height: 42, radius: 21),
          const SizedBox(height: 16),
          tile(),
          tile(),
          tile(),
        ],
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 16, color: AppPalette.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          item(
            Icons.event_repeat_rounded,
            'Tidak diperpanjang otomatis. Beli paket yang sama untuk menambah masa aktif.',
          ),
          const SizedBox(height: 8),
          item(
            Icons.verified_user_outlined,
            'Pembayaran aman lewat Google Play / App Store. Berlaku per outlet.',
          ),
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  final List<SubscriptionPurchaseRecord> history;
  final DateFormat dateFmt;
  final String Function(String code) planName;

  const _HistorySection({
    required this.history,
    required this.dateFmt,
    required this.planName,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kLine),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          title: Text(
            'Riwayat pembelian (${history.length})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppPalette.ink,
            ),
          ),
          children: history
              .map(
                (h) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long_rounded, color: _kRed),
                  title: Text(
                    '${planName(h.planCode)} • ${h.durationMonths} bulan',
                  ),
                  subtitle: Text(
                    '${h.periodStart == null ? '-' : dateFmt.format(h.periodStart!)}'
                    ' – ${h.periodEnd == null ? '-' : dateFmt.format(h.periodEnd!)}',
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  final String? priceLabel;
  final int months;
  final int bonusMonths;
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final Color accent;

  const _CheckoutBar({
    required this.priceLabel,
    required this.months,
    this.bonusMonths = 0,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.accent = _kRed,
  });

  @override
  Widget build(BuildContext context) {
    final total = months + bonusMonths;
    final enabled = onPressed != null && !busy;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF111827).withValues(alpha: 0.25),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$total bulan${bonusMonths > 0 ? ' · +$bonusMonths bonus' : ''}',
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              priceLabel ?? 'Harga belum tersedia',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: enabled ? accent : const Color(0xFF374151),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: enabled ? onPressed : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: busy
                      ? const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: enabled
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String text;
  const _InfoBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kRedSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: AppPalette.ink),
      ),
    );
  }
}
