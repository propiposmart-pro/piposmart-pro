import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:url_launcher/url_launcher.dart';

class PusatBantuanScreen extends StatelessWidget {
  const PusatBantuanScreen({super.key});

  static const _nomorTampil = '0811773036';
  static const _nomorWa = '62811773036';

  // Foto petugas customer service. Ganti file ini dengan foto asli tim.
  static const _fotoCs = 'assets/images/cs_piposmart.webp';
  static const _fotoCsFallback =
      'assets/asset_piposmartPro/icons/ic3d_support.webp';

  Future<void> _bukaLink(
    BuildContext context,
    Uri uri, {
    required String gagal,
  }) async {
    try {
      // Langsung buka tautan (tel: untuk telepon, wa.me untuk chat WhatsApp).
      final buka = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!buka && context.mounted) {
        CustomToast.show(context, message: gagal, isError: true);
      }
    } catch (_) {
      if (context.mounted) {
        CustomToast.show(context, message: gagal, isError: true);
      }
    }
  }

  Future<void> _telepon(BuildContext context) => _bukaLink(
    context,
    Uri(scheme: 'tel', path: _nomorTampil),
    gagal: 'Tidak bisa membuka aplikasi telepon. Hubungi $_nomorTampil.',
  );

  Future<void> _chatWa(BuildContext context) async {
    // Urutan: aplikasi WhatsApp → WhatsApp Business → wa.me (browser).
    final kandidat = <(Uri, LaunchMode)>[
      (
        Uri.parse('whatsapp://send?phone=$_nomorWa'),
        LaunchMode.externalApplication,
      ),
      (
        Uri.parse('whatsapp-business://send?phone=$_nomorWa'),
        LaunchMode.externalApplication,
      ),
      (Uri.parse('https://wa.me/$_nomorWa'), LaunchMode.externalApplication),
      (Uri.parse('https://wa.me/$_nomorWa'), LaunchMode.platformDefault),
    ];
    for (final (uri, mode) in kandidat) {
      try {
        if (await launchUrl(uri, mode: mode)) return;
      } catch (_) {}
    }
    if (context.mounted) {
      CustomToast.show(
        context,
        message: 'Tidak bisa membuka WhatsApp. Hubungi $_nomorTampil.',
        isError: true,
      );
    }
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
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _hero(context),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFEEF0F4)),
            ),
            child: Column(
              children: [
                _actionRow(
                  icon: Icons.call_rounded,
                  color: AppPalette.primary,
                  title: 'Telepon',
                  subtitle: 'Bicara langsung dengan tim kami',
                  onTap: () => _telepon(context),
                ),
                const Divider(height: 1, indent: 76, color: Color(0xFFEEF0F4)),
                _actionRow(
                  leading: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const FaIcon(
                      FontAwesomeIcons.whatsapp,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  color: const Color(0xFF25D366),
                  title: 'Chat WhatsApp',
                  subtitle: 'Kirim pesan ke tim kami',
                  onTap: () => _chatWa(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEEF0F4)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              _fotoCs,
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 72,
                height: 72,
                color: AppPalette.primaryPale,
                alignment: Alignment.center,
                child: Image.asset(_fotoCsFallback, width: 56, height: 56),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Customer Service',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Siap membantu aplikasi dan akun Anda',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppPalette.muted,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  color: AppPalette.primaryPale,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _chatWa(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        _nomorTampil,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: AppFont.w800,
                          color: AppPalette.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionRow({
    IconData? icon,
    Widget? leading,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: leading ?? Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w700,
                        color: AppPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
