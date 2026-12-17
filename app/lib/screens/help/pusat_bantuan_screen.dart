import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:url_launcher/url_launcher.dart';

class PusatBantuanScreen extends StatelessWidget {
  const PusatBantuanScreen({super.key});

  static const _nomorTampil = '0811773036';

  Future<void> _telepon() async {
    await launchUrl(Uri(scheme: 'tel', path: _nomorTampil));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Pusat Bantuan'),
        backgroundColor: AppPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFEEF0F4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppPalette.primaryPale,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_rounded,
                  color: AppPalette.primary,
                  size: 30,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Butuh bantuan?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: AppFont.w700,
                  color: AppPalette.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tim Piposmart siap membantu Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppPalette.muted),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: const [
                    Text(
                      'Nomor Resmi',
                      style: TextStyle(fontSize: 12, color: AppPalette.muted),
                    ),
                    SizedBox(height: 4),
                    Text(
                      _nomorTampil,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: AppFont.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _telepon,
                  icon: const Icon(Icons.call_rounded, size: 20),
                  label: const Text('Telepon Sekarang'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppPalette.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
