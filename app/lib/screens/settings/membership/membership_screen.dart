import 'dart:io';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/subscription_provider.dart';
import 'payment_order_screen.dart';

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

    final storeProduct = sub.storeProduct(product.productId);
    final method = await _pickMethod(sub, product, storeProduct);
    if (method == null || !mounted) return;

    if (method == _PayMethod.store) {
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
      return;
    }

    final (order, message) = await sub.createOrder(
      outletId: outletId,
      productId: product.productId,
      method: method == _PayMethod.midtrans ? 'MIDTRANS' : 'MANUAL',
    );
    if (!mounted) return;
    if (order == null) {
      CustomToast.show(context, message: message, isError: true);
      return;
    }
    await _openOrder(
      order,
      plan.nama,
      launchMidtrans: method == _PayMethod.midtrans,
    );
  }

  /// Klaim ulang pembelian store yang sudah dibayar tapi belum aktif.
  Future<void> _restore() async {
    final outletId = _outletId;
    if (outletId == null) return;
    final outletName = context.read<AppProvider>().outlet?.nama ?? 'outlet ini';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pulihkan pembelian?'),
        content: Text(
          'Pembelian di akun ${Platform.isIOS ? 'App Store' : 'Google Play'} '
          'yang sudah dibayar tapi belum aktif akan diaktifkan untuk '
          '$outletName. Pastikan outlet yang dipilih sudah benar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final sub = context.read<SubscriptionProvider>();
    try {
      final count = await sub.restoreUnclaimed(outletId);
      if (!mounted) return;
      CustomToast.show(
        context,
        message: count > 0
            ? '$count pembelian berhasil diaktifkan'
            : 'Tidak ada pembelian yang perlu dipulihkan',
      );
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(context, message: 'Gagal memulihkan: $e', isError: true);
    }
  }

  /// Pilih metode bayar. iOS selalu IAP (aturan App Store); Android boleh
  /// Google Play, Midtrans, atau transfer manual bila tersedia.
  Future<_PayMethod?> _pickMethod(
    SubscriptionProvider sub,
    PlanProduct product,
    StoreProduct? storeProduct,
  ) async {
    final direct = product.priceIdr > 0;
    final options = <_PayMethod>[
      if (storeProduct != null) _PayMethod.store,
      if (direct && sub.midtransAvailable) _PayMethod.midtrans,
      if (direct && sub.manualAvailable) _PayMethod.manual,
    ];
    if (options.isEmpty) return null;
    if (options.length == 1) return options.first;

    final directPrice = _rupiahInt(product.priceIdr);
    return showModalBottomSheet<_PayMethod>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Pilih metode pembayaran',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            for (final m in options)
              ListTile(
                leading: Icon(switch (m) {
                  _PayMethod.store => Icons.shop_rounded,
                  _PayMethod.midtrans => Icons.account_balance_wallet_rounded,
                  _PayMethod.manual => Icons.account_balance_rounded,
                }),
                title: Text(switch (m) {
                  _PayMethod.store => 'Google Play',
                  _PayMethod.midtrans => 'QRIS / VA / e-wallet (Midtrans)',
                  _PayMethod.manual => 'Transfer bank manual',
                }),
                subtitle: Text(switch (m) {
                  _PayMethod.store =>
                    '${_rupiah(storeProduct!)} · aktif instan',
                  _PayMethod.midtrans =>
                    '$directPrice · aktif otomatis setelah bayar',
                  _PayMethod.manual =>
                    '$directPrice + kode unik · diverifikasi admin',
                }),
                onTap: () => Navigator.pop(ctx, m),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _openOrder(
    PaymentOrder order,
    String planName, {
    bool launchMidtrans = false,
  }) async {
    if (launchMidtrans && order.redirectUrl.isNotEmpty) {
      await launchUrl(
        Uri.parse(order.redirectUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentOrderScreen(order: order, planName: planName),
      ),
    );
    if (mounted) _reload();
  }

  String _rupiahInt(int amount) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);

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
  String _rupiah(StoreProduct p) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(p.price);

  /// Harga tampil: harga store bila ada, selain itu harga pembayaran langsung.
  String? _priceLabel(StoreProduct? store, PlanProduct? product) {
    if (store != null) return _rupiah(store);
    final sub = context.read<SubscriptionProvider>();
    if (product != null && product.priceIdr > 0 && sub.directAvailable) {
      return _rupiahInt(product.priceIdr);
    }
    return null;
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

    final directOk =
        selectedProduct != null &&
        selectedProduct.priceIdr > 0 &&
        sub.directAvailable;
    final purchasable = selectedStore != null || directOk;
    final String ctaLabel;
    if (!canManage) {
      ctaLabel = 'Tidak punya izin membeli paket';
    } else if (!sub.storeAvailable && !sub.directAvailable) {
      ctaLabel = 'Pembayaran belum aktif';
    } else if (selected == null) {
      ctaLabel = 'Pilih paket';
    } else if (selectedProduct == null) {
      ctaLabel = 'Pilih durasi yang tersedia';
    } else if (!purchasable) {
      ctaLabel = 'Belum tersedia untuk dibeli';
    } else if (isCurrentPlan) {
      ctaLabel = 'Perpanjang ${selected.nama}';
    } else {
      ctaLabel = 'Berlangganan ${selected.nama}';
    }
    final canBuy =
        canManage &&
        selected != null &&
        selectedProduct != null &&
        purchasable &&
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
              priceLabel: _priceLabel(selectedStore, selectedProduct),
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
            for (final o in sub.openOrders)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      o.isRejected
                          ? Icons.error_rounded
                          : Icons.hourglass_top_rounded,
                      color: o.isRejected ? Colors.red : Colors.orange,
                    ),
                    title: Text('${o.methodLabel} · ${_rupiahInt(o.amount)}'),
                    subtitle: Text(o.statusLabel),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openOrder(
                      o,
                      plans
                              .where((p) => p.code == o.planCode)
                              .firstOrNull
                              ?.nama ??
                          o.planCode,
                    ),
                  ),
                ),
              ),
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
                priceLabel: _priceLabel(selectedStore, selectedProduct),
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
                      price: _priceLabel(
                        _store(sub, selected, d),
                        selected.products
                            .where((p) => p.durationMonths == d)
                            .firstOrNull,
                      ),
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
              if (sub.storeAvailable && canManage)
                Center(
                  child: TextButton.icon(
                    onPressed: sub.isPurchasing ? null : _restore,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('Pulihkan pembelian'),
                  ),
                ),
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

enum _PayMethod { store, midtrans, manual }
