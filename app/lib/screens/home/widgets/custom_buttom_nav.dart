import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_palette.dart';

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
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: BottomAppBar(
        height: 72,
        color: Colors.white,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        elevation: 0,
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        surfaceTintColor: Colors.white,
        child: Row(
          children: [
            _item(0, Icons.home_outlined, Icons.home_rounded, 'Beranda'),
            _item(
              1,
              Icons.inventory_2_outlined,
              Icons.inventory_2_rounded,
              'Transaksi',
            ),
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
            _item(2, Icons.schedule_outlined, Icons.schedule_rounded, 'Status'),
            _item(
              3,
              Icons.person_outline_rounded,
              Icons.person_rounded,
              'Akun',
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(int index, IconData icon, IconData activeIcon, String label) {
    final active = currentIndex == index;
    final color = active ? AppPalette.primary : AppPalette.muted;
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Garis penanda tab aktif di tepi atas.
            Positioned(
              top: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 28 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: AppPalette.primary,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(3),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(active ? activeIcon : icon, size: 24, color: color),
                const SizedBox(height: 4),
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
          ],
        ),
      ),
    );
  }
}
