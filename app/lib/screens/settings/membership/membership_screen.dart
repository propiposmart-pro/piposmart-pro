import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/subscription_provider.dart';

/// Argumen rute khusus: buka paywall untuk menambah kuota pegawai.
const String membershipFeaturePegawai = 'PEGAWAI';

/// Halaman membership outlet (paywall).
///
/// Argumen rute opsional: kode fitur (mis. `REPORT_PROFIT_LOSS`) atau
/// [membershipFeaturePegawai]. Jika diisi, judul menyebut fitur itu dan paket
/// termurah yang membukanya langsung terpilih.
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  int _months = 12;
  String? _selectedCode;
  String? _feature;
  bool _argsRead = false;
  final _dateFmt = DateFormat('d MMM yyyy', 'id_ID');

  String? get _outletId => context.read<AppProvider>().outlet?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsRead) return;
    _argsRead = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && args.isNotEmpty) _feature = args;
  }

  Future<void> _reload() =>
      context.read<SubscriptionProvider>().load(outletId: _outletId);

  /// Paket yang terpilih saat halaman dibuka.
  String? _defaultPlanCode(List<SubscriptionPlan> plans, OutletAccess? access) {
    if (plans.isEmpty) return null;
    final feature = _feature;
    if (feature == membershipFeaturePegawai) {
      final current = access?.maxPegawai ?? 0;
      final upgrade = plans.where(
        (p) => p.maxPegawai == 0 || (current != 0 && p.maxPegawai > current),
      );
      if (upgrade.isNotEmpty) return upgrade.first.code;
    } else if (feature != null) {
      final unlock = plans.where((p) => p.features.contains(feature));
      if (unlock.isNotEmpty) return unlock.first.code;
    }
    if (access != null && access.isActive) {
      final current = plans.where((p) => p.code == access.planCode);
      if (current.isNotEmpty) return current.first.code;
    }
    final popular = plans.where((p) => p.code == 'BUSINESS');
    return popular.isNotEmpty ? popular.first.code : plans.first.code;
  }

  Future<void> _buy(SubscriptionPlan plan, PlanProduct product) async {
    final outletId = _outletId;
    if (outletId == null) return;
    final sub = context.read<SubscriptionProvider>();
    final current = sub.access;

    if (current != null && current.isActive && current.planCode != plan.code) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ganti paket?'),
          content: Text(
            'Paket ${current.planNama} masih aktif sampai '
            '${current.expiresAt == null ? '-' : _dateFmt.format(current.expiresAt!)}. '
            'Jika beralih ke ${plan.nama}, masa aktif baru dihitung mulai hari ini '
            'dan sisa masa paket lama tidak dipindahkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tetap ganti'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final (outcome, message) = await sub.buy(
      outletId: outletId,
      productId: product.productId,
    );
    if (!mounted || outcome == PurchaseOutcome.cancelled) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: outcome == PurchaseOutcome.success
            ? AppPalette.success
            : AppPalette.danger,
      ),
    );
  }

  Future<void> _restore() async {
    final outletId = _outletId;
    if (outletId == null) return;
    final n = await context.read<SubscriptionProvider>().restoreUnclaimed(
      outletId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          n > 0
              ? '$n pembelian berhasil dipulihkan'
              : 'Tidak ada pembelian yang perlu dipulihkan',
        ),
      ),
    );
  }

  StoreProduct? _store(SubscriptionProvider sub, SubscriptionPlan plan, int m) {
    final p = plan.products.where((p) => p.durationMonths == m).firstOrNull;
    return p == null ? null : sub.storeProduct(p.productId);
  }

  /// Persentase hemat paket tahunan dibanding 12× bulanan (pakai paket
  /// pertama yang punya kedua harga).
  int? _yearlySaving(SubscriptionProvider sub) {
    for (final plan in sub.plans) {
      final m1 = _store(sub, plan, 1);
      final m12 = _store(sub, plan, 12);
      if (m1 == null || m12 == null || m1.price <= 0) continue;
      final pct = ((1 - m12.price / (m1.price * 12)) * 100).round();
      return pct > 0 ? pct : null;
    }
    return null;
  }

  SubscriptionPlan? _previousPlan(
    List<SubscriptionPlan> plans,
    SubscriptionPlan plan,
  ) {
    final i = plans.indexWhere((p) => p.code == plan.code);
    return i > 0 ? plans[i - 1] : null;
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final outlet = context.watch<AppProvider>().outlet;
    final isOwner = context.watch<AuthProvider>().actorType == 'user';
    final plans = sub.plans;
    final access = sub.access;

    final selectedCode =
        (_selectedCode != null && plans.any((p) => p.code == _selectedCode))
        ? _selectedCode
        : _defaultPlanCode(plans, access);
    final selected = plans.where((p) => p.code == selectedCode).firstOrNull;
    final selectedProduct = selected?.products
        .where((p) => p.durationMonths == _months)
        .firstOrNull;
    final selectedStore = selected == null
        ? null
        : _store(sub, selected, _months);
    final isCurrentPlan =
        access?.isActive == true && access?.planCode == selected?.code;

    final allFeatures = featureLabels.keys
        .where((f) => plans.any((p) => p.features.contains(f)))
        .toList();

    final String ctaLabel;
    if (!isOwner) {
      ctaLabel = 'Hanya owner yang dapat membeli';
    } else if (!sub.storeAvailable) {
      ctaLabel = 'Pembayaran store belum aktif';
    } else if (selected == null) {
      ctaLabel = 'Pilih paket';
    } else if (selectedStore == null) {
      ctaLabel = 'Belum tersedia di store';
    } else if (isCurrentPlan) {
      ctaLabel = 'Perpanjang ${selected.nama}';
    } else {
      ctaLabel = 'Lanjutkan dengan ${selected.nama}';
    }
    final canBuy =
        isOwner &&
        selected != null &&
        selectedProduct != null &&
        selectedStore != null &&
        !sub.isPurchasing;

    return Scaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        title: const Text('Membership Outlet'),
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (isOwner && sub.storeAvailable)
            TextButton(
              onPressed: sub.isPurchasing ? null : _restore,
              child: const Text('Pulihkan'),
            ),
        ],
      ),
      bottomNavigationBar: plans.isEmpty
          ? null
          : _CheckoutBar(
              priceLabel: selectedStore?.priceString,
              months: _months,
              label: ctaLabel,
              busy: sub.isPurchasing,
              onPressed: canBuy ? () => _buy(selected, selectedProduct) : null,
            ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (access == null && sub.isLoading)
              const _Shimmer(child: _Bone(height: 176, radius: 22))
            else
              _HeroCard(
                outletName: outlet?.nama ?? '-',
                access: access,
                dateFmt: _dateFmt,
                feature: _feature,
                unlockPlanName: _feature == null ? null : selected?.nama,
              ),
            const SizedBox(height: 20),
            if (sub.isLoading && plans.isEmpty)
              const _PaywallSkeleton()
            else if (plans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else ...[
              _DurationToggle(
                months: _months,
                saving: _yearlySaving(sub),
                onChanged: (m) => setState(() => _months = m),
              ),
              const SizedBox(height: 14),
              ...plans.map(
                (plan) => _PlanTile(
                  plan: plan,
                  store: _store(sub, plan, _months),
                  priceLoading: sub.storeAvailable && sub.isLoading,
                  months: _months,
                  selected: plan.code == selectedCode,
                  isCurrent:
                      access?.isActive == true && access?.planCode == plan.code,
                  isPopular: plan.code == 'BUSINESS',
                  onTap: () => setState(() => _selectedCode = plan.code),
                ),
              ),
              if (selected != null) ...[
                const SizedBox(height: 8),
                _FeatureList(
                  plan: selected,
                  previous: _previousPlan(plans, selected),
                  plans: plans,
                  allFeatures: allFeatures,
                  highlight: _feature,
                ),
              ],
              const SizedBox(height: 16),
              const _TrustRow(),
            ],
            if (sub.history.isNotEmpty) ...[
              const SizedBox(height: 16),
              _HistorySection(
                history: sub.history,
                dateFmt: _dateFmt,
                planName: (code) =>
                    plans.where((p) => p.code == code).firstOrNull?.nama ??
                    code,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const Map<String, IconData> _featureIcons = {
  'INVENTORY': Icons.inventory_2_rounded,
  'ATTENDANCE': Icons.fact_check_rounded,
  'REPORT_DEPOSIT': Icons.account_balance_wallet_rounded,
  'REPORT_DEBT': Icons.request_quote_rounded,
  'REPORT_CUSTOMER_GROWTH': Icons.groups_rounded,
  'REPORT_SERVICE_SUMMARY': Icons.local_laundry_service_rounded,
  'PAYROLL': Icons.payments_rounded,
  'REPORT_PROFIT_LOSS': Icons.insights_rounded,
  'KARYAWAN_PERFORMANCE': Icons.trending_up_rounded,
  membershipFeaturePegawai: Icons.group_add_rounded,
};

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
  final int months;
  final int? saving;
  final ValueChanged<int> onChanged;

  const _DurationToggle({
    required this.months,
    required this.saving,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget option(int value, String label, {String? badge}) {
      final active = months == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: active ? AppShadows.cardSoft : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: active ? AppPalette.ink : AppPalette.muted,
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.success,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDEFF3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          option(1, 'Bulanan'),
          option(
            12,
            'Tahunan',
            badge: saving == null ? null : 'Hemat $saving%',
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  final SubscriptionPlan plan;
  final StoreProduct? store;
  final bool priceLoading;
  final int months;
  final bool selected;
  final bool isCurrent;
  final bool isPopular;
  final VoidCallback onTap;

  const _PlanTile({
    required this.plan,
    required this.store,
    required this.priceLoading,
    required this.months,
    required this.selected,
    required this.isCurrent,
    required this.isPopular,
    required this.onTap,
  });

  String? _perMonth() {
    final s = store;
    if (s == null || months <= 1) return null;
    final idr = s.currencyCode == 'IDR';
    final fmt = NumberFormat.simpleCurrency(
      locale: idr ? 'id_ID' : 'en_US',
      name: s.currencyCode,
      decimalDigits: idr ? 0 : 2,
    );
    return '${fmt.format(s.price / months)}/bln';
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
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  const _CheckoutBar({
    required this.priceLabel,
    required this.months,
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
                      months == 1 ? 'untuk 1 bulan' : 'untuk $months bulan',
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
