// lib/screens/home/widgets/home_header.dart

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_palette.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../shared/widgets/app_asset_image.dart';

const _monogram = 'assets/asset_piposmartPro/logos/logo_apk_pro_master.png';
const _greetingMascot = 'assets/asset_piposmartPro/mascots/mascot_robot.webp';

/// Baris atas beranda: avatar brand, nama akun, peran, dan notifikasi.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final name = (auth.userName?.trim().isNotEmpty ?? false)
        ? auth.userName!.trim()
        : 'Juragan';
    final role = (auth.userRole?.trim().isNotEmpty ?? false)
        ? auth.userRole!.trim()
        : (auth.isOwnerOrAdmin ? 'Owner' : 'Pegawai');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          const SizedBox(
            width: 64,
            height: 64,
            child: AppAssetImage(
              _monogram,
              fit: BoxFit.contain,
              alignment: Alignment.center,
              cacheWidth: 192,
              cacheHeight: 192,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontWeight: AppFont.w500,
                  ),
                ),
              ],
            ),
          ),
          _NotificationBell(),
        ],
      ),
    );
  }
}

class _NotificationBell extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, notifProv, _) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              onPressed: () => Navigator.pushNamed(context, '/notifications'),
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            if (notifProv.unreadCount > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    notifProv.unreadCount > 9
                        ? '9+'
                        : '${notifProv.unreadCount}',
                    style: const TextStyle(
                      color: AppPalette.primary,
                      fontSize: 10,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Kartu sapaan transparan di bawah header: maskot + nama outlet.
class HomeGreetingCard extends StatelessWidget {
  const HomeGreetingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final outletName = context.watch<AppProvider>().outlet?.nama.trim() ?? '';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 46,
            height: 46,
            child: AppAssetImage(
              _greetingMascot,
              fit: BoxFit.contain,
              alignment: Alignment.center,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outletName.isEmpty ? 'Hai Juragan!' : 'Hai $outletName!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Saatnya raih penjualan terbaik hari ini',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: AppFont.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
