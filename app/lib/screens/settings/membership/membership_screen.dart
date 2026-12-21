import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/foundation.dart';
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
part 'widgets/membership_plan_stack.dart';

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

  @override
  void dispose() {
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

  /// Contoh promo untuk melihat tampilannya. Hanya tampil di build debug;
  /// nanti diganti data promo asli dari server atau toko.
  ({String label, String original})? _demoPromo(String code) {
    if (!kDebugMode) return null;
    return switch (code) {
      'BUSINESS' => (label: 'CONTOH PROMO', original: 'Rp 300'),
      _ => null,
    };
  }

  /// Harga dalam format Rupiah, misalnya Rp 150.000.
  String _rupiah(StoreProduct p) =>
      NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(p.price);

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

  /// Durasi yang dijual paket ini, urut naik.
  List<int> _planDurations(SubscriptionPlan? plan) {
    if (plan == null) return const [];
    return plan.products.map((p) => p.durationMonths).toSet().toList()..sort();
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
    final canManage = context.watch<AuthProvider>().canManageMembership;
    final plans = sub.plans.toList();
    final access = sub.access;

    final selectedCode =
        (_selectedCode != null && plans.any((p) => p.code == _selectedCode))
        ? _selectedCode
        : _defaultPlanCode(plans, access);
    final selected = plans.where((p) => p.code == selectedCode).firstOrNull;
    final selectedIndex = plans.indexWhere((p) => p.code == selectedCode);
    final tone = selectedIndex < 0 ? 0 : selectedIndex;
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
    if (!canManage) {
      ctaLabel = 'Tidak punya izin membeli paket';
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
        canManage &&
        selected != null &&
        selectedProduct != null &&
        selectedStore != null &&
        !sub.isPurchasing;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Membership Outlet'),
        backgroundColor: const Color(0xFFF6F7F9),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      bottomNavigationBar: plans.isEmpty || selected == null
          ? null
          : _CheckoutBar(
              priceLabel: selectedStore == null
                  ? null
                  : _rupiah(selectedStore),
              months: _months,
              bonusMonths: selectedProduct?.bonusMonths ?? 0,
              label: ctaLabel,
              busy: sub.isPurchasing,
              onPressed: canBuy ? () => _buy(selected, selectedProduct) : null,
              accent: _toneAccent(tone),
            ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (sub.isLoading && plans.isEmpty)
              const _PaywallSkeleton()
            else if (plans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else if (selected != null) ...[
              _PlanTabs(
                plans: plans,
                selectedIndex: selectedIndex,
                onTap: (i) => _pickPlan(plans[i]),
              ),
              const SizedBox(height: 16),
              _PlanHeroCard(
                plan: selected,
                tone: tone,
                isCurrent: isCurrentPlan,
                priceLabel: selectedStore == null
                    ? null
                    : _rupiah(selectedStore),
                months: _months,
                bonusMonths: selectedProduct?.bonusMonths ?? 0,
                featureCount: selected.features.length,
                durationCount: _planDurations(selected).length,
                promoLabel: _demoPromo(selected.code)?.label,
                originalPrice: _demoPromo(selected.code)?.original,
              ),
              const SizedBox(height: 24),
              const _SectionTitle('Pilih durasi'),
              const SizedBox(height: 12),
              _DurationGrid(
                durations: [
                  for (final d in _planDurations(selected))
                    _DurationChoice(
                      months: d,
                      bonusMonths: _bonus(selected, d),
                      price: _store(sub, selected, d) == null
                          ? null
                          : _rupiah(_store(sub, selected, d)!),
                    ),
                ],
                months: _months,
                tone: tone,
                onPick: (m) => setState(() => _months = m),
              ),
              const SizedBox(height: 24),
              const _SectionTitle('Yang kamu dapat'),
              const SizedBox(height: 12),
              _FeatureList(
                plan: selected,
                tone: tone,
                allFeatures: allFeatures,
                highlight: _feature,
              ),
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
