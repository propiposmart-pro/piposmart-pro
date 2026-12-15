import 'dart:math' as math;
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_palette.dart';
import '../../../shared/widgets/app_asset_image.dart';

const _navIconRoot = 'assets/asset_piposmartPro/icons';
const _piposmartLogo =
    'assets/asset_piposmartPro/logos/logo_apk_pro_master.png';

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
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x1A1F2A44),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: BottomAppBar(
        height: _navBarHeight(context),
        color: Colors.white,
        elevation: 0,
        padding: EdgeInsets.zero,
        // Lekukan melingkar di sekeliling tombol Scan QR (FAB docked).
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        clipBehavior: Clip.none,
        surfaceTintColor: Colors.white,
        child: Row(
          children: [
            _item(0, _piposmartLogo, 'Beranda'),
            _item(1, '$_navIconRoot/icon_nav_transactions.webp', 'Transaksi'),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 34),
                child: Text(
                  'Scan QR',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppFont.size(12),
                    height: 1.1,
                    letterSpacing: -0.05,
                    color: AppPalette.muted,
                    fontWeight: AppFont.w600,
                  ),
                ),
              ),
            ),
            _item(2, '$_navIconRoot/icon_nav_status.webp', 'Status'),
            _item(3, '$_navIconRoot/icon_user_filled.webp', 'Akun'),
          ],
        ),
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
                color: label == 'Beranda'
                    ? Colors.transparent
                    : (active ? AppPalette.primarySoft : Colors.transparent),
                borderRadius: BorderRadius.circular(14),
              ),
              child: label == 'Status'
                  ? Icon(Icons.access_time_rounded, size: 24, color: color)
                  : AppAssetImage(
                      iconPath,
                      width: _navIconSize(label),
                      height: _navIconSize(label),
                      color: label == 'Beranda' ? null : color,
                      colorBlendMode: label == 'Beranda'
                          ? null
                          : BlendMode.srcIn,
                      filterQuality: FilterQuality.high,
                    ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFont.size(12),
                height: 1.1,
                letterSpacing: -0.05,
                color: color,
                fontWeight: active ? AppFont.w700 : AppFont.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ukuran visual tiap ikon navbar. Aset punya ruang kosong berbeda,
/// jadi ukurannya disesuaikan agar terlihat sama besar.
double _navIconSize(String label) => switch (label) {
  'Beranda' => 44,
  'Transaksi' => 24,
  'Akun' => 22,
  _ => 24,
};

/// Tinggi bar bawah yang ikut membesar saat font user diperbesar,
/// supaya label menu tidak terpotong.
double _navBarHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return math.max(72, 46 + scale * 12 * 1.3 + 12);
}
