import 'package:flutter/material.dart';
import '../../core/theme/app_font.dart';
import 'app_cached_network_image.dart';

/// Keeps the inline preview layout; opens the original image in a zoomable route.
class TappableNotificationImage extends StatelessWidget {
  const TappableNotificationImage({
    super.key,
    required this.imageUrl,
    required this.child,
    this.enabled = true,
  });

  final String imageUrl;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: enabled,
      label: enabled ? 'Buka gambar notifikasi layar penuh' : null,
      child: GestureDetector(
        onTap: enabled
            ? () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => NotificationImageViewer(imageUrl: imageUrl),
                ),
              )
            : null,
        child: Stack(
          children: [
            child,
            if (enabled)
              const Positioned(
                top: 8,
                right: 8,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.fullscreen,
                        color: Colors.white,
                        size: 20,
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

class NotificationImageViewer extends StatelessWidget {
  const NotificationImageViewer({super.key, required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Tutup gambar',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Gambar notifikasi',
          style: TextStyle(fontSize: 16, fontWeight: AppFont.w600),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: SizedBox(
              width: bounds.maxWidth,
              height: bounds.maxHeight,
              child: AppCachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                memCacheWidth: 2048,
                maxWidthDiskCache: 2048,
                placeholder: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
                errorWidget: const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Gambar gagal dimuat. Tutup dan coba kembali.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: AppFont.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
