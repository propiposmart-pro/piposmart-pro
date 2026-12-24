import 'package:flutter/rendering.dart';
import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'custom_buttom_nav.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import 'package:piposmart_pro/core/utils/subscription_guard.dart';
import '../../../shared/widgets/app_asset_image.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

const _pp = 'assets/asset_piposmartPro';
const _dotsIcon = '$_pp/icons/icon_more_dots.webp';

/// Satu menu beranda. [route] dipakai bila [onTap] kosong.
class _HomeMenu {
  final String label;
  final String icon;
  final String? route;
  final VoidCallback? onTap;
  final bool hasAccess;

  /// Menu yang tetap bisa dibuka saat langganan habis (sheet "Lainnya",
  /// Membership, Tutorial, Pusat Bantuan). Item layanan lain tetap dikunci.
  final bool subscriptionExempt;

  const _HomeMenu({
    required this.label,
    required this.icon,
    this.route,
    this.onTap,
    this.hasAccess = true,
    this.subscriptionExempt = false,
  });
}

/// Grid "Menu Utama" (4×2). Menu ke-8 "Lainnya" membuka sheet berisi menu
/// tambahan. [onNewOrder] menjalankan alur buat pesanan baru.
class OperationalGrid extends StatelessWidget {
  final VoidCallback onNewOrder;
  const OperationalGrid({super.key, required this.onNewOrder});

  static bool _canReadServices(AuthProvider auth) => const [
    'layanan',
    'parfum',
    'item',
    'diskon',
  ].any((module) => auth.canAccess(module, 'read'));

  List<_HomeMenu> _extraMenus(AuthProvider auth) => [
    _HomeMenu(
      label: 'Inventory',
      icon: '$_pp/icons/icon_inventory.webp',
      route: '/item-list',
      hasAccess: auth.canAccess('inventory', 'read'),
    ),
    _HomeMenu(
      label: 'Absensi & Payroll',
      icon: '$_pp/illustrations/illustration_employee.webp',
      route: '/pegawai-list',
      hasAccess:
          auth.actorType == 'pegawai' ||
          auth.isOwnerOrAdmin ||
          auth.canAccess('pegawai', 'read'),
    ),
    _HomeMenu(
      label: 'Membership',
      icon: '$_pp/status/badge_reward.webp',
      route: '/membership',
      hasAccess: auth.canReadMembership,
      subscriptionExempt: true,
    ),
    _HomeMenu(
      label: 'Pusat Bantuan',
      icon: '$_pp/icons/icon_support_24_7.webp',
      route: '/pusat-bantuan',
      subscriptionExempt: true,
    ),
    const _HomeMenu(
      label: 'Tutorial',
      icon: '$_pp/icons/icon_tutorial.webp',
      route: '/tutorial',
      subscriptionExempt: true,
    ),
    _HomeMenu(
      label: 'Chat Pipo',
      icon: '$_pp/illustrations/support_cs_agent.webp',
      route: '/support-chat',
      hasAccess: auth.actorType == 'user',
      subscriptionExempt: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    // Siapkan isi Menu Lainnya sejak awal, supaya ikonnya sudah termuat saat
    // sheet pertama kali dibuka dan tidak tersendat di awal animasi.
    final extraMenus = _extraMenus(auth);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final m in extraMenus) {
        precacheImage(AssetImage(m.icon), context);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => MenuLainnyaController._prepare(extraMenus, null),
    );
    final canManageOutlet = auth.isOwnerOrAdmin;

    final menus = [
      _HomeMenu(
        label: 'Pesanan',
        icon: '$_pp/icons/icon_delivery_cart.webp',
        onTap: onNewOrder,
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Layanan',
        icon: '$_pp/icons/menu_layanan.webp',
        route: '/kelola-layanan',
        hasAccess: _canReadServices(auth),
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Pelanggan',
        icon: '$_pp/illustrations/illustration_pelanggan.webp',
        route: '/customer-list',
        hasAccess: auth.canAccess('pelanggan', 'read'),
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Karyawan',
        icon: '$_pp/illustrations/illustration_laundry_worker.webp',
        route: '/pegawai-data',
        hasAccess: canManageOutlet || auth.canAccess('pegawai', 'read'),
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Outlet',
        icon: '$_pp/illustrations/menu_outlet_storefront.webp',
        route: '/manage-outlet',
        hasAccess: canManageOutlet || auth.allOutletAccess,
        // Pindah outlet tetap bisa saat langganan habis.
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Pengeluaran',
        icon: '$_pp/icons/icon_coin_withdrawal.webp',
        route: '/expense-list',
        hasAccess: auth.canAccess('pengeluaran', 'read'),
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Laporan',
        icon: '$_pp/icons/icon_report_search.webp',
        route: '/laporan',
        hasAccess: auth.canReadAnyReport,
        // Halaman daftar laporan tetap bisa dibuka; tile detail tetap
        // memakai guard subscription masing-masing.
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Lainnya',
        icon: _dotsIcon,
        onTap: () => _showMore(context, extraMenus),
        subscriptionExempt: true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Transform.translate(
          offset: const Offset(0, 0),
          child: GridView.count(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisSpacing: 6,
            crossAxisSpacing: 12,
            mainAxisExtent: _menuTileExtent(context),
            children: menus.map((m) => _MenuTile(menu: m)).toList(),
          ),
        ),
      ],
    );
  }

  void _showMore(BuildContext context, List<_HomeMenu> menus) {
    MenuLainnyaController.open(
      context,
      menus.map((m) => _MenuTile(menu: m)).toList(),
    );
  }
}

/// Status Menu Lainnya. Sheet digambar di lapisan bawah navbar pada layar
/// utama, sehingga muncul dari belakang navbar dan navbar tetap di atasnya.
class MenuLainnyaController {
  MenuLainnyaController._();

  static final ValueNotifier<bool> isOpen = ValueNotifier<bool>(false);
  static final ValueNotifier<List<Widget>> items = ValueNotifier<List<Widget>>(
    const [],
  );

  /// Posisi atas sheet di layar, untuk area ketuk-untuk-tutup di atasnya.
  static final ValueNotifier<double?> sheetTop = ValueNotifier<double?>(null);

  static final GlobalKey sheetKey = GlobalKey();

  static OverlayEntry? _dismissEntry;
  static OverlayState? _overlay;

  /// Lepas lapisan ketuk-untuk-tutup saat pindah halaman, supaya tidak
  /// menutupi (dan menelan ketukan di) halaman baru.
  static void _detachDismiss() {
    if (_dismissEntry?.mounted ?? false) _dismissEntry!.remove();
  }

  /// Menyiapkan isi sheet sebelum dibuka, supaya ikon sudah termuat.
  static void _prepare(List<_HomeMenu> menus, VoidCallback? onNavigate) {
    items.value = menus
        .map((m) => _MenuTile(menu: m, beforeNavigate: onNavigate))
        .toList();
  }

  static void open(BuildContext context, List<Widget> menuItems) {
    items.value = menuItems;
    isOpen.value = true;
    // Posisi area ketuk diukur setelah animasi buka selesai (lihat layer).
    sheetTop.value = null;
    if (_dismissEntry != null) return;
    final entry = OverlayEntry(
      builder: (_) => ValueListenableBuilder<double?>(
        valueListenable: sheetTop,
        builder: (_, top, _) => Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top ?? MediaQuery.sizeOf(context).height,
          // Hanya aktif saat beranda yang tampil, supaya tidak pernah
          // menelan ketukan di halaman lain (mis. Inventory, Pusat Bantuan).
          child: _HomeOnlyHitTest(
            isActive: () =>
                context.mounted && (ModalRoute.of(context)?.isCurrent ?? false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: close,
            ),
          ),
        ),
      ),
    );
    _dismissEntry = entry;
    _overlay = Overlay.of(context);
    _overlay!.insert(entry);
  }

  static void close() => isOpen.value = false;

  /// Dipanggil saat halaman menu ditutup (back). Sheet yang masih terbuka
  /// langsung ditampilkan penuh lagi, tanpa animasi.
  static final ValueNotifier<int> returnTick = ValueNotifier<int>(0);
  static void restoreAfterReturn() {
    final entry = _dismissEntry;
    if (isOpen.value && entry != null && !entry.mounted) {
      _overlay?.insert(entry);
    }
    returnTick.value++;
  }

  /// Tutup tanpa animasi, dipakai saat menu dipilih. Animasi tutup tidak
  /// berjalan saat halaman baru menutupi beranda, sehingga sheet bisa tetap
  /// terbuka saat kembali. Karena itu langsung di-reset.
  static bool _instant = false;
  static void closeInstant() {
    _instant = true;
    isOpen.value = false;
  }

  /// Dipanggil layer setelah animasi tutup selesai.
  static void _finishClose() {
    sheetTop.value = null;
    _detachDismiss();
    _dismissEntry = null;
  }

  static void _measureSheet() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = sheetKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      sheetTop.value = box.localToGlobal(Offset.zero).dy;
    });
  }
}

/// Lapisan Menu Lainnya di bawah navbar. Selalu ada di pohon widget agar
/// susunan navbar tidak berubah saat dibuka, sehingga layar tidak berkedip.
class MenuLainnyaLayer extends StatefulWidget {
  const MenuLainnyaLayer({super.key});

  @override
  State<MenuLainnyaLayer> createState() => _MenuLainnyaLayerState();
}

class _MenuLainnyaLayerState extends State<MenuLainnyaLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );

  @override
  void initState() {
    super.initState();
    MenuLainnyaController.isOpen.addListener(_onOpenChanged);
    MenuLainnyaController.returnTick.addListener(_onReturned);
    if (MenuLainnyaController.isOpen.value) _controller.value = 1;
  }

  void _onReturned() {
    if (!MenuLainnyaController.isOpen.value) return;
    _controller.value = 1;
    MenuLainnyaController._measureSheet();
  }

  void _onOpenChanged() {
    if (MenuLainnyaController.isOpen.value) {
      _controller.forward().whenComplete(MenuLainnyaController._measureSheet);
    } else if (MenuLainnyaController._instant) {
      MenuLainnyaController._instant = false;
      _controller.value = 0;
      MenuLainnyaController._finishClose();
    } else {
      _controller.reverse().whenComplete(() {
        if (!MenuLainnyaController.isOpen.value) {
          MenuLainnyaController._finishClose();
        }
      });
    }
  }

  @override
  void dispose() {
    MenuLainnyaController.isOpen.removeListener(_onOpenChanged);
    MenuLainnyaController.returnTick.removeListener(_onReturned);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final navHeight = navBarHeight(context);
    return Positioned(
      left: 0,
      right: 0,
      top: -screenHeight,
      bottom: 0,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final eased = Curves.easeOut.transform(t);
          return IgnorePointer(
            ignoring: t == 0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: MenuLainnyaController.close,
                    child: ColoredBox(
                      color: Color(0x66000000).withValues(alpha: 0.4 * eased),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Transform.translate(
                    offset: Offset(0, (1 - eased) * 420),
                    child: GestureDetector(
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) > 300) {
                          MenuLainnyaController.close();
                        }
                      },
                      child: Material(
                        key: MenuLainnyaController.sheetKey,
                        color: Colors.white,
                        elevation: 8,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        child: Padding(
                          // Ruang di bawah agar baris terakhir tidak tertutup
                          // tombol Scan QR yang menjorok ke atas navbar.
                          padding: EdgeInsets.only(
                            top: 12,
                            bottom: navHeight + 64,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDDE2E8),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 20,
                                  right: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Menu Lainnya',
                                        style: TextStyle(
                                          fontSize: AppFont.size(16),
                                          fontWeight: AppFont.w700,
                                          color: AppPalette.ink,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: ValueListenableBuilder<List<Widget>>(
                                  valueListenable: MenuLainnyaController.items,
                                  builder: (context, menuItems, _) =>
                                      GridView.count(
                                        shrinkWrap: true,
                                        padding: EdgeInsets.zero,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        // Sama dengan grid Menu Utama (4 kolom).
                                        crossAxisCount: 4,
                                        mainAxisSpacing: 6,
                                        crossAxisSpacing: 12,
                                        mainAxisExtent: _menuTileExtent(
                                          context,
                                        ),
                                        children: menuItems,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
}

class _MenuTile extends StatelessWidget {
  final _HomeMenu menu;
  final VoidCallback? beforeNavigate;

  const _MenuTile({required this.menu, this.beforeNavigate});

  static const double _iconBox = 66;
  static const double _labelHeight = 36;

  void _handleTap(BuildContext context) {
    if (!menu.hasAccess) {
      CustomToast.show(
        context,
        message: 'Akses ${menu.label} belum diberikan untuk akun ini.',
        isError: true,
      );
      return;
    }
    if (!menu.subscriptionExempt && blockIfSubscriptionExpired(context)) {
      return;
    }
    if (menu.onTap != null) {
      menu.onTap!();
    } else if (menu.route != null) {
      MenuLainnyaController._detachDismiss();
      Navigator.pushNamed(
        context,
        menu.route!,
      ).then((_) => MenuLainnyaController.restoreAfterReturn());
    }
    beforeNavigate?.call();
  }

  @override
  Widget build(BuildContext context) {
    final locked = !menu.hasAccess;
    return LayoutBuilder(
      builder: (context, constraints) => InkWell(
        onTap: () => _handleTap(context),
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                // Kotak ikon seragam: ukuran & latar sama untuk semua menu.
                Container(
                  width: _iconBox,
                  height: _iconBox,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Opacity(
                    opacity: locked ? 0.5 : 1,
                    child: Transform.scale(
                      scale: _menuIconScale(menu.icon),
                      child: AppAssetImage(
                        menu.icon,
                        fit: BoxFit.contain,
                        cacheWidth: 160,
                        cacheHeight: 160,
                        errorWidget: const Icon(
                          Icons.apps_rounded,
                          color: AppPalette.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (locked)
                  const Positioned(
                    top: -4,
                    right: -4,
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 13,
                      color: Color(0xFFB0B5BD),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            // Label dua baris, ukuran & tinggi seragam di semua menu.
            SizedBox(
              width: constraints.maxWidth,
              height: _labelHeight,
              child: OverflowBox(
                // Area label sedikit lebih lebar dari sel (ruang antar-menu),
                // supaya kata terpanjang seperti "Pengeluaran" tidak patah.
                minWidth: constraints.maxWidth + 12,
                maxWidth: constraints.maxWidth + 12,
                minHeight: _labelHeight,
                maxHeight: _labelHeight,
                child: SizedBox(
                  width: constraints.maxWidth + 12,
                  height: _labelHeight,
                  // Semua label rata atas: baris pertama setiap menu di satu
                  // baris yang sama, baris kedua (kalau ada) turun ke bawah.
                  child: menu.label.contains(' ')
                      ? Align(
                          alignment: Alignment.topCenter,
                          child: Text(
                            menu.label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              fontSize: _labelFontSize(
                                menu.label,
                                constraints.maxWidth + 12,
                                MediaQuery.textScalerOf(context),
                              ),
                              height: 1.2,
                              fontWeight: AppFont.w600,
                              color: AppPalette.ink,
                            ),
                          ),
                        )
                      // Satu kata (mis. "Membership", "Pengeluaran") tidak boleh
                      // dipatahkan: diperkecil mengikuti lebar label.
                      : Align(
                          alignment: Alignment.topCenter,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              menu.label,
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: AppFont.size(12.5),
                                height: 1.2,
                                fontWeight: AppFont.w600,
                                color: AppPalette.ink,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tinggi sel menu: ikon + jarak + area label. Ikut membesar bila font
/// sistem diperbesar supaya label dua baris tidak terpotong.
/// Ukuran font label menu. Normal, kecuali jika satu kata terpanjang tidak
/// muat di lebar label; baru saat itu font diperkecil (kata tidak patah).
double _labelFontSize(String label, double maxWidth, TextScaler scaler) {
  const base = 12.5;
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    maxLines: 1,
    textScaler: scaler,
  );
  var longest = 0.0;
  for (final word in label.split(' ')) {
    painter.text = TextSpan(
      text: word,
      style: TextStyle(fontSize: AppFont.size(base), fontWeight: AppFont.w600),
    );
    painter.layout();
    longest = math.max(longest, painter.width);
  }
  painter.dispose();
  if (longest <= maxWidth || longest == 0) return AppFont.size(base);
  // Margin kecil agar font metrik berbeda tidak membuat kata tetap patah.
  return AppFont.size(base) * (maxWidth / longest) * 0.96;
}

double _menuTileExtent(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final labelHeight = math.max(
    _MenuTile._labelHeight,
    scale * 12.5 * 1.2 * 2 + 4,
  );
  return _MenuTile._iconBox + 6 + labelHeight + 4;
}

/// Penyetaraan ukuran gambar menu: sisi terpanjang artwork dibuat sekitar 80%
/// dari kotak, agar ikon dengan kanvas kosong tidak tampak lebih kecil.
double _menuIconScale(String icon) {
  const scales = {
    'ic3d_support.webp': 0.86,
    'ic3d_team.webp': 1.12,
    'icon_coin_withdrawal.webp': 0.8,
    'icon_delivery_cart.webp': 0.89,
    'icon_inventory.webp': 1.03,
    'icon_report_search.webp': 0.98,
    'icon_support_24_7.webp': 1.01,
    'icon_tutorial.webp': 1.1,
    'menu_layanan.webp': 0.86,
    'illustration_employee.webp': 0.82,
    'illustration_laundry_worker.webp': 1.1,
    'illustration_pelanggan.webp': 1.1,
    'icon_more_dots.webp': 1.0,
    'menu_outlet_storefront.webp': 0.88,
    'badge_reward.webp': 1.0,
  };
  final name = icon.split('/').last;
  return scales[name] ?? 1.0;
}

/// Meneruskan ketukan ke [child] hanya bila [isActive] bernilai true.
class _HomeOnlyHitTest extends SingleChildRenderObjectWidget {
  final bool Function() isActive;
  const _HomeOnlyHitTest({required this.isActive, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHomeOnlyHitTest(isActive);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHomeOnlyHitTest renderObject,
  ) {
    renderObject.isActive = isActive;
  }
}

class _RenderHomeOnlyHitTest extends RenderProxyBox {
  _RenderHomeOnlyHitTest(this.isActive);
  bool Function() isActive;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      isActive() && super.hitTest(result, position: position);
}
