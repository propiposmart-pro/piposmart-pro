import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/addon_provider.dart';
import 'package:piposmart_pro/providers/koin_provider.dart';
import 'package:piposmart_pro/providers/pegawai_provider.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/checkout_aktivasi_screen.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/free_aktivasi_screen.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/pembelian_saya_screen.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/ringkasan_pesanan_screen.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/widgets/aktivasi_banner_widget.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/widgets/bottom_cta_widget.dart';
import 'package:piposmart_pro/screens/settings/aktivasi/widgets/outlet_pro_success_screen.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/data/models/addon_model.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/service/lifecycle_event_service.dart';
import 'dart:math' as math;

class AktivasiAkunScreen extends StatefulWidget {
  const AktivasiAkunScreen({super.key});

  @override
  State<AktivasiAkunScreen> createState() => _AktivasiAkunScreenState();
}

class _AktivasiAkunScreenState extends State<AktivasiAkunScreen> {
  final List<String> _selectedAddonIds = [];
  bool _isInitialCatalogLoading = true;
  bool _activeFeaturesExpanded = false;
  StreamSubscription? _dataUpdateSub;

  void _loadData() async {
    final addonProv = context.read<AddonProvider>();
    final koinProv = context.read<KoinProvider>();
    final pegawaiProv = context.read<PegawaiProvider>();

    try {
      await context.read<AppProvider>().fetchAppData(force: true);
      await koinProv.fetchEconomyConfig();
      await pegawaiProv.fetchEmployees();
      await addonProv.fetchKatalog();
      await addonProv.fetchActiveAddons();
      await addonProv.fetchPendingOrders();
    } finally {
      if (mounted) {
        setState(() => _isInitialCatalogLoading = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LifecycleEventService.track(
        'addon_store_viewed',
        metadata: {'source': 'activation_screen'},
        localCooldown: const Duration(hours: 1),
      );
      _loadData();
    });

    _dataUpdateSub = appEventBus.stream.listen((event) {
      if (event is OutletActivated || event is OutletSwitched) {
        if (mounted) _loadData();
      }
    });
  }

  @override
  void dispose() {
    _dataUpdateSub?.cancel();
    super.dispose();
  }

  String _formatKoin(num value) {
    return '${NumberFormat.decimalPattern('id_ID').format(value)} Koin';
  }

  double _calculateTotalKoin([Iterable<String>? addonIds]) {
    final addonProv = context.read<AddonProvider>();
    double totalKoin = 0;

    for (final id in addonIds ?? _selectedAddonIds) {
      try {
        final addon = addonProv.katalogAddons.firstWhere((a) => a.id == id);
        totalKoin += addon.harga;
      } catch (_) {
        debugPrint('Addon ID $id tidak ditemukan');
      }
    }

    return totalKoin;
  }

  double _calculateTotalRupiah([Iterable<String>? addonIds]) {
    final addonProv = context.read<AddonProvider>();
    final koinProv = context.read<KoinProvider>();
    double totalKoin = 0;

    for (final id in addonIds ?? _selectedAddonIds) {
      try {
        final addon = addonProv.katalogAddons.firstWhere((a) => a.id == id);
        totalKoin += addon.harga;
      } catch (e) {
        debugPrint("Addon ID $id tidak ditemukan");
      }
    }
    return totalKoin * koinProv.pricePerCoin;
  }

  void _toggleAddon(String id) {
    final addonProv = context.read<AddonProvider>();
    final pegawaiProv = context.read<PegawaiProvider>();
    final addon = addonProv.katalogAddons.cast<Addon?>().firstWhere(
      (item) => item?.id == id,
      orElse: () => null,
    );

    final bool needsAddonEmployee =
        addon?.link == 'EXTRA_STAFF' &&
        !pegawaiProv.employees.any((employee) => employee.type == 'addon');

    if (needsAddonEmployee) {
      CustomToast.show(
        context,
        message:
            'Extra Slot Pegawai baru diperlukan saat kuota gratis sudah penuh.',
        isError: true,
      );
      return;
    }

    setState(() {
      if (_selectedAddonIds.contains(id)) {
        _selectedAddonIds.remove(id);
      } else {
        _selectedAddonIds.add(id);
      }
    });
  }

  Future<void> _handleCheckoutAddon() async {
    if (_selectedAddonIds.isEmpty) return;
    final addonProv = context.read<AddonProvider>();
    final koinProv = context.read<KoinProvider>();
    final checkoutAddonIds = List<String>.from(_selectedAddonIds);

    final selectedItems = addonProv.katalogAddons
        .where((a) => checkoutAddonIds.contains(a.id))
        .map((a) {
          final bool isActive = addonProv.activeAddons.any(
            (active) => active.addonId == a.id,
          );
          final bool wasPreviouslyActivated = addonProv.addonEntitlements.any(
            (entitlement) => entitlement.addonId == a.id,
          );
          return {
            'id': a.id,
            'name': isActive
                ? 'Perpanjang ${a.nama}'
                : wasPreviouslyActivated
                ? 'Aktifkan Kembali ${a.nama}'
                : a.nama,
            'price': (a.harga * koinProv.pricePerCoin).toInt(),
          };
        })
        .toList();

    final purchased = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (context) => RingkasanPesananScreen(
          items: selectedItems,
          total: _calculateTotalRupiah(checkoutAddonIds).toInt(),
          addonIds: List<String>.from(checkoutAddonIds),
          isAktivasiOnly: false,
        ),
      ),
    );
    if (purchased == true && mounted) {
      setState(() {
        _selectedAddonIds.clear();
      });
    }
  }

  Future<void> _renewAddon(ActiveAddon active, String addonName) async {
    await _startSingleAddonCheckout(active, addonName, reactivate: false);
  }

  Future<void> _reactivateAddon(ActiveAddon active, String addonName) async {
    await _startSingleAddonCheckout(active, addonName, reactivate: true);
  }

  Future<void> _startSingleAddonCheckout(
    ActiveAddon active,
    String addonName, {
    required bool reactivate,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          reactivate ? 'Aktifkan Kembali Add-on?' : 'Perpanjang Add-on?',
        ),
        content: Text(
          reactivate
              ? '$addonName sudah berakhir dan akan diaktifkan kembali. Add-on lain tidak akan ikut dipilih.'
              : 'Masa aktif $addonName akan diperpanjang. Add-on lain tidak akan ikut dipilih.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('BATAL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(reactivate ? 'AKTIFKAN KEMBALI' : 'PERPANJANG'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _selectedAddonIds
        ..clear()
        ..add(active.addonId);
    });
    await _handleCheckoutAddon();
  }

  List<ActiveAddon> _expiredEntitlements(AddonProvider provider) {
    final latestByFeature = <String, ActiveAddon>{};
    final sorted = [...provider.addonEntitlements]
      ..sort((a, b) => b.berakhir.compareTo(a.berakhir));
    for (final entitlement in sorted) {
      final key = '${entitlement.addonId}|${entitlement.targetId ?? ''}';
      latestByFeature.putIfAbsent(key, () => entitlement);
    }
    return latestByFeature.values
        .where((entitlement) => entitlement.isExpired)
        .toList();
  }

  void _handleAktivasiOutlet() {
    final addonProv = context.read<AddonProvider>();
    final koinProv = context.read<KoinProvider>();

    // ✅ FIX: Cek PENDING & PENDING_VALIDATION biar gak double order
    final pendingAktivasi = addonProv.pendingOrders.any(
      (order) =>
          order.id.startsWith("PRO-") &&
          (order.status == "PENDING" || order.status == "PENDING_VALIDATION"),
    );

    if (pendingAktivasi) {
      CustomToast.show(
        context,
        message: "Ada pesanan aktivasi yang sedang diproses.",
        isError: true,
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PembelianSayaScreen()),
      );
      return;
    }

    final destination = koinProv.isActivationFree
        ? const FreeAktivasiScreen()
        : CheckoutAktivasiScreen(
            hargaNormal: koinProv.activationFee,
            diskonPersen: koinProv.activationDiscount,
            hargaFinal: koinProv.totalAktivasiPRO,
          );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appProv = context.watch<AppProvider>();
    final addonProv = context.watch<AddonProvider>();
    final koinProv = context.watch<KoinProvider>();
    final expiredEntitlements = _expiredEntitlements(addonProv);
    final outlet = appProv.outlet;
    final showCatalogSkeleton =
        (_isInitialCatalogLoading || addonProv.isLoading) &&
        addonProv.katalogAddons.isEmpty;

    bool isPro = outlet?.activatedAt != null;

    // ✅ FIX: Trigger is pending mencakup proses validasi struk
    bool hasPendingPRO = addonProv.pendingOrders.any(
      (o) =>
          o.id.startsWith("PRO-") &&
          (o.status == "PENDING" || o.status == "PENDING_VALIDATION"),
    );

    String statusAkunText = "Memuat...";
    if (outlet != null) {
      final trialDaysLeft = math.max(
        0,
        outlet.trialExpiresAt.difference(DateTime.now()).inDays,
      );
      if (isPro) {
        statusAkunText = "PRO Permanen";
      } else if (trialDaysLeft == 0) {
        statusAkunText = "Trial Habis";
      } else {
        statusAkunText = "$trialDaysLeft Hari Trial";
      }
    }

    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: Color(0xFF2C3E50),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Aktivasi Akun',
          style: TextStyle(color: Color(0xFF2C3E50), fontSize: 16),
        ),
      ),
      body:
          (_isInitialCatalogLoading &&
              addonProv.katalogAddons.isEmpty &&
              outlet == null)
          ? const ActivationPageSkeleton()
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => addonProv.refreshData(),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AktivasiBannerWidget(
                            isPro: isPro,
                            masaAktif: statusAkunText,
                            hasPending: hasPendingPRO,
                            isFree: koinProv.isActivationFree,
                            onProTap: isPro
                                ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const OutletProSuccessScreen(),
                                    ),
                                  )
                                : null,
                            onAktifkan: isPro
                                ? () {}
                                : (hasPendingPRO
                                      ? () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const PembelianSayaScreen(),
                                          ),
                                        )
                                      : _handleAktivasiOutlet),
                          ),
                          const SizedBox(height: 16),

                          if (addonProv.activeAddons.isNotEmpty)
                            _buildCollapsibleActiveFeatures(addonProv),

                          if (expiredEntitlements.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _buildExpiredFeatures(
                              expiredEntitlements,
                              addonProv.katalogAddons,
                            ),
                          ],

                          const SizedBox(height: 24),
                          _buildSectionHeader(
                            title: 'Katalog Fitur Tambahan',
                            onRiwayatTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PembelianSayaScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (showCatalogSkeleton)
                            const _AddonCatalogSkeleton()
                          else if (addonProv.katalogAddons.isEmpty)
                            _buildEmptyAddonState()
                          else
                            ...addonProv.katalogAddons.map((addon) {
                              final bool isActive = addonProv.activeAddons.any(
                                (a) => a.addonId == addon.id,
                              );
                              final bool isExpired =
                                  !isActive &&
                                  expiredEntitlements.any(
                                    (item) => item.addonId == addon.id,
                                  );
                              return _buildKatalogItem(
                                addon,
                                isPro,
                                isActive,
                                isExpired,
                              );
                            }),

                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ),
                ),
                BottomCtaWidget(
                  totalFormatted: _formatKoin(_calculateTotalKoin()),
                  totalLabel: 'Total Koin',
                  onPressed: _selectedAddonIds.isEmpty
                      ? null
                      : _handleCheckoutAddon,
                ),
              ],
            ),
    );
  }

  // --- UI COMPONENTS TETAP SAMA ---
  Widget _buildCollapsibleActiveFeatures(AddonProvider addonProv) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF1F3F5)),
        ),
        child: ExpansionTile(
          initiallyExpanded: false,
          onExpansionChanged: (v) =>
              setState(() => _activeFeaturesExpanded = v),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F8EF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: Color(0xFF27AE60),
              size: 18,
            ),
          ),
          title: const Text(
            "Fitur Aktif",
            style: TextStyle(fontSize: 14, color: Color(0xFF2C3E50)),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "${addonProv.activeAddons.length}",
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _activeFeaturesExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF95A5A6),
                  size: 22,
                ),
              ),
            ],
          ),
          children: [
            const Divider(height: 1, color: Color(0xFFF1F3F5)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: addonProv.activeAddons
                    .map(
                      (active) => _buildActiveAddonCard(
                        active,
                        addonProv.katalogAddons,
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveAddonCard(ActiveAddon active, List<Addon> katalog) {
    final startAt = active.mulai;
    final expiry = active.berakhir;
    final createdAt = active.createdAt;
    final isExpiredSoon = expiry.difference(DateTime.now()).inDays < 3;

    String addonName = active.detail?.nama ?? "";
    if (addonName.isEmpty) {
      try {
        addonName = katalog.firstWhere((a) => a.id == active.addonId).nama;
      } catch (_) {
        addonName = "Fitur Aktif";
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isExpiredSoon ? Colors.orange.shade200 : Colors.transparent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  addonName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF2C3E50),
                  ),
                ),
              ),
              if (active.targetId != null && active.targetId!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Text(
                    active.targetId!,
                    style: const TextStyle(fontSize: 9, color: Colors.blueGrey),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.shopping_cart_outlined,
                size: 12,
                color: Colors.grey,
              ),
              const SizedBox(width: 6),
              Text(
                "Dibeli: ${DateFormat('dd MMM yyyy, HH:mm').format(createdAt)}",
                style: const TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.history_toggle_off_rounded,
                size: 12,
                color: Colors.grey,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  "${DateFormat('dd MMM').format(startAt)} s/d ${DateFormat('dd MMM yyyy').format(expiry)}",
                  style: TextStyle(
                    fontSize: 10,
                    color: isExpiredSoon
                        ? Colors.orange[800]
                        : Colors.blueGrey[700],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _renewAddon(active, addonName),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.primary,
                side: const BorderSide(color: AppPalette.primaryBorder),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text(
                'PERPANJANG',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpiredFeatures(List<ActiveAddon> expired, List<Addon> katalog) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFD8A8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE8CC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.history_toggle_off_rounded,
                  size: 18,
                  color: Color(0xFFE67700),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perlu Diperpanjang',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2C3E50),
                      ),
                    ),
                    Text(
                      'Masa aktif fitur berikut sudah habis.',
                      style: TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE67700),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${expired.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...expired.map((entitlement) {
            var name = entitlement.detail?.nama ?? '';
            if (name.isEmpty) {
              name =
                  katalog
                      .cast<Addon?>()
                      .firstWhere(
                        (addon) => addon?.id == entitlement.addonId,
                        orElse: () => null,
                      )
                      ?.nama ??
                  'Add-on';
            }
            return Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFFFFE8CC)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 19,
                    color: Color(0xFFE67700),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Berakhir ${DateFormat('dd MMM yyyy').format(entitlement.berakhir)}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFFE67700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _reactivateAddon(entitlement, name),
                    child: const Text(
                      'AKTIFKAN KEMBALI',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildKatalogItem(
    Addon addon,
    bool isPro,
    bool isActive,
    bool isExpired,
  ) {
    final pegawaiProv = context.watch<PegawaiProvider>();
    bool isSelected = _selectedAddonIds.contains(addon.id);
    final bool isExtraStaff = addon.link == 'EXTRA_STAFF';
    final bool hasAddonEmployee = pegawaiProv.employees.any(
      (employee) => employee.type == 'addon',
    );
    final bool canSelectAddon = !isExtraStaff || hasAddonEmployee;
    final bool isEnabled = canSelectAddon;

    return Opacity(
      opacity: isEnabled ? 1.0 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? AppPalette.primary : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ListTile(
          onTap: isEnabled ? () => _toggleAddon(addon.id) : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.extension_rounded,
              color: AppPalette.primary,
              size: 22,
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(addon.nama, style: const TextStyle(fontSize: 14)),
              if (isActive)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F8EF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'AKTIF · BISA DIPERPANJANG',
                    style: TextStyle(color: Color(0xFF27AE60), fontSize: 8),
                  ),
                ),
              if (isExpired)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8CC),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'MASA AKTIF HABIS',
                    style: TextStyle(color: Color(0xFFE67700), fontSize: 8),
                  ),
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              isExtraStaff && !hasAddonEmployee
                  ? "Baru diperlukan saat kuota pegawai gratis sudah penuh."
                  : addon.keterangan,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppPalette.primary.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _formatKoin(addon.harga),
              style: const TextStyle(
                color: AppPalette.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyAddonState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 40),
          Icon(
            Icons.inventory_2_outlined,
            size: 60,
            color: Colors.grey.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          const Text(
            "Belum ada add-on tersedia",
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required VoidCallback onRiwayatTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 13, color: Color(0xFF2C3E50)),
        ),
        GestureDetector(
          onTap: onRiwayatTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppPalette.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                Text(
                  'Riwayat',
                  style: TextStyle(color: Colors.white, fontSize: 11),
                ),
                SizedBox(width: 4),
                Icon(Icons.history, size: 14, color: Colors.white),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AddonCatalogSkeleton extends StatelessWidget {
  const _AddonCatalogSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Column(
        children: List.generate(
          4,
          (_) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeletonBox(width: 42, height: 42, radius: 12),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSkeletonBox(width: 150, height: 15, radius: 8),
                      SizedBox(height: 10),
                      AppSkeletonBox(height: 11, radius: 99),
                      SizedBox(height: 8),
                      AppSkeletonBox(width: 96, height: 11, radius: 99),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AppSkeletonBox(width: 76, height: 14, radius: 8),
                    SizedBox(height: 8),
                    AppSkeletonBox(width: 54, height: 10, radius: 99),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
