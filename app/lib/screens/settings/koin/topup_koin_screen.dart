import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:io';
import 'dart:async';

import 'package:piposmart_pro/core/events/app_events.dart';
import 'package:piposmart_pro/core/service/lifecycle_event_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_provider.dart';
import '../../../providers/iap_provider.dart';
import '../../../providers/koin_provider.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'bank_selection_screen.dart';
import 'detail_topup_screen.dart';
import 'koin_topup_success_screen.dart';
import 'topup_history_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class TopupKoinScreen extends StatefulWidget {
  const TopupKoinScreen({super.key});

  @override
  State<TopupKoinScreen> createState() => _TopupKoinScreenState();
}

class _TopupKoinScreenState extends State<TopupKoinScreen>
    with WidgetsBindingObserver {
  int? _selectedKoin;
  int _packageDiscountPct = 0;

  final ScrollController _scrollController = ScrollController();

  String _selectedMethod = "";
  bool _awaitingIosTopupSuccess = false;
  bool _hasShownIosTopupSuccess = false;
  StreamSubscription? _eventSub;
  Timer? _catalogDebounce;
  bool _socketConnected = false;
  bool _catalogRefreshing = false;
  bool _catalogRefreshQueued = false;

  void _scheduleCatalogRefresh() {
    _catalogDebounce?.cancel();
    _catalogDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) unawaited(_refreshCatalog());
    });
  }

  Future<void> _refreshCatalog() async {
    if (_catalogRefreshing) {
      _catalogRefreshQueued = true;
      return;
    }
    _catalogRefreshing = true;
    final koin = context.read<KoinProvider>();
    final iap = context.read<IapProvider>();
    try {
      setState(() {
        _selectedKoin = null;
        _packageDiscountPct = 0;
        _selectedMethod = '';
      });
      await Future.wait([
        koin.fetchEconomyConfig(),
        koin.fetchKoinPackages(keepExisting: true),
        if (Platform.isIOS) iap.initializeIosTopupProducts(keepExisting: true),
      ]);
    } finally {
      _catalogRefreshing = false;
      if (mounted && _catalogRefreshQueued) {
        _catalogRefreshQueued = false;
        _scheduleCatalogRefresh();
      }
    }
  }

  void _refreshRealtimeState() {
    unawaited(context.read<KoinProvider>().refreshKoinData());
    unawaited(context.read<AppProvider>().fetchOutletProfile(force: true));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _eventSub = appEventBus.stream.listen((event) {
      if (!mounted) return;
      if (event is CoinCatalogChanged || event is OutletSwitched) {
        _scheduleCatalogRefresh();
      }
      if (event is SocketStatusChanged) {
        if (event.isConnected && !_socketConnected) _scheduleCatalogRefresh();
        _socketConnected = event.isConnected;
      }
      if (event is CoinBalanceChanged ||
          event is TopupSucceeded ||
          event is TopupStatusChanged) {
        _refreshRealtimeState();
      }

      if (!mounted) return;
      final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? false;
      if (event is TopupSucceeded &&
          _awaitingIosTopupSuccess &&
          !_hasShownIosTopupSuccess &&
          mounted &&
          isCurrentRoute) {
        _awaitingIosTopupSuccess = false;
        _hasShownIosTopupSuccess = true;
        _refreshRealtimeState();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => KoinTopupSuccessScreen(
              kind: KoinTopupSuccessKind.completed,
              onPrimary: () => Navigator.of(context).pop(),
            ),
          ),
        );
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LifecycleEventService.track(
        'coin_topup_viewed',
        metadata: {'source': 'coin_topup_screen'},
        localCooldown: const Duration(hours: 1),
      );
      final koinProv = context.read<KoinProvider>();
      koinProv.fetchEconomyConfig();
      koinProv.fetchKoinPackages();
      if (Platform.isIOS) {
        context.read<IapProvider>().initializeIosTopupProducts();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSub?.cancel();
    _catalogDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _scheduleCatalogRefresh();
    }
    if (state == AppLifecycleState.resumed &&
        _awaitingIosTopupSuccess &&
        mounted) {
      context.read<KoinProvider>().refreshKoinData();
    }
  }

  double _calculateGrossPrice(int koin, double basePrice) => koin * basePrice;

  double _calculateFinalPrice(int koin, double basePrice) {
    final gross = _calculateGrossPrice(koin, basePrice);
    return gross - (gross * (_packageDiscountPct / 100));
  }

  String _formatIDR(double amount) => NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);

  String _formatCompactCoin(int amount) =>
      "${NumberFormat.decimalPattern('id_ID').format(amount)} Koin";

  @override
  Widget build(BuildContext context) {
    final koinProv = context.watch<KoinProvider>();
    final iapProv = context.watch<IapProvider>();
    final appProv = context.watch<AppProvider>();
    final double basePrice = koinProv.pricePerCoin;
    final List<Map<String, dynamic>> packages = koinProv.koinPackages;
    final coinStoreProducts = iapProv.coinStoreProducts;
    final bool isIosTopup = Platform.isIOS;

    final selectionAvailable = isIosTopup
        ? coinStoreProducts.any((p) => p.id == _selectedMethod)
        : packages.any((p) => p['jumlah_koin'] == _selectedKoin);
    final int currentKoin = selectionAvailable ? (_selectedKoin ?? 0) : 0;

    double finalPrice = _calculateFinalPrice(currentKoin, basePrice);

    final bool isValidAmount = currentKoin > 0 && !koinProv.isFetchingPackages;

    return AppScaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        toolbarHeight: 58,
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(color: Colors.white),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 18,
          ),
        ),
        title: Image.asset(
          'assets/icons/ic_logo.webp',
          width: 94,
          height: 28,
          fit: BoxFit.contain,
        ),
        centerTitle: true,
        actions: const [SizedBox(width: 56)],
      ),
      body:
          (koinProv.isLoading ||
              (koinProv.isFetchingPackages && packages.isEmpty) ||
              (isIosTopup && iapProv.isLoading && coinStoreProducts.isEmpty))
          ? const KoinTopupSkeleton()
          : SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.only(bottom: 180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (koinProv.isFetchingPackages ||
                      (isIosTopup && iapProv.isLoading))
                    const LinearProgressIndicator(minHeight: 2),
                  _buildTopupHero(balance: appProv.outlet?.koin ?? 0),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: _buildBenefitStrip(isIosTopup),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                "Pilih Paket Top Up",
                                style: TextStyle(
                                  color: AppPalette.ink,
                                  fontSize: 18,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                            ),
                            if ((!isIosTopup &&
                                packages.any(
                                  (p) => (p['discount_pct'] ?? 0) > 0,
                                )))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppPalette.primarySoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.local_fire_department_rounded,
                                      color: AppPalette.primaryDeep,
                                      size: 15,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      "Paket Hemat",
                                      style: TextStyle(
                                        color: AppPalette.primaryDeep,
                                        fontSize: 10,
                                        fontWeight: AppFont.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (isIosTopup &&
                            iapProv.errorMessage != null &&
                            coinStoreProducts.isEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                iapProv.errorMessage!,
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                onPressed: () => context
                                    .read<IapProvider>()
                                    .initializeIosTopupProducts(),
                                child: const Text('Coba muat ulang produk'),
                              ),
                            ],
                          )
                        else if (isIosTopup && coinStoreProducts.isEmpty)
                          const Text(
                            "Tidak ada paket tersedia",
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          )
                        else if (!isIosTopup && koinProv.packagesError != null)
                          Column(
                            children: [
                              Text(koinProv.packagesError!),
                              TextButton(
                                onPressed: koinProv.fetchKoinPackages,
                                child: const Text('Coba muat ulang paket'),
                              ),
                            ],
                          )
                        else if (!isIosTopup && packages.isEmpty)
                          const Text(
                            "Tidak ada paket tersedia",
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final textScale = MediaQuery.textScalerOf(
                                context,
                              ).scale(1);
                              final useSingleColumn =
                                  constraints.maxWidth < 310;
                              final crossAxisCount = useSingleColumn ? 1 : 2;
                              final cardWidth = useSingleColumn
                                  ? constraints.maxWidth
                                  : (constraints.maxWidth - 12) / 2;
                              final cardHeight = useSingleColumn
                                  ? 138.0 + ((textScale - 1).clamp(0, 0.5) * 24)
                                  : (cardWidth < 170 ? 156.0 : 162.0) +
                                        ((textScale - 1).clamp(0, 0.5) * 28);

                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: crossAxisCount,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      mainAxisExtent: cardHeight,
                                    ),
                                itemCount: isIosTopup
                                    ? coinStoreProducts.length
                                    : packages.length,
                                itemBuilder: (context, index) => isIosTopup
                                    ? _buildIosPackageItem(
                                        coinStoreProducts[index],
                                        iapProv,
                                      )
                                    : _buildPackageItem(
                                        packages[index],
                                        basePrice,
                                      ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomSheet: isIosTopup
          ? _buildIosBottomAction(iapProv, appProv, currentKoin)
          : _buildBottomAction(finalPrice, currentKoin, isValidAmount),
    );
  }

  Widget _buildTopupHero({required int balance}) {
    return SizedBox(
      height: 208,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 170,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0.0, 0.5, 1.0],
                  colors: [
                    Color(0xFFFF572A),
                    Color(0xFFFF6B1A),
                    Color(0xFFFFA62E),
                  ],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(30),
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: -70,
                    bottom: -105,
                    child: _heroGlow(230, Colors.white, 0.08),
                  ),
                  Positioned(
                    right: -80,
                    top: -90,
                    child: _heroGlow(260, const Color(0xFFFFE0A6), 0.22),
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            left: 22,
            top: 16,
            right: 180,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Top Up Koin',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 27,
                  letterSpacing: -0.5,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
          ),
          const Positioned(
            left: 22,
            top: 55,
            right: 190,
            child: Text(
              'Isi saldo koin untuk transaksi laundry di Piposmart Pro.',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 1.3,
                fontWeight: AppFont.w500,
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: -8,
            child: Image.asset(
              'assets/images/koin/topup_hero_wallet.webp',
              width: 160,
              height: 160,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: Container(
              height: 72,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF6B1A).withValues(alpha: 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      color: AppPalette.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Image.asset(
                        'assets/images/koin/coin_stack_small.webp',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Saldo Koin Anda',
                          style: TextStyle(
                            color: AppPalette.muted,
                            fontSize: 11,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                        Text(
                          _formatCompactCoin(balance),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppPalette.ink,
                            fontSize: 20,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    color: const Color(0xFFF0E5DF),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TopupHistoryScreen(),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history_rounded,
                              color: AppPalette.primaryDeep,
                              size: 20,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Riwayat\nTop Up',
                              style: TextStyle(
                                color: AppPalette.ink,
                                fontSize: 10.5,
                                height: 1.05,
                                fontWeight: AppFont.w700,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: AppPalette.primaryDeep,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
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

  Widget _heroGlow(double size, Color color, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitStrip(bool isIosTopup) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFE1D2)),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Row(
        children: [
          _buildBenefitItem(Icons.bolt_rounded, 'Proses\nCepat'),
          _benefitDivider(),
          _buildBenefitItem(
            Icons.verified_user_rounded,
            isIosTopup ? 'Aman via\nApp Store' : 'Pembayaran\nAman',
          ),
          _benefitDivider(),
          _buildBenefitItem(
            Icons.support_agent_rounded,
            'Bantuan\nSiap 24 Jam',
          ),
        ],
      ),
    );
  }

  Widget _benefitDivider() =>
      Container(width: 1, height: 28, color: const Color(0xFFEEDDD5));

  Widget _buildBenefitItem(IconData icon, String label) {
    return Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFFFFB000), size: 22),
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 2,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 9.5,
                height: 1.1,
                fontWeight: AppFont.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _packageAsset(int coinAmount) {
    if (coinAmount <= 500) {
      return 'assets/images/koin/coin_stack_small.webp';
    }
    if (coinAmount <= 2000) {
      return 'assets/images/koin/coin_stack_medium.webp';
    }
    return 'assets/images/koin/coin_stack_large.webp';
  }

  Widget _buildPackageItem(Map<String, dynamic> pkg, double basePrice) {
    int koinValue = pkg['jumlah_koin'] ?? 0;
    int discountPct = pkg['discount_pct'] ?? 0;
    bool isSelected = _selectedKoin == koinValue;
    double gross = _calculateGrossPrice(koinValue, basePrice);
    double net = gross * (1 - (discountPct / 100));
    double savedAmount = gross - net;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedKoin = koinValue;
          _packageDiscountPct = discountPct;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppPalette.primary : const Color(0xFFEDEFF3),
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: isSelected
              ? AppShadows.colored(AppPalette.primary)
              : AppShadows.cardSoft,
        ),
        child: Stack(
          children: [
            if (discountPct > 0)
              Positioned(
                top: 0,
                right: 0,
                child: _buildDiscountTag('-$discountPct%'),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          _packageAsset(koinValue),
                          width: 52,
                          height: 52,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _formatCompactCoin(koinValue),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppPalette.ink,
                              fontSize: 15,
                              height: 1.05,
                              fontWeight: AppFont.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (discountPct > 0)
                    Text(
                      _formatIDR(gross),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppPalette.muted,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _formatIDR(net),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppPalette.primaryDeep,
                        fontSize: 13,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  if (discountPct > 0)
                    Padding(
                      padding: EdgeInsets.only(
                        top: 5,
                        right: isSelected ? 27 : 0,
                      ),
                      child: Text(
                        'Hemat ${_formatIDR(savedAmount)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.success,
                          fontSize: 8.5,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (isSelected)
              const Positioned(
                right: 8,
                bottom: 8,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: AppPalette.primary,
                  child: Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIosPackageItem(ProductDetails product, IapProvider iapProv) {
    final backend = iapProv.getBackendProduct(product.id);
    final int coinAmount = backend?.coinAmount ?? 0;
    final bool isSelected = _selectedMethod == product.id;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMethod = product.id;
          _selectedKoin = coinAmount;
          _packageDiscountPct = 0;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppPalette.primary : const Color(0xFFEDEFF3),
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: isSelected
              ? AppShadows.colored(AppPalette.primary)
              : AppShadows.cardSoft,
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Image.asset(
                          _packageAsset(coinAmount),
                          width: 52,
                          height: 52,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _formatCompactCoin(coinAmount),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppPalette.ink,
                              fontSize: 15,
                              height: 1.05,
                              fontWeight: AppFont.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      product.price,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppPalette.primaryDeep,
                        fontSize: 13,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(
                      top: 5,
                      right: isSelected ? 27 : 0,
                    ),
                    child: const Text(
                      'Harga resmi App Store',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: AppFont.w700,
                        color: AppPalette.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Positioned(
                right: 8,
                bottom: 8,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: AppPalette.primary,
                  child: Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountTag(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: const BoxDecoration(
      color: AppPalette.primaryDeep,
      borderRadius: BorderRadius.only(
        topRight: Radius.circular(22),
        bottomLeft: Radius.circular(14),
      ),
    ),
    child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 9)),
  );

  Widget _buildTotalLabel(String value) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showIcon = constraints.maxWidth >= 145;
        return Row(
          children: [
            if (showIcon) ...[
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppPalette.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppPalette.primaryDeep,
                  size: 22,
                ),
              ),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Bayar',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppPalette.muted,
                      fontWeight: AppFont.w600,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 21,
                        color: AppPalette.ink,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBottomAction(double total, int koin, bool isValid) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _buildTotalLabel(_formatIDR(total))),
              const SizedBox(width: 14),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: (total > 0 && isValid)
                      ? () => _handleAndroidTopup(koin, total)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    disabledBackgroundColor: Colors.grey[300],
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                    elevation: 0,
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Lanjutkan",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                        SizedBox(width: 7),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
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

  void _handleAndroidTopup(int koin, double total) async {
    final koinProv = context.read<KoinProvider>();
    await koinProv.fetchKoinPackages();
    if (!mounted) return;
    if (koinProv.packagesError != null ||
        !koinProv.koinPackages.any((p) => p['jumlah_koin'] == koin)) {
      CustomToast.show(
        context,
        message:
            koinProv.packagesError ??
            'Paket tidak tersedia untuk akun ini. Pilih paket dari katalog terbaru.',
      );
      return;
    }
    final activeTopup = koinProv.activeTopups
        .cast<Map<String, dynamic>?>()
        .firstWhere((item) {
          final status = item?['tk_status']?.toString().toLowerCase();
          return status == 'pending' || status == 'challenge';
        }, orElse: () => null);

    if (activeTopup != null) {
      CustomToast.show(
        context,
        message: 'Masih ada tagihan top up yang sedang berjalan.',
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailTopupScreen(topup: activeTopup),
        ),
      );
      return;
    }

    _showPaymentMethod(koin, total);
  }

  Widget _buildIosBottomAction(
    IapProvider iapProv,
    AppProvider appProv,
    int koin,
  ) {
    final selectedProductId = _selectedMethod;
    final selectedStoreProduct = selectedProductId.isEmpty
        ? null
        : iapProv.getStoreProduct(selectedProductId);
    final canBuy =
        selectedStoreProduct != null &&
        !iapProv.isLoading &&
        koin > 0 &&
        appProv.outlet != null &&
        !iapProv.isPurchasing;
    final selectedPrice = selectedStoreProduct?.price ?? "Belum dipilih";

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iapProv.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                iapProv.errorMessage!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 11),
              ),
            ),
          Row(
            children: [
              Expanded(child: _buildTotalLabel(selectedPrice)),
              const SizedBox(width: 12),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: canBuy
                      ? () async {
                          final result = await iapProv.purchaseCoinProduct(
                            productId: selectedStoreProduct.id,
                            outletId: appProv.outlet!.id,
                          );
                          if (!mounted) return;
                          if (result['success'] == true) {
                            _awaitingIosTopupSuccess = true;
                            _hasShownIosTopupSuccess = false;
                            await context
                                .read<KoinProvider>()
                                .refreshKoinData();
                            if (!mounted) return;
                            await context
                                .read<AppProvider>()
                                .fetchOutletProfile(force: true);
                            if (!mounted) return;
                          }
                          CustomToast.show(
                            context,
                            message:
                                result['message']?.toString() ??
                                'Memproses pembelian...',
                          );
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    disabledBackgroundColor: Colors.grey[300],
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                    elevation: 0,
                  ),
                  child: iapProv.isPurchasing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "Lanjutkan",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: AppFont.w700,
                                ),
                              ),
                              SizedBox(width: 7),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (!Platform.isIOS) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: iapProv.isPurchasing
                    ? null
                    : () async {
                        await iapProv.recoverPurchases();
                        if (!mounted) return;
                        CustomToast.show(
                          context,
                          message:
                              'Memeriksa pembelian yang belum tuntas dari App Store...',
                        );
                      },
                icon: const Icon(
                  Icons.restore_rounded,
                  size: 16,
                  color: Color(0xFF8A97A8),
                ),
                label: const Text(
                  'Pulihkan Pembelian',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8A97A8)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // MODAL METHOD (PENTING: resizeToAvoidBottomInset scaffold induk sudah true)
  void _showPaymentMethod(int koin, double total) {
    _selectedMethod = "midtrans";
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final bottomSafeArea = MediaQuery.of(context).padding.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              20 + (bottomSafeArea < 12 ? 12 : bottomSafeArea),
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 28,
                  offset: const Offset(0, -8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min, // Biar fix mengikuti konten
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4E7EC),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Metode Pembayaran",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Otomatis dipilih sebagai default.",
                  style: TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
                const SizedBox(height: 16),
                _buildMethodSelector(
                  title: "QRIS / VA / e-wallet",
                  sub: "Diverifikasi otomatis",
                  icon: Icons.bolt_rounded,
                  color: AppPalette.primary,
                  methodKey: "midtrans",
                  currentSelection: _selectedMethod,
                  badge: "Default",
                  onTap: () =>
                      setModalState(() => _selectedMethod = "midtrans"),
                ),
                const SizedBox(height: 12),
                _buildMethodSelector(
                  title: "Transfer + upload bukti",
                  sub: "Diverifikasi manual",
                  icon: Icons.account_balance_rounded,
                  color: const Color(0xFF2F80ED),
                  methodKey: "transfer",
                  currentSelection: _selectedMethod,
                  onTap: () =>
                      setModalState(() => _selectedMethod = "transfer"),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _selectedMethod.isEmpty
                        ? null
                        : () {
                            Navigator.pop(context);
                            if (_selectedMethod == "midtrans") {
                              _processMidtrans(koin, total);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => BankSelectionScreen(
                                    jumlahKoin: koin,
                                    totalBayar: total,
                                    kodeVoucher: null,
                                  ),
                                ),
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.primaryDeep,
                      disabledBackgroundColor: Colors.grey[300],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      _selectedMethod == "midtrans"
                          ? "Bayar Sekarang"
                          : "Lanjut ke Transfer",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMethodSelector({
    required String title,
    required String sub,
    required IconData icon,
    required Color color,
    required String methodKey,
    required String currentSelection,
    required VoidCallback? onTap,
    String? badge,
    bool isDisabled = false,
  }) {
    bool isSelected = currentSelection == methodKey;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: isDisabled
              ? const Color(0xFFF8F9FA)
              : isSelected
              ? color.withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDisabled
                ? const Color(0xFFE5E7EB)
                : isSelected
                ? color
                : const Color(0xFFF1F3F5),
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDisabled
                    ? Colors.grey.withValues(alpha: 0.08)
                    : color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: isDisabled ? Colors.grey : color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w800,
                            color: isDisabled
                                ? const Color(0xFF98A2B3)
                                : const Color(0xFF243041),
                          ),
                        ),
                      ),
                      if (badge != null && badge.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: AppFont.w700,
                              color: color,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 10,
                      color: isDisabled
                          ? const Color(0xFF98A2B3)
                          : const Color(0xFF7C8896),
                      height: 1.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              isDisabled
                  ? Icons.block_rounded
                  : isSelected
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              color: isDisabled
                  ? const Color(0xFF98A2B3)
                  : isSelected
                  ? color
                  : Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  void _processMidtrans(int koin, double total) async {
    final koinProv = context.read<KoinProvider>();
    final result = await koinProv.requestTopup(
      jumlahKoin: koin,
      nominalBayar: total,
      metodeBayar: "midtrans",
      kodeVoucher: null,
    );
    if (result['success'] == true) {
      final dynamic topupData = result['data']['topup_data'];
      final String? topupId = topupData is Map<String, dynamic>
          ? topupData['tk_id']?.toString()
          : result['data']['tk_id']?.toString();

      if (!mounted) return;

      final Map<String, dynamic> createdTopup = koinProv.allTopups
          .cast<Map<String, dynamic>>()
          .firstWhere(
            (t) => t['tk_id']?.toString() == topupId,
            orElse: () => topupData is Map<String, dynamic>
                ? Map<String, dynamic>.from(topupData)
                : <String, dynamic>{
                    'tk_id': topupId,
                    'tk_jumlah': koin,
                    'tk_total': total,
                    'tk_metode_bayar': 'midtrans',
                    'tk_status': 'pending',
                    'tk_snap_url': result['data']['snap_url'],
                  },
          );

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              DetailTopupScreen(topup: createdTopup, autoLaunchSnapUrl: true),
        ),
      );
    } else {
      if (mounted) CustomToast.show(context, message: result['message']);
    }
  }
}
