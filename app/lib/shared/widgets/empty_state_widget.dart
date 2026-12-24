import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'app_asset_image.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class EmptyStateWidget extends StatelessWidget {
  final bool layered;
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
    this.layered = false,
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
    this.layered = false,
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
    this.layered = false,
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
    this.layered = false,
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
    this.layered = false,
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
    this.layered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SingleChildScrollView(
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
                        ? (layered
                              ? LayeredEmptyIcon(icon: icon!, size: imageWidth)
                              : EmptyIcon(icon: icon!, size: imageWidth))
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
      ),
    );
  }
}

/// Maskot untuk tampilan data kosong.
class EmptyArt extends StatelessWidget {
  static const box = MascotAssets.emptyBox;
  static const wallet = MascotAssets.emptyWallet;
  static const laundry = MascotAssets.emptyLaundry;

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
/// Ikon kosong bergaya berlapis, dipakai khusus laporan Pendapatan,
/// Pengeluaran, dan Laba Rugi (empty state lain tidak berubah).
class LayeredEmptyIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  const LayeredEmptyIcon({super.key, required this.icon, this.size = 150});

  @override
  Widget build(BuildContext context) {
    final inner = size * 0.62;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFC8193A).withValues(alpha: 0.06),
            ),
          ),
          Container(
            width: size * 0.82,
            height: size * 0.82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFC8193A).withValues(alpha: 0.14),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE0455F), Color(0xFFC8193A)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFC8193A).withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(icon, size: inner * 0.46, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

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

/// Tampilan data kosong versi khusus (lingkaran putih dengan bayangan lembut).
/// Dipakai di layar Notifikasi.
class PolishedEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const PolishedEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            _PolishedIcon(icon: icon, size: 150),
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
          ],
        ),
      ),
    );
  }
}

class _PolishedIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  const _PolishedIcon({required this.icon, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFC8193A).withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: icon == Icons.notifications_none_rounded
          ? CustomPaint(
              size: Size.square(size),
              painter: _BellPainter(const Color(0xFFC8193A)),
            )
          : Icon(icon, size: size * 0.44, color: const Color(0xFFC8193A)),
    );
  }
}

/// Lonceng yang digambar sendiri. Posisinya dihitung dari batas bentuk
/// sebenarnya, sehingga selalu tepat di tengah lingkaran.
class _BellPainter extends CustomPainter {
  final Color color;

  const _BellPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(50, 20)
      ..cubicTo(28, 20, 22, 38, 22, 56)
      ..lineTo(22, 70)
      ..lineTo(14, 80)
      ..lineTo(86, 80)
      ..lineTo(78, 70)
      ..lineTo(78, 56)
      ..cubicTo(78, 38, 72, 20, 50, 20)
      ..close();
    final knob = Path()
      ..addOval(Rect.fromCircle(center: const Offset(50, 13), radius: 6));
    final clapper = Path()
      ..addOval(Rect.fromCircle(center: const Offset(50, 88), radius: 7));
    final shape = Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.union, body, knob),
      clapper,
    );

    final bounds = shape.getBounds();
    final longest = bounds.width > bounds.height ? bounds.width : bounds.height;
    final scale = size.width * 0.44 / longest;

    canvas.save();
    canvas.translate(
      size.width / 2 - bounds.center.dx * scale,
      size.height / 2 - bounds.center.dy * scale,
    );
    canvas.scale(scale);
    canvas.drawPath(shape, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BellPainter oldDelegate) =>
      oldDelegate.color != color;
}
