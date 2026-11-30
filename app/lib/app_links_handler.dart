// lib/app_links_handler.dart
//
// Menangani deep link masuk (custom scheme: piposmart://).
// Dipisahkan dari main.dart agar mudah dimaintain dan dites.

import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

class AppLinksHandler {
  final GlobalKey<NavigatorState> navigatorKey;
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  AppLinksHandler({required this.navigatorKey});

  /// Mulai mendengarkan deep link. Panggil di initState().
  Future<void> init() async {
    _appLinks = AppLinks();

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handle(initialUri);
      }
    } catch (e) {
      debugPrint('⛔ Error initial deep link: $e');
    }

    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handle,
      onError: (err) => debugPrint('⛔ Error deep link stream: $err'),
    );
  }

  /// Hentikan listener. Panggil di dispose().
  void dispose() {
    _linkSubscription?.cancel();
  }

  void _handle(Uri uri) {
    debugPrint('🔗 Deep Link Terdeteksi: $uri');
    if (uri.scheme != 'piposmart') return;

    // Deep link pembayaran (Midtrans) sudah tidak dipakai: pembelian
    // membership lewat App Store / Play Store (RevenueCat).
  }
}
