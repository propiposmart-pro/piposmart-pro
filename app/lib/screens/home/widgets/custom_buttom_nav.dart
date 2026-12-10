import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_palette.dart';
import '../../../shared/widgets/app_asset_image.dart';

const _navIconRoot = 'assets/asset_piposmartPro/icons';

/// Navigasi bawah: Beranda, Transaksi, [Scan QR], Status, Akun.
/// Tombol Scan QR berada di tengah sebagai FAB (lihat HomeScreen); di sini
/// hanya disisakan ruang dan labelnya.
class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      height: _navBarHeight(context),
      color: Colors.white,
      elevation: 0,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.none,
      surfaceTintColor: Colors.white,
      child: Row(
        children: [
          _item(0, '$_navIconRoot/icon_nav_home.webp', 'Beranda'),
          _item(1, '$_navIconRoot/icon_nav_transactions.webp', 'Transaksi'),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 34),
              child: Text(
                'Scan QR',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppPalette.muted,
                  fontWeight: AppFont.w500,
                ),
              ),
            ),
          ),
          _item(2, '$_navIconRoot/icon_nav_status.webp', 'Status'),
          _item(3, '$_navIconRoot/icon_user_filled.webp', 'Akun'),
        ],
      ),
    );
  }

  Widget _item(int index, String iconPath, String label) {
    final active = currentIndex == index;
    final color = active ? AppPalette.primary : AppPalette.muted;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(index),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppPalette.primarySoft : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: label == 'Status'
                  ? Icon(Icons.access_time_rounded, size: 26, color: color)
                  : AppAssetImage(
                      iconPath,
                      width: label == 'Akun' ? 22 : 26,
                      height: label == 'Akun' ? 22 : 26,
                      color: color,
                      colorBlendMode: BlendMode.srcIn,
                      filterQuality: FilterQuality.high,
                    ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: active ? AppFont.w700 : AppFont.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tinggi bar bawah yang ikut membesar saat font user diperbesar,
/// supaya label menu tidak terpotong.
double _navBarHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return math.max(72, 46 + scale * 11 * 1.3 + 12);
}
