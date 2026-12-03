import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../shared/widgets/app_asset_image.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

const _pp = 'assets/asset_piposmartPro';
const _dotsIcon = '_dots';

/// Satu menu beranda. [route] dipakai bila [onTap] kosong.
class _HomeMenu {
  final String label;
  final String icon;
  final String? route;
  final VoidCallback? onTap;
  final bool hasAccess;
  final double iconScale;

  const _HomeMenu({
    required this.label,
    required this.icon,
    this.route,
    this.onTap,
    this.hasAccess = true,
    this.iconScale = 1,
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
      label: 'Pusat Bantuan',
      icon: '$_pp/icons/icon_support_24_7.webp',
      route: '/settings',
      iconScale: 1.08,
    ),
    _HomeMenu(
      label: 'Membership',
      icon: '$_pp/status/badge_reward.webp',
      route: '/membership',
      hasAccess: auth.isOwnerOrAdmin,
      iconScale: 0.95,
    ),
    const _HomeMenu(
      label: 'Tutorial',
      icon: '$_pp/icons/icon_tutorial.webp',
      route: '/tutorial',
      iconScale: 1.12,
    ),
    _HomeMenu(
      label: 'Laporan Karyawan',
      icon: '$_pp/icons/icon_employee_report.webp',
      route: '/pegawai-log-kerja',
      hasAccess: auth.isOwnerOrAdmin || auth.canAccess('pegawai', 'read'),
      iconScale: 1.08,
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
        iconScale: 1.12,
      ),
      _HomeMenu(
        label: 'Layanan',
        icon: '$_pp/icons/icon_laundry_basket.webp',
        route: '/kelola-layanan',
        hasAccess: _canReadServices(auth),
        iconScale: 1.2,
      ),
      _HomeMenu(
        label: 'Pelanggan',
        icon: '$_pp/illustrations/illustration_employee.webp',
        route: '/customer-list',
        hasAccess: auth.canAccess('pelanggan', 'read'),
        iconScale: 1.05,
      ),
      _HomeMenu(
        label: 'Karyawan',
        icon: '$_pp/illustrations/illustration_laundry_worker.webp',
        route: '/pegawai-data',
        hasAccess: canManageOutlet || auth.canAccess('pegawai', 'read'),
        iconScale: 1.05,
      ),
      _HomeMenu(
        label: 'Outlet',
        icon: '$_pp/illustrations/illustration_storefront.webp',
        route: '/manage-outlet',
        hasAccess: canManageOutlet || auth.allOutletAccess,
        iconScale: 1.04,
      ),
      _HomeMenu(
        label: 'Pengeluaran',
        icon: '$_pp/icons/icon_coin_withdrawal.webp',
        route: '/expense-list',
        hasAccess: auth.canAccess('pengeluaran', 'read'),
        iconScale: 1.08,
      ),
      _HomeMenu(
        label: 'Laporan',
        icon: '$_pp/icons/icon_report_search.webp',
        route: '/laporan',
        hasAccess: auth.canReadAnyReport,
        iconScale: 1.06,
      ),
      _HomeMenu(
        label: 'Lainnya',
        icon: _dotsIcon,
        onTap: () => _showMore(context, _extraMenus(auth)),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Menu Utama',
          style: TextStyle(
            fontSize: 16,
            fontWeight: AppFont.w700,
            color: AppPalette.ink,
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisSpacing: 12,
          crossAxisSpacing: 8,
          childAspectRatio: 0.82,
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
                mainAxisSpacing: 12,
                crossAxisSpacing: 8,
                childAspectRatio: 0.82,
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

  void _handleTap(BuildContext context) {
    if (!menu.hasAccess) {
      CustomToast.show(
        context,
        message: 'Akses ${menu.label} belum diberikan untuk akun ini.',
        isError: true,
      );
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
    return InkWell(
      onTap: () => _handleTap(context),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFD6D6), Color(0xFFFAC4C8)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Opacity(
                  opacity: locked ? 0.5 : 1,
                  child: Transform.scale(
                    scale: menu.iconScale,
                    child: menu.icon == _dotsIcon
                        ? const _DotsIcon()
                        : AppAssetImage(
                            menu.icon,
                            fit: BoxFit.contain,
                            cacheWidth: 160,
                            errorWidget: const Icon(
                              Icons.apps_rounded,
                              color: AppPalette.primary,
                            ),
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
          const SizedBox(height: 8),
          Text(
            menu.label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              height: 1.15,
              fontWeight: AppFont.w600,
              color: AppPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _DotsIcon extends StatelessWidget {
  const _DotsIcon();

  @override
  Widget build(BuildContext context) {
    Widget dot() => Container(
      width: 13,
      height: 13,
      decoration: const BoxDecoration(
        color: AppPalette.primary,
        shape: BoxShape.circle,
      ),
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [dot(), const SizedBox(width: 5), dot()],
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [dot(), const SizedBox(width: 5), dot()],
        ),
      ],
    );
  }
}
