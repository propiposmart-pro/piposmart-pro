// lib/screens/home/widgets/home_header.dart

import 'dart:math' as math;

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_palette.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/notification_provider.dart';
import '../../../shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

const _monogram = 'assets/asset_piposmartPro/logos/logo_apk_pro_master.png';
const _greetingMascot = MascotAssets.robot;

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
        : (auth.isOwnerOrAdmin ? 'Owner' : 'Karyawan');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: (auth.userPhoto ?? '').isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(6),
                    child: ClipOval(
                      child: AppCachedNetworkImage(
                        imageUrl: ApiClient.resolveUploadUrl(auth.userPhoto),
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        memCacheWidth: 120,
                        memCacheHeight: 120,
                        errorWidget: const AppAssetImage(
                          _monogram,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  )
                : const AppAssetImage(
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

class _NotificationBell extends StatefulWidget {
  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  int? _lastUnread;

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  void _ringIfNew(int unread) {
    if (unread > 0 && unread != _lastUnread) _ring.forward(from: 0);
    _lastUnread = unread;
  }

  double _swing(double t) => math.sin(t * math.pi * 6) * 0.22 * (1 - t);

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, notifProv, _) {
        final unread = notifProv.unreadCount;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _ringIfNew(unread);
        });
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.pushNamed(context, '/notifications'),
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 48,
                  height: 48,
                  child: AnimatedBuilder(
                    animation: _ring,
                    builder: (context, child) => Transform.rotate(
                      angle: _ring.isAnimating ? _swing(_ring.value) : 0,
                      child: child,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: Colors.white,
                      size: 35,
                    ),
                  ),
                ),
              ),
            ),
            if (unread > 0)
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
                    unread > 9 ? '9+' : '$unread',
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

/// Sapaan sesuai jam: pagi, siang, sore, atau malam.
String _sapaanWaktu([DateTime? now]) {
  final jam = (now ?? DateTime.now()).hour;
  if (jam >= 4 && jam < 11) return 'Pagi';
  if (jam >= 11 && jam < 15) return 'Siang';
  if (jam >= 15 && jam < 18) return 'Sore';
  return 'Malam';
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
                  outletName.isEmpty
                      ? 'Selamat ${_sapaanWaktu()}, Juragan'
                      : 'Selamat ${_sapaanWaktu()}, $outletName',
                  // Nama outlet bisa panjang. Biarkan kartu bertambah tinggi
                  // secara natural agar nama tidak terpotong/menjadi ellipsis.
                  maxLines: 3,
                  softWrap: true,
                  overflow: TextOverflow.visible,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: AppFont.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Raih penjualan terbaik hari ini',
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
