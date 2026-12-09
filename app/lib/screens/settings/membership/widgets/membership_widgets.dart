part of '../membership_screen.dart';

class _HeroCard extends StatelessWidget {
  final String outletName;
  final OutletAccess? access;
  final DateFormat dateFmt;
  final String? feature;
  final String? unlockPlanName;

  const _HeroCard({
    required this.outletName,
    required this.access,
    required this.dateFmt,
    required this.feature,
    required this.unlockPlanName,
  });

  @override
  Widget build(BuildContext context) {
    final a = access;
    final f = feature;
    final expired = a?.isExpired == true;

    final IconData icon;
    final String eyebrow;
    final String title;
    final String subtitle;
    if (f != null) {
      icon = _featureIcons[f] ?? Icons.lock_open_rounded;
      eyebrow = 'FITUR TERKUNCI';
      title = f == membershipFeaturePegawai
          ? 'Tambah kuota pegawai'
          : 'Buka ${featureLabels[f] ?? 'fitur ini'}';
      subtitle = unlockPlanName == null
          ? 'Fitur ini tersedia di paket yang lebih tinggi.'
          : 'Tersedia mulai paket $unlockPlanName. Aktif langsung setelah pembayaran.';
    } else if (expired) {
      icon = Icons.lock_clock_rounded;
      eyebrow = 'MASA AKTIF HABIS';
      title = 'Lanjutkan operasional outlet';
      subtitle = 'Transaksi baru dan fitur paket terkunci. Data tetap aman.';
    } else if (a?.isTrial == true) {
      icon = Icons.rocket_launch_rounded;
      eyebrow = 'MASA TRIAL';
      title = 'Lagi coba semua fitur Pro';
      subtitle = 'Pilih paket sebelum trial habis supaya outlet tetap jalan.';
    } else {
      icon = Icons.workspace_premium_rounded;
      eyebrow = 'MEMBERSHIP OUTLET';
      title = a == null ? 'Pilih paket outlet' : 'Paket ${a.planNama} aktif';
      subtitle = 'Beli lagi kapan saja untuk menambah masa aktif.';
    }

    final accent = expired ? AppPalette.danger : AppPalette.primary;

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppPalette.heroDark, AppPalette.primaryDeep],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -50,
              child: _Glow(color: accent, size: 180),
            ),
            Positioned(
              right: 40,
              bottom: -70,
              child: _Glow(color: AppPalette.primaryAccent, size: 130),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eyebrow,
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: expired
                                    ? const Color(0xFFFFC9C9)
                                    : AppPalette.primaryBorder,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: expired
                                ? const [Color(0xFFFF6B6B), AppPalette.danger]
                                : AppPalette.brandGradient,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: AppShadows.colored(accent),
                        ),
                        child: Icon(icon, color: Colors.white, size: 26),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFF3D6DD),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _OutletStatusPill(
                    outletName: outletName,
                    access: a,
                    dateFmt: dateFmt,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  const _Glow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _OutletStatusPill extends StatelessWidget {
  final String outletName;
  final OutletAccess? access;
  final DateFormat dateFmt;

  const _OutletStatusPill({
    required this.outletName,
    required this.access,
    required this.dateFmt,
  });

  @override
  Widget build(BuildContext context) {
    final a = access;
    final until = a?.expiresAt == null ? null : dateFmt.format(a!.expiresAt!);
    final (dot, status) = switch (a?.status) {
      'TRIAL' => (AppPalette.info, 'Trial • ${a!.daysLeft} hari lagi'),
      'ACTIVE' => (
        a!.daysLeft <= 7 ? AppPalette.warning : AppPalette.success,
        '${a.planNama} • s/d ${until ?? '-'}',
      ),
      'EXPIRED' => (AppPalette.danger, 'Berakhir ${until ?? '-'}'),
      _ => (AppPalette.muted, 'Memuat status…'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.storefront_rounded, size: 16, color: Colors.white70),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              outletName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            flex: 2,
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFFF3D6DD)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DurationToggle extends StatelessWidget {
  final List<int> options;
  final int months;
  final ValueChanged<int> onChanged;

  const _DurationToggle({
    required this.options,
    required this.months,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final value = options[i];
          final active = months == value;
          return GestureDetector(
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppPalette.ink : const Color(0xFFEDEFF3),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$value bulan',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: active ? Colors.white : AppPalette.muted,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  final SubscriptionPlan plan;
  final StoreProduct? store;
  final bool priceLoading;
  final int months;
  final int bonusMonths;
  final bool selected;
  final bool isCurrent;
  final bool isPopular;
  final VoidCallback onTap;

  const _PlanTile({
    required this.plan,
    required this.store,
    required this.priceLoading,
    required this.months,
    this.bonusMonths = 0,
    required this.selected,
    required this.isCurrent,
    required this.isPopular,
    required this.onTap,
  });

  String? _perMonth() {
    final s = store;
    final total = months + bonusMonths;
    if (s == null || total <= 1) return null;
    final idr = s.currencyCode == 'IDR';
    final fmt = NumberFormat.simpleCurrency(
      locale: idr ? 'id_ID' : 'en_US',
      name: s.currencyCode,
      decimalDigits: idr ? 0 : 2,
    );
    return '${fmt.format(s.price / total)}/bln';
  }

  @override
  Widget build(BuildContext context) {
    final pegawai = plan.maxPegawai == 0
        ? 'Pegawai tanpa batas'
        : '${plan.maxPegawai} pegawai';
    final perMonth = _perMonth();

    return Padding(
      padding: EdgeInsets.only(bottom: 10, top: isPopular ? 6 : 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: selected ? AppPalette.primaryPale : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? AppPalette.primary : const Color(0xFFEDEFF3),
                width: selected ? 2 : 1.2,
              ),
              boxShadow: selected
                  ? AppShadows.colored(AppPalette.primary)
                  : AppShadows.cardSoft,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? AppPalette.primary
                              : Colors.transparent,
                          border: Border.all(
                            color: selected
                                ? AppPalette.primary
                                : const Color(0xFFC5CCD6),
                            width: 2,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  plan.nama,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppPalette.ink,
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppPalette.success.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Aktif',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppPalette.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(
                                  Icons.people_alt_rounded,
                                  size: 13,
                                  color: AppPalette.muted,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    plan.features.isEmpty
                                        ? pegawai
                                        : '$pegawai · +${plan.features.length} fitur',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (store == null && priceLoading)
                        const _Shimmer(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _Bone(width: 72, height: 16),
                              SizedBox(height: 6),
                              _Bone(width: 48, height: 10),
                            ],
                          ),
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              store?.priceString ?? '–',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              perMonth ??
                                  (months == 1 ? 'per bulan' : '$months bulan'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppPalette.muted,
                              ),
                            ),
                            if (bonusMonths > 0)
                              Text(
                                '+$bonusMonths bulan bonus',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppPalette.success,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (isPopular)
            Positioned(
              top: -10,
              left: 48,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: AppPalette.brandGradient,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_rounded, size: 11, color: Colors.white),
                    SizedBox(width: 3),
                    Text(
                      'Paling populer',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fitur paket terpilih: yang baru dibanding paket sebelumnya ditonjolkan,
/// fitur paket sebelumnya diringkas, dan fitur paket lebih tinggi tampil
/// terkunci.
class _FeatureList extends StatelessWidget {
  final SubscriptionPlan plan;
  final SubscriptionPlan? previous;
  final List<SubscriptionPlan> plans;
  final List<String> allFeatures;
  final String? highlight;

  const _FeatureList({
    required this.plan,
    required this.previous,
    required this.plans,
    required this.allFeatures,
    required this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final prev = previous;
    final added = plan.features
        .where((f) => prev == null || !prev.features.contains(f))
        .toList();
    final locked = allFeatures.where((f) => !plan.features.contains(f));

    String unlockIn(String f) =>
        plans.where((p) => p.features.contains(f)).firstOrNull?.nama ?? '';

    Widget row({
      required IconData icon,
      required String label,
      required bool included,
      bool emphasize = false,
      String? trailing,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: emphasize ? AppPalette.primarySoft : null,
          borderRadius: BorderRadius.circular(10),
          border: emphasize
              ? Border.all(color: AppPalette.primaryBorder)
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: included
                    ? AppPalette.primarySoft
                    : const Color(0xFFF1F3F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                included ? icon : Icons.lock_rounded,
                size: 16,
                color: included ? AppPalette.primary : const Color(0xFFB4BDC8),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
                  color: included ? AppPalette.ink : AppPalette.muted,
                ),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.muted,
                ),
              ),
          ],
        ),
      );
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w800,
          color: AppPalette.muted,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: AppBorders.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('YANG KAMU DAPAT DI ${plan.nama.toUpperCase()}'),
          row(
            icon: Icons.all_inclusive_rounded,
            label: 'Transaksi tanpa batas',
            included: true,
          ),
          row(
            icon: Icons.people_alt_rounded,
            label: plan.maxPegawai == 0
                ? 'Pegawai tanpa batas'
                : 'Maksimal ${plan.maxPegawai} pegawai',
            included: true,
            emphasize: highlight == membershipFeaturePegawai,
          ),
          if (prev != null && prev.features.isNotEmpty)
            row(
              icon: Icons.done_all_rounded,
              label: 'Semua fitur ${prev.nama}',
              included: true,
              trailing: '${prev.features.length} fitur',
            ),
          ...added.map(
            (f) => row(
              icon: _featureIcons[f] ?? Icons.check_rounded,
              label: featureLabels[f] ?? f,
              included: true,
              emphasize: f == highlight,
            ),
          ),
          if (locked.isNotEmpty) ...[
            heading('BELUM TERMASUK'),
            ...locked.map(
              (f) => row(
                icon: _featureIcons[f] ?? Icons.check_rounded,
                label: featureLabels[f] ?? f,
                included: false,
                trailing: unlockIn(f),
              ),
            ),
          ],
        ],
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: AppBorders.card,
      ),
      child: const Row(
        children: [
          _Bone(width: 22, height: 22, radius: 11),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Bone(width: 72, height: 16),
              SizedBox(height: 8),
              _Bone(width: 48, height: 10),
            ],
          ),
        ],
      ),
    );

    return _Shimmer(
      child: Column(
        children: [
          const _Bone(height: 48, radius: 12),
          const SizedBox(height: 14),
          tile(),
          tile(),
          tile(),
          const SizedBox(height: 8),
          const _Bone(height: 220, radius: 18),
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
        border: AppBorders.card,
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
                  leading: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppPalette.primary,
                  ),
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

  const _CheckoutBar({
    required this.priceLabel,
    required this.months,
    this.bonusMonths = 0,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (priceLabel != null) ...[
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      priceLabel!,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                    Text(
                      bonusMonths > 0
                          ? 'untuk $months + $bonusMonths bulan'
                          : 'untuk $months bulan',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    disabledBackgroundColor: const Color(0xFFE5E8EC),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onPressed,
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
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
        color: AppPalette.primaryPale,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: AppPalette.ink),
      ),
    );
  }
}
