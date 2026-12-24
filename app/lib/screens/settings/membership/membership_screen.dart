import 'dart:io';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_palette.dart';
import '../../../data/models/outlet_model.dart';
import '../../../data/models/subscription_model.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/subscription_provider.dart';
import 'payment_order_screen.dart';
import 'wallet_screen.dart';

part 'widgets/membership_widgets.dart';
part 'widgets/membership_plan_stack.dart';
part 'widgets/membership_checkout.dart';

/// Argumen rute khusus: buka paywall untuk menambah kuota pegawai.
const String membershipFeaturePegawai = 'PEGAWAI';

/// Halaman membership outlet (paywall).
///
/// Alur: lihat status → pilih paket & durasi → lembar checkout (ringkasan,
/// metode bayar beserta harganya) → bayar. Order Duitku / transfer yang belum
/// selesai tampil di atas supaya bisa dilanjutkan.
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

  String? get _outletId => context.read<AppProvider>().outlet?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
      final app = context.read<AppProvider>();
      if (app.outlets.isEmpty) app.fetchUserOutlets().catchError((_) {});
    });
  }

  bool _switching = false;

  /// Pindah outlet dari halaman Membership, lalu muat ulang status paketnya.
  Future<void> _pickOutlet() async {
    final app = context.read<AppProvider>();
    final current = app.outlet?.id;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) =>
          _OutletPickerSheet(outlets: app.outlets, currentId: current),
    );
    if (picked == null || picked == current || !mounted) return;
    setState(() => _switching = true);
    final res = await app.switchOutlet(picked);
    if (res['success'] == true) {
      await app.fetchOutletProfile(force: true);
      await _reload();
    }
    if (!mounted) return;
    setState(() => _switching = false);
    CustomToast.show(
      context,
      message: res['success'] == true
          ? 'Pindah ke ${app.outlet?.nama ?? 'outlet'}'
          : '${res['message']}',
      isError: res['success'] != true,
    );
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

  // ── Harga ──

  /// Metode bayar yang bisa dipakai untuk produk ini, urut dari yang paling
  /// otomatis. iOS selalu hanya store (aturan App Store).
  List<_PayOption> _options(SubscriptionProvider sub, PlanProduct product) {
    final store = sub.storeProduct(product.productId);
    final direct = product.priceIdr > 0;
    final wallet = direct && sub.walletAvailable
        ? _PayOption(
            method: _PayMethod.wallet,
            price: product.priceIdr.toDouble(),
            priceLabel: _rupiah(product.priceIdr),
          )
        : null;
    // Saldo cukup → jadi pilihan pertama; kurang → tetap ada untuk top up.
    final walletFirst = wallet != null && sub.walletBalance >= product.priceIdr;
    return [
      if (walletFirst) wallet,
      if (store != null)
        _PayOption(
          method: _PayMethod.store,
          price: store.price,
          priceLabel: _rupiah(store.price),
        ),
      if (direct && sub.manualAvailable)
        _PayOption(
          method: _PayMethod.manual,
          price: product.priceIdr.toDouble(),
          priceLabel: _rupiah(product.priceIdr),
        ),
      if (direct && sub.duitkuAvailable)
        _PayOption(
          method: _PayMethod.duitku,
          price: product.priceIdr.toDouble(),
          priceLabel: _rupiah(product.priceIdr),
        ),
      if (wallet != null && !walletFirst) wallet,
    ];
  }

  /// Harga termurah di antara metode yang tersedia.
  double? _lowest(SubscriptionProvider sub, PlanProduct? product) {
    if (product == null) return null;
    // Saldo tidak dihitung: harga paket mengikuti metode bayar platform.
    final prices = _options(
      sub,
      product,
    ).where((o) => o.method != _PayMethod.wallet).map((o) => o.price);
    if (prices.isEmpty) return null;
    return prices.reduce((a, b) => a < b ? a : b);
  }

  /// Harga coret bila harga termurah adalah harga langsung (Android) dan
  /// admin mengisi harga normal di atasnya.
  int? _compare(SubscriptionProvider sub, PlanProduct product) {
    final direct = _options(sub, product).where(
      (o) => o.method != _PayMethod.store && o.method != _PayMethod.wallet,
    );
    final low = _lowest(sub, product);
    if (direct.isEmpty || low == null || product.compareIdr <= low) return null;
    return product.compareIdr;
  }

  /// Persen hemat: dari harga coret bila ada; selain itu per bulan
  /// dibanding durasi terpendek paket ini.
  int _savingPercent(
    SubscriptionProvider sub,
    SubscriptionPlan plan,
    PlanProduct product,
  ) {
    final price = _lowest(sub, product);
    final compare = _compare(sub, product);
    if (price != null && compare != null) {
      final pct = ((1 - price / compare) * 100).round();
      return pct >= 5 ? pct : 0;
    }
    final products = [...plan.products]
      ..sort((a, b) => a.durationMonths.compareTo(b.durationMonths));
    final base = products.firstOrNull;
    if (base == null || base.productId == product.productId) return 0;
    final basePrice = _lowest(sub, base);
    // Harga uji store (mis. Rp 1) membuat persen hemat tidak bermakna.
    if (basePrice == null || price == null || basePrice < _kRealPrice) return 0;
    final basePerMonth = basePrice / (base.durationMonths + base.bonusMonths);
    final perMonth = price / (product.durationMonths + product.bonusMonths);
    final pct = ((1 - perMonth / basePerMonth) * 100).round();
    return pct >= 5 ? pct : 0;
  }

  String _rupiah(num amount) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);

  /// Perkiraan tanggal habis setelah membeli: paket yang sama menambah dari
  /// tanggal habis sekarang, paket lain dihitung mulai hari ini.
  // ── Aksi ──

  Future<void> _checkout(SubscriptionPlan plan, PlanProduct product) async {
    final outletId = _outletId;
    if (outletId == null) return;
    final sub = context.read<SubscriptionProvider>();
    final options = _options(sub, product);
    if (options.isEmpty) return;
    final access = sub.access;
    final total = product.durationMonths + product.bonusMonths;
    final switching =
        access != null && access.isActive && access.planCode != plan.code;
    UpgradeQuote? quote;
    if (switching) {
      quote = await sub.upgradeQuote(outletId, product.productId);
      if (!mounted) return;
      if (quote?.downgrade == true) {
        CustomToast.show(
          context,
          message:
              'Paket ${access.planNama} masih aktif sampai '
              '${access.expiresAt == null ? '-' : _dateFmt.format(access.expiresAt!)}. '
              'Paket ${plan.nama} bisa dibeli setelah itu.',
          isError: true,
        );
        return;
      }
    }
    final remainder = switching
        ? await sub.remainderQuote(outletId, plan.code)
        : null;
    if (!mounted) return;
    final extraDays = quote?.extraDays ?? 0;
    // Masa aktif dihitung dalam hari: sisa paket sama (diakumulasi) +
    // durasi paket baru + hari hasil konversi upgrade.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final newDays = DateTime(
      today.year,
      today.month + total,
      today.day,
    ).difference(today).inDays;
    final exp = access?.expiresAt;
    final carryDays =
        !switching &&
            access != null &&
            access.isActive &&
            access.planCode == plan.code &&
            exp != null &&
            exp.isAfter(now)
        ? exp.difference(now).inDays
        : 0;
    final totalDays = carryDays + newDays + extraDays;
    final estimatedEnd = today.add(Duration(days: totalDays));
    final compare = _compare(sub, product);
    final outletName = context.read<AppProvider>().outlet?.nama ?? '-';

    final picked = await showModalBottomSheet<(_PayMethod, bool)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CheckoutSheet(
        planName: plan.nama,
        months: product.durationMonths,
        bonusMonths: product.bonusMonths,
        estimatedEnd: estimatedEnd,
        dateFmt: _dateFmt,
        upgradeNote: !switching
            ? null
            : quote == null
            ? 'Sisa paket ${access.planNama} dikonversi jadi hari tambahan '
                  '${plan.nama} saat pembayaran berhasil.'
            : extraDays > 0
            ? 'Sisa ${quote.remainingDays} hari paket ${access.planNama} '
                  'dikonversi jadi +$extraDays hari ${plan.nama}. '
                  'Masa aktif baru dihitung mulai hari ini.'
            : 'Masa aktif ${plan.nama} dihitung mulai hari ini. Sisa paket '
                  '${access.planNama} berasal dari masa gratis/bonus, jadi '
                  'tidak dikonversi.',
        extraDays: extraDays,
        newDays: newDays,
        carryDays: carryDays,
        normalPrice: compare,
        outletName: outletName,
        options: options,
        storeName: Platform.isIOS ? 'App Store' : 'Google Play',
        walletBalance: sub.walletBalance,
        accent: _toneAccent(
          sub.plans.indexWhere((p) => p.code == plan.code).clamp(0, 2),
        ),
        remainder: remainder,
        fromPlanName: access?.planNama ?? '',
      ),
    );
    if (picked == null || !mounted) return;
    final (method, useRemainder) = picked;

    if (useRemainder && remainder != null) {
      if (method == _PayMethod.wallet) {
        if (sub.walletBalance < remainder.amount) {
          if (await _openWallet(
            need: remainder.amount,
            purpose: 'upgrade ke ${plan.nama}',
          )) {
            await _checkout(plan, product);
          }
          return;
        }
        final (ok, message) = await sub.payWithWallet(
          outletId: outletId,
          productId: plan.code,
          kind: 'UPGRADE',
        );
        if (!mounted) return;
        CustomToast.show(
          context,
          message: ok ? 'Paket ${plan.nama} aktif, saldo terpotong' : message,
          isError: !ok,
        );
        return;
      }
      final (order, message) = await sub.createOrder(
        outletId: outletId,
        productId: plan.code,
        method: method == _PayMethod.duitku ? 'DUITKU' : 'MANUAL',
        kind: 'UPGRADE',
      );
      if (!mounted) return;
      if (order == null) {
        CustomToast.show(context, message: message, isError: true);
        return;
      }
      await _openOrder(
        order,
        'Upgrade ke ${plan.nama}',
        launchDuitku: method == _PayMethod.duitku,
      );
      return;
    }

    if (method == _PayMethod.wallet) {
      if (sub.walletBalance < product.priceIdr) {
        if (await _openWallet(
          need: product.priceIdr,
          purpose: 'membership ${plan.nama}',
        )) {
          await _checkout(plan, product);
        }
        return;
      }
      final (ok, message) = await sub.payWithWallet(
        outletId: outletId,
        productId: product.productId,
      );
      if (!mounted) return;
      CustomToast.show(context, message: message, isError: !ok);
      return;
    }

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
      method: method == _PayMethod.duitku ? 'DUITKU' : 'MANUAL',
    );
    if (!mounted) return;
    if (order == null) {
      CustomToast.show(context, message: message, isError: true);
      return;
    }
    await _openOrder(
      order,
      plan.nama,
      launchDuitku: method == _PayMethod.duitku,
    );
  }

  /// Buka Saldo. Dengan [need], langsung ke top up dan mengembalikan `true`
  /// bila saldo sudah cukup supaya checkout bisa dilanjutkan.
  Future<bool> _openWallet({int? need, String? purpose}) async {
    final outletId = _outletId;
    if (outletId == null) return false;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => WalletScreen(
          outletId: outletId,
          needAmount: need,
          purpose: purpose,
        ),
      ),
    );
    if (mounted) await _reload();
    return ok == true && mounted;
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

  Future<void> _openOrder(
    PaymentOrder order,
    String planName, {
    bool launchDuitku = false,
  }) async {
    if (launchDuitku && order.redirectUrl.isNotEmpty) {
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

  /// Durasi yang boleh dibeli dari paket ini, urut naik. Durasi di bawah
  /// langganan terakhir outlet disembunyikan (server juga menolaknya).
  List<PlanProduct> _planProducts(SubscriptionPlan? plan) {
    if (plan == null) return const [];
    final all = [...plan.products]
      ..sort((a, b) => a.durationMonths.compareTo(b.durationMonths));
    final min = context.read<SubscriptionProvider>().minDurationMonths;
    final allowed = all.where((p) => p.durationMonths >= min).toList();
    return allowed.isEmpty ? all : allowed;
  }

  void _pickPlan(SubscriptionPlan plan) {
    setState(() {
      _selectedCode = plan.code;
      final durations = _planProducts(plan).map((p) => p.durationMonths);
      if (durations.isNotEmpty && !durations.contains(_months)) {
        _months = durations.first;
      }
    });
  }

  String _planName(List<SubscriptionPlan> plans, String code) =>
      plans.where((p) => p.code == code).firstOrNull?.nama ?? code;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final multiOutlet = app.outlets.length > 1;
    final outletName = app.outlet?.nama ?? '-';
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
    final products = _planProducts(selected);
    if (products.isNotEmpty &&
        !products.any((p) => p.durationMonths == _months)) {
      _months = products.first.durationMonths;
    }
    final selectedProduct = products
        .where((p) => p.durationMonths == _months)
        .firstOrNull;
    final isCurrentPlan =
        access?.isActive == true && access?.planCode == selected?.code;
    final allFeatures = featureLabels.keys
        .where((f) => plans.any((p) => p.features.contains(f)))
        .toList();

    final price = _lowest(sub, selectedProduct);
    final options = selectedProduct == null
        ? const <_PayOption>[]
        : _options(sub, selectedProduct);
    final String ctaLabel;
    if (!canManage) {
      ctaLabel = 'Tanpa izin';
    } else if (!sub.storeAvailable && !sub.directAvailable) {
      ctaLabel = 'Belum aktif';
    } else if (selectedProduct == null) {
      ctaLabel = 'Pilih durasi';
    } else if (options.isEmpty) {
      ctaLabel = 'Belum tersedia';
    } else {
      ctaLabel = isCurrentPlan ? 'Perpanjang' : 'Beli sekarang';
    }
    final canBuy =
        canManage &&
        selected != null &&
        selectedProduct != null &&
        options.isNotEmpty &&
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
        actions: [
          IconButton(
            tooltip: 'Riwayat',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _MembershipHistoryScreen(
                  history: sub.history,
                  dateFmt: _dateFmt,
                  planName: (code) => _planName(plans, code),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: plans.isEmpty || selected == null
          ? null
          : _CheckoutBar(
              priceLabel: price == null ? null : _rupiah(price),
              pricePrefix: options.map((o) => o.price).toSet().length > 1
                  ? 'Mulai dari'
                  : null,
              planName: selected.nama,
              compareLabel: selectedProduct == null
                  ? null
                  : (() {
                      final c = _compare(sub, selectedProduct);
                      return c == null ? null : _rupiah(c);
                    })(),
              savingPercent: selectedProduct == null
                  ? 0
                  : _savingPercent(sub, selected, selectedProduct),
              perMonthLabel:
                  price == null ||
                      selectedProduct == null ||
                      price < _kRealPrice ||
                      selectedProduct.durationMonths +
                              selectedProduct.bonusMonths <=
                          1
                  ? null
                  : _rupiah(
                      (price /
                              (selectedProduct.durationMonths +
                                  selectedProduct.bonusMonths))
                          .round(),
                    ),
              months: selectedProduct?.durationMonths ?? _months,
              bonusMonths: selectedProduct?.bonusMonths ?? 0,
              label: ctaLabel,
              busy: sub.isPurchasing,
              onPressed: canBuy
                  ? () => _checkout(selected, selectedProduct)
                  : null,
              accent: _toneAccent(tone),
            ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            // Kartu status disembunyikan saat berakhir: pemilih outlet
            // tetap tampil sendiri.
            if (multiOutlet &&
                !(access != null &&
                    (access.status == 'ACTIVE' ||
                        access.status == 'TRIAL'))) ...[
              _OutletBar(
                name: outletName,
                busy: _switching,
                onTap: _switching ? null : _pickOutlet,
              ),
              const SizedBox(height: 10),
            ],
            // Membership berakhir: tanpa banner, langsung fokus ke pilihan paket.
            if (access != null &&
                (access.status == 'ACTIVE' || access.status == 'TRIAL')) ...[
              _StatusCard(
                access: access,
                dateFmt: _dateFmt,
                outletName: multiOutlet ? outletName : null,
                switching: _switching,
                onSwitch: multiOutlet && !_switching ? _pickOutlet : null,
              ),
              const SizedBox(height: 12),
            ],
            if (sub.walletAvailable) ...[
              _WalletCard(
                balance: _rupiah(sub.walletBalance),
                onTap: _openWallet,
              ),
              const SizedBox(height: 12),
            ],
            for (final o in sub.openOrders) ...[
              _OpenOrderCard(
                order: o,
                planName: _planName(plans, o.planCode),
                amountLabel: _rupiah(o.amount),
                onTap: () => _openOrder(o, _planName(plans, o.planCode)),
              ),
              const SizedBox(height: 12),
            ],
            if (sub.isLoading && plans.isEmpty)
              const _PaywallSkeleton()
            else if (plans.isEmpty)
              _InfoBox(text: sub.error ?? 'Paket belum tersedia.')
            else if (selected != null) ...[
              const SizedBox(height: 4),
              const _SectionTitle('Upgrade Paket Anda'),
              const SizedBox(height: 2),
              const Text(
                'Setiap paket punya berbagai pilihan durasi',
                style: TextStyle(fontSize: 13, color: Color(0xFF6B6F76)),
              ),
              const SizedBox(height: 12),
              // Tab dari paket tertinggi: Pro, Business, Basic.
              _PlanTabs(
                plans: plans.reversed.toList(),
                selectedIndex: plans.length - 1 - selectedIndex,
                toneOf: (p) => plans.indexOf(p),
                currentCode: access?.isActive == true ? access?.planCode : null,
                onTap: (i) => _pickPlan(plans[plans.length - 1 - i]),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                // Geser kartu ke kiri/kanan untuk pindah paket (urutan tab).
                behavior: HitTestBehavior.opaque,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 250) return;
                  final tab = plans.length - 1 - selectedIndex;
                  final next = v < 0 ? tab + 1 : tab - 1;
                  if (next < 0 || next >= plans.length) return;
                  _pickPlan(plans[plans.length - 1 - next]);
                },
                child: _PlanHeroCard(
                  plan: selected,
                  tone: tone,
                  isCurrent: isCurrentPlan,
                  priceLabel: price == null ? null : _rupiah(price),
                  pricePrefix: options.map((o) => o.price).toSet().length > 1
                      ? 'Mulai dari'
                      : null,
                  months: selectedProduct?.durationMonths ?? _months,
                  bonusMonths: selectedProduct?.bonusMonths ?? 0,
                  optionCount: products.length,
                ),
              ),
              const SizedBox(height: 14),
              _FeatureList(
                // Kunci per paket: ganti paket = kartu kembali terlipat.
                key: ValueKey('benefit-${selected.code}'),
                plan: selected,
                tone: tone,
                allFeatures: allFeatures,
                highlight: _feature,
              ),
              const SizedBox(height: 22),
              const _SectionTitle('Pilih durasi'),
              if (sub.minDurationMonths > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'Minimal ${sub.minDurationMonths} bulan, mengikuti langganan terakhirmu.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF6B6F76),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              _DurationList(
                choices: [
                  for (final p in products)
                    _DurationChoice(
                      months: p.durationMonths,
                      bonusMonths: p.bonusMonths,
                      price: _lowest(sub, p) == null
                          ? null
                          : _rupiah(_lowest(sub, p)!),
                      perMonth: (_lowest(sub, p) ?? 0) < _kRealPrice
                          ? null
                          : _rupiah(
                              (_lowest(sub, p)! /
                                      (p.durationMonths + p.bonusMonths))
                                  .round(),
                            ),
                      savingPercent: _savingPercent(sub, selected, p),
                      compare: _compare(sub, p) == null
                          ? null
                          : _rupiah(_compare(sub, p)!),
                      badge: p.badge,
                    ),
                ],
                months: _months,
                tone: tone,
                onPick: (m) => setState(() => _months = m),
              ),
              const SizedBox(height: 16),
              _TrustRow(
                storeName: sub.storeAvailable
                    ? (Platform.isIOS ? 'App Store' : 'Google Play')
                    : null,
                duitku: sub.duitkuAvailable,
                manual: sub.manualAvailable,
              ),
              if (sub.storeAvailable && canManage)
                Center(
                  child: TextButton.icon(
                    onPressed: sub.isPurchasing ? null : _restore,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('Pulihkan pembelian'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _PayMethod { wallet, store, duitku, manual }

/// Harga di bawah ini dianggap harga uji (mis. produk store Rp 1), jadi harga
/// per bulan dan persen hemat tidak ditampilkan.
const double _kRealPrice = 1000;

/// Satu metode bayar untuk produk yang dipilih, beserta harganya.
class _PayOption {
  final _PayMethod method;
  final double price;
  final String priceLabel;

  const _PayOption({
    required this.method,
    required this.price,
    required this.priceLabel,
  });
}
