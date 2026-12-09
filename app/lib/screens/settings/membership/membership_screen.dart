import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/subscription_provider.dart';

part 'widgets/membership_widgets.dart';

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
    CustomToast.show(
      context,
      message: message,
      isError: outcome != PurchaseOutcome.success,
    );
  }

  Future<void> _restore() async {
    final outletId = _outletId;
    if (outletId == null) return;
    final n = await context.read<SubscriptionProvider>().restoreUnclaimed(
      outletId,
    );
    if (!mounted) return;
    CustomToast.show(
      context,
      message: n > 0
          ? '$n pembelian berhasil dipulihkan'
          : 'Tidak ada pembelian yang perlu dipulihkan',
    );
  }

  StoreProduct? _store(SubscriptionProvider sub, SubscriptionPlan plan, int m) {
    final p = plan.products.where((p) => p.durationMonths == m).firstOrNull;
    return p == null ? null : sub.storeProduct(p.productId);
  }

  /// Semua durasi dasar yang tersedia di salah satu paket, urut naik.
  List<int> _durations(List<SubscriptionPlan> plans) {
    final set = <int>{
      for (final plan in plans)
        for (final p in plan.products) p.durationMonths,
    };
    return set.toList()..sort();
  }

  int _bonus(SubscriptionPlan? plan, int m) =>
      plan?.products
          .where((p) => p.durationMonths == m)
          .firstOrNull
          ?.bonusMonths ??
      0;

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
    final allPlans = sub.plans;
    // Hanya paket yang menjual durasi terpilih (mis. Basic tidak punya 1 bulan).
    final plans = allPlans
        .where((p) => p.products.any((pr) => pr.durationMonths == _months))
        .toList();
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
        .where((f) => allPlans.any((p) => p.features.contains(f)))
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
      bottomNavigationBar: allPlans.isEmpty
          ? null
          : _CheckoutBar(
              priceLabel: selectedStore?.priceString,
              months: _months,
              bonusMonths: selectedProduct?.bonusMonths ?? 0,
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
            if (sub.isLoading && allPlans.isEmpty)
              const _PaywallSkeleton()
            else if (allPlans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else ...[
              _DurationToggle(
                options: _durations(allPlans),
                months: _months,
                onChanged: (m) => setState(() => _months = m),
              ),
              const SizedBox(height: 14),
              ...plans.map(
                (plan) => _PlanTile(
                  plan: plan,
                  store: _store(sub, plan, _months),
                  priceLoading: sub.storeAvailable && sub.isLoading,
                  months: _months,
                  bonusMonths: _bonus(plan, _months),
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
