import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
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
/// [membershipFeaturePegawai]. Jika diisi, paket termurah yang membukanya
/// langsung terpilih.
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
  final _pageCtrl = PageController(viewportFraction: 0.94);

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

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

  /// Durasi yang dijual paket ini, urut naik.
  List<int> _planDurations(SubscriptionPlan? plan) {
    if (plan == null) return const [];
    return plan.products.map((p) => p.durationMonths).toSet().toList()..sort();
  }

  /// Durasi dengan bonus terbesar, untuk badge "Paling hemat".
  int? _bestDuration(SubscriptionPlan plan) {
    final withBonus = plan.products.where((p) => p.bonusMonths > 0).toList()
      ..sort((x, y) => y.bonusMonths.compareTo(x.bonusMonths));
    return withBonus.isEmpty ? null : withBonus.first.durationMonths;
  }

  void _pickPlan(SubscriptionPlan plan) {
    setState(() {
      _selectedCode = plan.code;
      final durations = _planDurations(plan);
      if (durations.isNotEmpty && !durations.contains(_months)) {
        _months = durations.first;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sub = context.watch<SubscriptionProvider>();
    final outlet = context.watch<AppProvider>().outlet;
    final isOwner = context.watch<AuthProvider>().actorType == 'user';
    final allPlans = sub.plans;
    final plans = allPlans.toList();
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

    final selectedIndex = plans.indexWhere((p) => p.code == selectedCode);
    if (selectedIndex >= 0 &&
        _pageCtrl.hasClients &&
        (_pageCtrl.page ?? 0).round() != selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(selectedIndex);
      });
    }
    final accentColor = _heroColors(selected?.code ?? '').first;
    // Tinggi slide cukup untuk seluruh fitur, sehingga tidak perlu scroll.
    final featureCount = featureLabels.keys
        .where((f) => allPlans.any((p) => p.features.contains(f)))
        .length;
    final sliderHeight = 380.0 + featureCount * 40.0;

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
    } else if (selectedProduct == null) {
      ctaLabel = 'Pilih durasi yang tersedia';
    } else if (selectedStore == null) {
      ctaLabel = 'Belum tersedia di store';
    } else if (isCurrentPlan) {
      ctaLabel = 'Perpanjang ${selected.nama}';
    } else {
      ctaLabel = 'Berlangganan ${selected.nama}';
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
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Membership Outlet'),
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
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
              accent: accentColor,
            ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (sub.isLoading && allPlans.isEmpty)
              const _PaywallSkeleton()
            else if (allPlans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else ...[
              if (selected != null) ...[
                SizedBox(
                  height: sliderHeight,
                  child: PageView.builder(
                    controller: _pageCtrl,
                    itemCount: plans.length,
                    onPageChanged: (i) => _pickPlan(plans[i]),
                    itemBuilder: (_, i) {
                      final plan = plans[i];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 4),
                        child: Column(
                          children: [
                            _PlanHero(
                              plan: plan,
                              isCurrent:
                                  access?.isActive == true &&
                                  access?.planCode == plan.code,
                            ),
                            const SizedBox(height: 14),
                            Expanded(
                              child: SingleChildScrollView(
                                child: _FeatureCard(
                                  plan: plan,
                                  previous: _previousPlan(plans, plan),
                                  plans: plans,
                                  allFeatures: allFeatures,
                                  highlight: _feature,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < plans.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == selectedIndex ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == selectedIndex
                              ? accentColor
                              : const Color(0xFFD1D5DB),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const _SectionLabel('Pilih durasi'),
                for (final d in _planDurations(selected))
                  _DurationOption(
                    months: d,
                    bonusMonths: _bonus(selected, d),
                    store: _store(sub, selected, d),
                    selected: d == _months,
                    best: _bestDuration(selected) == d,
                    accent: accentColor,
                    onTap: () => setState(() => _months = d),
                  ),
                const SizedBox(height: 8),
                const _TrustRow(),
              ],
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

/// Ikon per fitur, satu gaya (outlined) dan makna yang sesuai dengan fiturnya.
const Map<String, IconData> _featureIcons = {
  'INVENTORY': Icons.inventory_2_outlined,
  'ATTENDANCE': Icons.how_to_reg_outlined,
  'REPORT_DEPOSIT': Icons.savings_outlined,
  'REPORT_DEBT': Icons.receipt_long_outlined,
  'REPORT_CUSTOMER_GROWTH': Icons.people_alt_outlined,
  'REPORT_SERVICE_SUMMARY': Icons.local_laundry_service_outlined,
  'PAYROLL': Icons.payments_outlined,
  'REPORT_PROFIT_LOSS': Icons.query_stats_outlined,
  'KARYAWAN_PERFORMANCE': Icons.emoji_events_outlined,
  membershipFeaturePegawai: Icons.group_add_outlined,
};
