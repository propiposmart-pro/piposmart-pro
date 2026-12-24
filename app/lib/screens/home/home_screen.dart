import 'dart:convert';
import 'dart:async';

// lib/screens/home/home_screen.dart

import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/content_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/core/service/fcm_service.dart';
import 'package:piposmart_pro/core/service/lifecycle_event_service.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/app_image_cache.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/screens/home/widgets/custom_buttom_nav.dart';
import 'package:piposmart_pro/screens/home/widgets/home_header.dart';
import 'package:piposmart_pro/screens/home/widgets/membership_expiry_banner.dart';
import 'package:piposmart_pro/screens/home/widgets/promo_slider.dart';
import 'package:piposmart_pro/screens/ringkasan/summary_screen.dart';
import 'package:piposmart_pro/screens/ringkasan/ringkasan_screen.dart';
import 'package:piposmart_pro/screens/status/status_pesanan_screen.dart';
import 'package:piposmart_pro/screens/transaksi/transaksi_screen.dart';
import 'package:piposmart_pro/screens/status/widgets/qr_scanner_screen.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/order_screen.dart';
import 'package:piposmart_pro/screens/settings/setting_screen.dart';
import 'package:flutter/material.dart';
import '../../core/utils/auth_storage.dart';
import '../status/detail/detail_orderan_sereen.dart';

import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widgets/summary_card.dart';
import 'widgets/operational_grid.dart';
import 'widgets/tutorial/first_home_tutorial_overlay.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _headerKey = GlobalKey();
  final _incomeKey = GlobalKey();
  final _operationalKey = GlobalKey();
  final _fabKey = GlobalKey();
  final _navKey = GlobalKey();
  static const _homeTabIndex = 0;
  static const _accountTabIndex = 3;
  int _currentIndex = 0;
  // Naik setiap kembali ke Beranda dari Transaksi, agar Transaksi mulai dari awal.
  int _transaksiSession = 0;
  bool _showFirstTutorial = false;
  bool _didWarmSecondaryAssets = false;
  final ScrollController _scrollController = ScrollController();
  bool _headerPinned = false;
  Timer? _summaryTimer;

  void _onHomeScroll() {
    if (!mounted || !_scrollController.hasClients) return;
    final pinned = _scrollController.offset > 48;
    if (pinned != _headerPinned) setState(() => _headerPinned = pinned);
  }

  @override
  void dispose() {
    _summaryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_onHomeScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onHomeScroll);
    // Pengaman: angka beranda diambil ulang berkala selama tab beranda aktif,
    // jika event realtime (socket) dari transaksi atau pelunasan terlewat.
    _summaryTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || _currentIndex != _homeTabIndex) return;
      context.read<AppProvider>().fetchDashboardSummary(forceRefresh: true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = context.read<AuthProvider>();
      if (auth.actorType == 'pegawai') {
        await auth.silentRefreshToken(onlyIfStale: true);
        if (!mounted) return;
      }
      // Owner: ambil data akun terbaru (termasuk foto) saat beranda dibuka,
      // supaya avatar di beranda tidak menunggu halaman profil dibuka dulu.
      if (auth.actorType == 'user') {
        await auth.getMe();
        if (!mounted) return;
      }
      final appProv = context.read<AppProvider>();
      final contentProv = context.read<ContentProvider>();

      appProv.setContext(context);
      // Data outlet dan konten dimuat bersamaan, tidak berurutan.
      await Future.wait([
        if (appProv.outlet == null || appProv.summaryData == null)
          appProv.fetchAppData(),
        if (contentProv.items.isEmpty) contentProv.fetchContent(),
      ]);
      if (!mounted) return;
      LifecycleEventService.track(
        'app_opened',
        metadata: {'source': 'home'},
        localCooldown: const Duration(hours: 6),
      );
      // Izin notifikasi tidak menahan tampilan beranda.
      unawaited(
        FCMService.ensureNotificationReadiness(
          context: context,
          promptIfNeeded: true,
          reason: 'home_entry',
        ),
      );
      if (!mounted) return;
      AppImageCache.warmNetworkImages(context, [
        ...contentProv.promos
            .take(4)
            .map(
              (item) =>
                  ApiClient.resolveImageVariantUrl(item.imageUrl, width: 720),
            ),
        ...contentProv.infos
            .take(4)
            .map(
              (item) =>
                  ApiClient.resolveImageVariantUrl(item.imageUrl, width: 720),
            ),
      ]);
      await _maybeStartFirstTutorial();
      if (!mounted || _showFirstTutorial) return;
      await MembershipExpiryDialog.showIfNeeded(context);
    });
  }

  Future<void> _maybeStartFirstTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getBool('pending_first_home_tutorial') ?? false;
    final completed = prefs.getBool('first_home_tutorial_done') ?? false;
    if (!mounted || (completed && !pending)) return;

    setState(() {
      _currentIndex = 0;
      _showFirstTutorial = true;
    });
  }

  Future<void> _completeFirstTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('first_home_tutorial_done', true);
    await prefs.remove('pending_first_home_tutorial');
    if (!mounted) return;
    setState(() => _showFirstTutorial = false);
  }

  List<TutorialStepData> get _tutorialSteps => [
    TutorialStepData(
      targetKey: _headerKey,
      icon: Icons.storefront_rounded,
      title: 'Profil akun kamu',
      description:
          'Di sini kamu bisa melihat nama owner dan outlet yang sedang aktif, serta membuka notifikasi penting dari Piposmart Pro.',
    ),
    TutorialStepData(
      targetKey: _incomeKey,
      icon: Icons.insights_rounded,
      title: 'Ringkasan hari ini',
      description:
          'Pantau penjualan, pendapatan bersih, dan pendapatan kotor hari ini dalam satu ringkasan yang diperbarui otomatis.',
    ),
    TutorialStepData(
      targetKey: _operationalKey,
      icon: Icons.grid_view_rounded,
      title: 'Menu operasional',
      description:
          'Akses menu utama dari sini: pesanan, layanan, pelanggan, karyawan, outlet, pengeluaran, dan laporan. Menu lainnya ada di menu Lainnya.',
    ),
    TutorialStepData(
      targetKey: _fabKey,
      icon: Icons.qr_code_scanner_rounded,
      title: 'Scan QR nota',
      description:
          'Pindai QR di nota untuk langsung membuka status pesanan. Untuk membuat pesanan baru, pakai menu Pesanan di Menu Utama.',
    ),
    TutorialStepData(
      targetKey: _navKey,
      icon: Icons.touch_app_rounded,
      title: 'Navigasi utama',
      description:
          'Pindah ke Transaksi, Status, dan Akun dari bawah layar. Selesaikan panduan ini dulu, setelah itu aplikasi siap dipakai.',
    ),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didWarmSecondaryAssets) return;
    _didWarmSecondaryAssets = true;
    AppImageCache.warmSecondaryAssets(context);
  }

  List<Widget> _getPages() {
    return [
      _buildHomeContent(),
      TransaksiScreen(key: ValueKey('trx-$_transaksiSession')),
      const SummaryScreen(),
      const SettingScreen(),
    ];
  }

  /// Mencari satu pesanan berdasarkan kode hasil scan. Mengembalikan null
  /// jika tidak tepat satu hasil, sehingga tab Transaksi yang menangani.
  Future<String?> _findOrderIdByCode(String code) async {
    if (code.isEmpty) return null;
    try {
      final query = Uri(
        queryParameters: {
          'page': '1',
          'limit': '2',
          'date_type': 'created',
          'q': code,
        },
      ).query;
      final res = await ApiClient.getWithCache(
        '/status/orders?$query',
        token: AuthStorage.token,
        timeout: const Duration(seconds: 5),
      );
      final list = jsonDecode(res.body)['data'] as List? ?? const [];
      if (list.length != 1) return null;
      final id = '${(list.first as Map)['tr_id'] ?? ''}';
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  Future<void> _startNewOrder() async {
    // Langganan habis: maksimal 3 transaksi per hari.
    final sub = context.read<SubscriptionProvider>();
    if (sub.access?.isExpired == true) {
      await sub.loadStatus();
      if (!mounted) return;
      if (sub.access?.txRemaining == 0) {
        CustomToast.show(
          context,
          message:
              'Batas ${sub.access!.dailyTxLimit} transaksi hari ini sudah tercapai. '
              'Perpanjang paket untuk transaksi tanpa batas.',
          isError: true,
        );
        return;
      }
    }
    if (!mounted) return;
    final transactionProv = context.read<TransactionProvider>();
    transactionProv.startNewOrder();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OrderScreen()),
    );
    if (mounted) transactionProv.endOrder();
  }

  /// Scan QR nota lalu buka tab Status dengan pesanan yang dipindai.
  Future<void> _scanQr() async {
    if (blockIfSubscriptionExpired(context)) return;
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (result == null || result.isEmpty || !mounted) return;

    // Hasil scan yang tepat satu pesanan langsung membuka detailnya, tanpa
    // singgah di tab Transaksi.
    final code = decodeScannedNotaCode(result);
    final orderId = await _findOrderIdByCode(code);
    if (!mounted) return;
    if (orderId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailPesananScreen(transactionId: orderId),
        ),
      );
      return;
    }

    setState(() => _currentIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      statusScanRequest.value = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = _getPages();
    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppPalette.surface,
          resizeToAvoidBottomInset: false,
          // extendBody: body sampai tepi bawah agar Menu Lainnya bisa muncul
          // dari belakang navbar dan tetap menerima sentuhan.
          extendBody: true,
          body: Stack(
            children: [
              // Isi halaman berhenti di atas navbar agar tidak tertutup saat digulir.
              Padding(
                padding: EdgeInsets.only(bottom: navBarHeight(context)),
                child: IndexedStack(
                  index: _currentIndex.clamp(0, pages.length - 1),
                  children: [
                    for (var index = 0; index < pages.length; index++)
                      _LazyIndexedPage(
                        active: index == _currentIndex,
                        child: pages[index],
                      ),
                  ],
                ),
              ),
              const MenuLainnyaLayer(),
            ],
          ),
          floatingActionButton: SizedBox(
            key: _fabKey,
            width: 62,
            height: 62,
            child: FloatingActionButton(
              onPressed: _scanQr,
              backgroundColor: AppPalette.primary,
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              disabledElevation: 0,
              shape: const CircleBorder(
                side: BorderSide(color: Colors.white, width: 4),
              ),
              child: Image.asset(
                'assets/asset_piposmartPro/icons/nav/nav_scan.webp',
                width: 28,
                height: 28,
                color: Colors.white,
                colorBlendMode: BlendMode.srcIn,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          floatingActionButtonLocation: const _DockedAboveBarLocation(),
          bottomNavigationBar: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomBottomNav(
                currentIndex: _currentIndex,
                onTap: (index) {
                  // Menu Lainnya ikut turun saat tab navbar ditekan.
                  MenuLainnyaController.close();
                  // Beranda, Transaksi, Status, dan Akun tetap bisa dibuka
                  // saat trial atau paket langganan sudah habis.
                  if (index != _homeTabIndex &&
                      index != 1 &&
                      index != 2 &&
                      index != _accountTabIndex &&
                      blockIfSubscriptionExpired(context)) {
                    return;
                  }
                  setState(() {
                    if (index == 0 && _currentIndex == 1) {
                      _transaksiSession++;
                    }
                    _currentIndex = index;
                  });
                },
              ),
              // Area sorot panduan mencakup tombol Scan QR yang menjorok ke
              // atas bar, supaya tidak tertutup redup saat panduan tampil.
              Positioned(
                left: 0,
                right: 0,
                top: -44,
                bottom: 0,
                child: IgnorePointer(
                  key: _navKey,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
        if (_showFirstTutorial)
          FirstHomeTutorialOverlay(
            steps: _tutorialSteps,
            onCompleted: _completeFirstTutorial,
          ),
      ],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _currentIndex == 0 &&
        !_showFirstTutorial &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      FCMService.ensureNotificationReadiness(
        context: context,
        reason: 'home_resume',
      );
    }
  }

  Widget _buildHomeContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Phone-first: di tablet konten dikunci selebar ponsel & di tengah.
        final isTablet = constraints.maxWidth > 600;
        final contentWidth = isTablet ? 500.0 : constraints.maxWidth;

        return ColoredBox(
          color: AppPalette.surface,
          child: Stack(
            children: [
              RefreshIndicator(
                color: AppPalette.primary,
                backgroundColor: Colors.white,
                onRefresh: () async {
                  await Future.wait([
                    context.read<AppProvider>().fetchAppData(force: true),
                    context.read<ContentProvider>().fetchContent(),
                  ]);
                },
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const ClampingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  child: Stack(
                    children: [
                      // Latar marun di belakang header & awal kartu putih.
                      Container(
                        constraints: BoxConstraints(
                          minHeight: 260 + MediaQuery.of(context).padding.top,
                        ),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppPalette.primaryDeep,
                              AppPalette.primary,
                            ],
                          ),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(28),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Center(
                          child: SizedBox(
                            width: contentWidth,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 12),
                                KeyedSubtree(
                                  key: _headerKey,
                                  child: const HomeHeader(),
                                ),
                                const SizedBox(height: 16),
                                const HomeGreetingCard(),
                                const SizedBox(height: 12),
                                _HomeSection(
                                  child: KeyedSubtree(
                                    key: _incomeKey,
                                    child: SummaryCard(
                                      onOpenSummary: () {
                                        if (!context
                                            .read<AuthProvider>()
                                            .canReadSalesSummary) {
                                          CustomToast.show(
                                            context,
                                            message:
                                                "Otorisasi Ringkasan Penjualan tidak diberikan.",
                                            isError: true,
                                          );
                                          return;
                                        }
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const RingkasanScreen(),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _HomeSection(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    10,
                                    12,
                                    8,
                                  ),
                                  child: KeyedSubtree(
                                    key: _operationalKey,
                                    child: OperationalGrid(
                                      onNewOrder: _startNewOrder,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (context
                                    .watch<ContentProvider>()
                                    .promos
                                    .isNotEmpty)
                                  const _HomeSection(
                                    padding: EdgeInsets.fromLTRB(0, 18, 0, 16),
                                    child: PromoSlider(),
                                  ),
                                const SizedBox(height: 110),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_headerPinned)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _PinnedHomeHeader(contentWidth: contentWidth),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Menunda pembuatan tab sampai tab tersebut benar-benar dibuka, tetapi tetap
/// mempertahankan state halaman setelah pengguna berpindah tab.
class _LazyIndexedPage extends StatefulWidget {
  final bool active;
  final Widget child;

  const _LazyIndexedPage({required this.active, required this.child});

  @override
  State<_LazyIndexedPage> createState() => _LazyIndexedPageState();
}

class _LazyIndexedPageState extends State<_LazyIndexedPage> {
  Widget? _loadedChild;

  @override
  void initState() {
    super.initState();
    if (widget.active) _loadedChild = widget.child;
  }

  @override
  void didUpdateWidget(covariant _LazyIndexedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active || _loadedChild != null) {
      _loadedChild = widget.child;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _loadedChild ?? const SizedBox.shrink();
  }
}

/// Header merah yang tetap di atas saat halaman beranda di-scroll.
class _PinnedHomeHeader extends StatelessWidget {
  final double contentWidth;
  const _PinnedHomeHeader({required this.contentWidth});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        bottom: 6,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppPalette.primaryDeep, AppPalette.primary],
        ),
      ),
      child: Center(
        child: SizedBox(width: contentWidth, child: const HomeHeader()),
      ),
    );
  }
}

class _HomeSection extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _HomeSection({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 18),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.cardSoft,
      ),
      child: child,
    );
  }
}

/// Tombol Scan QR tetap menempel di tepi atas navbar, walau ada bottom sheet
/// Menu Lainnya. Bawaan centerDocked ikut naik sebesar tinggi sheet.
class _DockedAboveBarLocation extends FloatingActionButtonLocation {
  const _DockedAboveBarLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    // contentBottom sudah berada di tepi atas navbar, dan tidak dipengaruhi sheet.
    final double barTop = geometry.contentBottom;
    final double x =
        (geometry.scaffoldSize.width -
            geometry.floatingActionButtonSize.width) /
        2;
    // Tombol sedikit diturunkan agar tidak terlalu naik di atas navbar.
    const double dropBelowBarTop = 14;
    final double y =
        barTop - geometry.floatingActionButtonSize.height / 2 + dropBelowBarTop;
    return Offset(x, y);
  }
}
