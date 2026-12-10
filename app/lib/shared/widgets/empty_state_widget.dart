import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'app_asset_image.dart';

class EmptyStateWidget extends StatelessWidget {
  final String title;
  final String message;
  final String imagePath;
  final double imageWidth;
  final String? actionLabel;
  final VoidCallback? onAction;
  final ButtonStyle? actionButtonStyle;
  final IconData? icon;

  const EmptyStateWidget({
    super.key,
    this.title = "Tidak Ada Data",
    this.message = "Saat ini belum ada data yang dapat ditampilkan",
    this.imagePath = EmptyArt.box,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  const EmptyStateWidget.status({
    super.key,
    this.title = "Tidak Ada Pesanan",
    this.message = "Belum ada pesanan",
    this.imagePath = EmptyArt.laundry,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  const EmptyStateWidget.laporan({
    super.key,
    this.title = "Tidak Ada Laporan",
    this.message = "Belum ada data laporan",
    this.imagePath = EmptyArt.box,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  const EmptyStateWidget.pelanggan({
    super.key,
    this.title = "Tidak Ada Pelanggan",
    this.message = "Belum ada data pelanggan",
    this.imagePath = EmptyArt.box,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  const EmptyStateWidget.pengeluaran({
    super.key,
    this.title = "Tidak Ada Pengeluaran",
    this.message = "Belum ada data pengeluaran",
    this.imagePath = EmptyArt.wallet,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  const EmptyStateWidget.ringkasan({
    super.key,
    this.title = "Tidak Ada Data",
    this.message = "Belum ada data ringkasan",
    this.imagePath = EmptyArt.laundry,
    this.imageWidth = 250,
    this.actionLabel,
    this.onAction,
    this.actionButtonStyle,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: double.infinity,
              child: Center(
                child: SizedBox(
                  width: imageWidth,
                  child: icon != null
                      ? EmptyIcon(icon: icon!, size: imageWidth)
                      : AppAssetImage(
                          imagePath,
                          width: imageWidth,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          filterQuality: FilterQuality.high,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: AppFont.w700,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onAction,
                style: actionButtonStyle,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Maskot untuk tampilan data kosong.
class EmptyArt extends StatelessWidget {
  static const box = 'assets/no-data/empty_box.webp';
  static const wallet = 'assets/no-data/empty_wallet.webp';
  static const laundry = 'assets/no-data/empty_laundry.webp';

  final String asset;
  final double size;
  final IconData? icon;

  const EmptyArt({super.key, this.asset = box, this.size = 150, this.icon});

  @override
  Widget build(BuildContext context) => icon != null
      ? EmptyIcon(icon: icon!, size: size)
      : AppAssetImage(asset, width: size, height: size, fit: BoxFit.contain);
}

/// Ikon per fitur untuk tampilan data kosong: lingkaran lembut + ikon merah.
class EmptyIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  const EmptyIcon({super.key, required this.icon, this.size = 150});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF0F1), Color(0xFFFFE3E6)],
        ),
      ),
      child: Icon(icon, size: size * 0.42, color: const Color(0xFFC8193A)),
    );
  }
}
