import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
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
      icon: '$_pp/icons/ic3d_team.webp',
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
      hasAccess: auth.isOwnerOrAdmin,
      subscriptionExempt: true,
    ),
    _HomeMenu(
      label: 'Pusat Bantuan',
      icon: '$_pp/icons/icon_support_24_7.webp',
      route: '/settings',
      subscriptionExempt: true,
    ),
    const _HomeMenu(
      label: 'Tutorial',
      icon: '$_pp/icons/icon_tutorial.webp',
      route: '/tutorial',
      subscriptionExempt: true,
    ),
    _HomeMenu(
      label: 'Chat Bot',
      icon: '$_pp/icons/ic3d_support.webp',
      route: '/support-chat',
      hasAccess: auth.actorType == 'user',
      subscriptionExempt: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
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
        icon: '$_pp/icons/icon_laundry_basket.webp',
        route: '/kelola-layanan',
        hasAccess: _canReadServices(auth),
        subscriptionExempt: true,
      ),
      _HomeMenu(
        label: 'Pelanggan',
        icon: '$_pp/illustrations/illustration_employee.webp',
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
        icon: '$_pp/illustrations/illustration_storefront.webp',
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
        onTap: () => _showMore(context, _extraMenus(auth)),
        subscriptionExempt: true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisSpacing: 18,
          crossAxisSpacing: 12,
          mainAxisExtent: _menuTileExtent(context),
          children: menus.map((m) => _MenuTile(menu: m)).toList(),
        ),
      ],
    );
  }

  void _showMore(BuildContext context, List<_HomeMenu> menus) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              const Text(
                'Menu Lainnya',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4,
                mainAxisSpacing: 18,
                crossAxisSpacing: 12,
                mainAxisExtent: _menuTileExtent(context),
                children: menus
                    .map(
                      (m) => _MenuTile(
                        menu: m,
                        beforeNavigate: () => Navigator.pop(sheetContext),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final _HomeMenu menu;
  final VoidCallback? beforeNavigate;

  const _MenuTile({required this.menu, this.beforeNavigate});

  static const double _iconBox = 56;
  static const double _labelHeight = 30;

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
    beforeNavigate?.call();
    if (menu.onTap != null) {
      menu.onTap!();
    } else if (menu.route != null) {
      Navigator.pushNamed(context, menu.route!);
    }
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
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF0F1), Color(0xFFFFE3E6)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Opacity(
                    opacity: locked ? 0.5 : 1,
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
                if (locked)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppPalette.primaryBorder),
                      ),
                      child: const Icon(
                        Icons.lock_rounded,
                        size: 11,
                        color: AppPalette.primary,
                      ),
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
                  child: Text(
                    menu.label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontSize: AppFont.size(11),
                      height: 1.2,
                      fontWeight: AppFont.w600,
                      color: AppPalette.ink,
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
double _menuTileExtent(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final labelHeight = math.max(
    _MenuTile._labelHeight,
    scale * 11 * 1.2 * 2 + 4,
  );
  return _MenuTile._iconBox + 6 + labelHeight + 4;
}
