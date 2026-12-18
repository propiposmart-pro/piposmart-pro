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

  /// Lebar tetap untuk setiap label. Teks yang lebih panjang mengecil
  /// (FittedBox), tidak dipotong.
  static const double _navLabelWidth = 80;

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
        height: navBarHeight(context),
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
                // Sejajar dengan label item lain: ikon 40 px + jarak 4 px.
                padding: const EdgeInsets.only(top: 44),
                child: Center(
                  child: _label(
                    'Scan QR',
                    color: AppPalette.muted,
                    bold: false,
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

  Widget _label(String text, {required Color color, required bool bold}) {
    return SizedBox(
      width: _navLabelWidth,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppFont.size(12.5),
            height: 1.1,
            letterSpacing: -0.05,
            color: color,
            fontWeight: bold ? AppFont.w700 : AppFont.w600,
          ),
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
              width: 50,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: label == 'Beranda'
                    ? Colors.transparent
                    : (active ? AppPalette.primarySoft : Colors.transparent),
                borderRadius: BorderRadius.circular(16),
              ),
              child: label == 'Status'
                  ? Icon(Icons.access_time_rounded, size: 28, color: color)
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
            const SizedBox(height: 4),
            _label(label, color: color, bold: active),
          ],
        ),
      ),
    );
  }
}

/// Ukuran visual tiap ikon navbar. Aset punya ruang kosong berbeda,
/// jadi ukurannya disesuaikan agar terlihat sama besar.
double _navIconSize(String label) => switch (label) {
  'Beranda' => 52,
  'Transaksi' => 28,
  'Akun' => 26,
  _ => 28,
};

/// Tinggi bar bawah yang ikut membesar saat font user diperbesar,
/// supaya label menu tidak terpotong.
double navBarHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  return math.max(84, 52 + scale * 14 * 1.3 + 12);
}
