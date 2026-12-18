import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/auth/legal/kebijakan_privasi.dart';
import 'package:piposmart_pro/screens/auth/legal/syarat_dan_ketentuan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../../providers/setting_provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/update/app_update_service.dart';

class TentangKamiPage extends StatelessWidget {
  // Kontak bawaan (dari Piposmart lama), dipakai jika pengaturan server kosong.
  static const _defaultWhatsapp = '0811773036';
  static const _defaultInstagram = '@piposmart';
  static const _defaultFacebook = 'Piposmart Indonesia';
  static const _defaultEmail = 'support@piposmartlaundry.com';
  static const _defaultWebsite = 'https://www.piposmart.com';
  static final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  static String _pick(String? value, String fallback) =>
      (value == null || value.trim().isEmpty) ? fallback : value;

  const TentangKamiPage({super.key});

  Future<void> _launchUrl(String? urlString) async {
    if (urlString == null || urlString.isEmpty) return;
    final Uri uri = Uri.parse(urlString);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _launchEmail(String? email) async {
    if (email == null || email.isEmpty) return;
    final Uri uri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchWhatsApp(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    String formattedPhone = phone;
    if (formattedPhone.startsWith('0')) {
      formattedPhone = '62${formattedPhone.substring(1)}';
    }
    final Uri uri = Uri.parse('https://wa.me/$formattedPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppPalette.primary, AppPalette.primaryWarm],
            stops: [0.0, 1.0],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: Consumer<SettingProvider>(
                builder: (context, provider, child) {
                  final settings = provider.appSettings;
                  final isLoading = provider.isLoading;

                  final whatsapp = _pick(
                    settings?['whatsapp_number'] as String?,
                    _defaultWhatsapp,
                  );
                  final instagram = _pick(
                    settings?['instagram_username'] as String?,
                    _defaultInstagram,
                  );
                  final facebook = _pick(
                    settings?['facebook_username'] as String?,
                    _defaultFacebook,
                  );
                  final email = _pick(
                    settings?['email'] as String?,
                    _defaultEmail,
                  );
                  final tiktok = settings?['tiktok_username'] as String?;
                  final website = _pick(
                    settings?['website_url'] as String?,
                    _defaultWebsite,
                  );
                  final playstore = settings?['playstore_url'] as String?;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // HEADER
                      SizedBox(
                        height: 48,
                        child: Row(
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.chevron_left,
                                color: Colors.white,
                                size: 30,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Kembali',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: AppFont.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 30),

                      // LOGO
                      Image.asset(
                        'assets/asset_piposmartPro/logos/logo_piposmart_pro_splash.webp',
                        height: 50,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.local_laundry_service,
                            size: 80,
                            color: Colors.white,
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // TITLE
                      const Text(
                        'Tentang Kami',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: AppFont.w700,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // SUBTITLE
                      const Text(
                        'Solusi kasir laundry untuk mengelola transaksi dan operasional secara mudah dan efisien.',
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // SECTION TITLE
                      const Text(
                        'HUBUNGI KAMI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: AppFont.w700,
                          letterSpacing: 0.5,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // LOADING
                      if (isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      else ...[
                        // WHATSAPP
                        if (whatsapp != null && whatsapp.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: _brandIcon(FontAwesomeIcons.whatsapp),
                            text: 'Customer Service · $whatsapp',
                            onTap: () => _launchWhatsApp(whatsapp),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // INSTAGRAM
                        if (instagram != null && instagram.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: _brandIcon(FontAwesomeIcons.instagram),
                            text: instagram.startsWith('@')
                                ? instagram
                                : '@$instagram',
                            onTap: () => _launchUrl(
                              'https://instagram.com/${instagram.replaceAll('@', '')}',
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // FACEBOOK
                        if (facebook != null && facebook.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: _brandIcon(FontAwesomeIcons.facebook),
                            text: facebook,
                            onTap: () => _launchUrl(
                              'https://facebook.com/${facebook.replaceAll(' ', '')}',
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // EMAIL
                        if (email != null && email.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 2),
                              child: Icon(
                                Icons.email,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                            text: email,
                            onTap: () => _launchEmail(email),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // TIKTOK
                        if (tiktok != null && tiktok.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: _brandIcon(FontAwesomeIcons.tiktok),
                            text: tiktok.startsWith('@') ? tiktok : '@$tiktok',
                            onTap: () => _launchUrl(
                              'https://tiktok.com/@${tiktok.replaceAll('@', '')}',
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // YOUTUBE
                        _contactItem(
                          iconWidget: _brandIcon(FontAwesomeIcons.youtube),
                          text: '@piposmartkasirlaundrypintar',
                          onTap: () => _launchUrl(
                            'https://youtube.com/@piposmartkasirlaundrypintar',
                          ),
                        ),
                        const SizedBox(height: 12),

                        // WEBSITE
                        if (website != null && website.isNotEmpty) ...[
                          _contactItem(
                            iconWidget: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 2),
                              child: Icon(
                                Icons.language,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            text: website
                                .replaceAll('https://', '')
                                .replaceAll('http://', ''),
                            onTap: () => _launchUrl(
                              website.startsWith('http')
                                  ? website
                                  : 'https://$website',
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        // SYARAT & KETENTUAN
                        _contactItem(
                          iconWidget: Image.asset(
                            'assets/icons/ic_t&c.webp',
                            width: 30,
                            height: 30,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.description,
                                  color: Colors.white,
                                  size: 26,
                                ),
                          ),
                          text: 'Syarat & Ketentuan',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SyaratKetentuanPage(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // KEBIJAKAN PRIVASI
                        _contactItem(
                          iconWidget: Image.asset(
                            'assets/icons/ic_kebijakan_privasi.webp',
                            width: 30,
                            height: 30,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.privacy_tip,
                                  color: Colors.white,
                                  size: 26,
                                ),
                          ),
                          text: 'Kebijakan Privasi',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const KebijakanPrivasiPage(),
                            ),
                          ),
                        ),

                        if (defaultTargetPlatform ==
                            TargetPlatform.android) ...[
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: () {
                              // Pakai pengaturan server bila ada; jika kosong,
                              // otomatis ke halaman aplikasi di Play Store.
                              AppUpdateService.launchStore(playstore);
                            },
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 18,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppPalette.primary,
                                    AppPalette.primaryDeep,
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.star_border,
                                    color: Colors.white,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 16),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Beri Rating',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: AppFont.w700,
                                          ),
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          'Dukung kami di Playstore',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],

                      const SizedBox(height: 40),

                      FutureBuilder<PackageInfo>(
                        future: _packageInfo,
                        builder: (context, snap) {
                          final version = snap.data?.version;
                          return Text(
                            version == null ? '' : 'Versi $version',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'License',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'PT. Piposmart Digital Indonesia',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'PIPOSMART 2026',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: AppFont.w600,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Logo brand tanpa lingkaran latar.
  Widget _brandIcon(FaIconData icon) {
    return SizedBox(
      width: 30,
      height: 30,
      child: Center(child: FaIcon(icon, color: Colors.white, size: 24)),
    );
  }

  Widget _buildCircleIcon(IconData iconData, Color color) {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Center(child: Icon(iconData, color: color, size: 18)),
    );
  }

  Widget _buildCircleIconInstagram() {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: ShaderMask(
          shaderCallback: (Rect bounds) {
            return const LinearGradient(
              colors: [Colors.purple, Colors.pink, Colors.orange],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(bounds);
          },
          child: const Icon(Icons.camera_alt, color: Colors.white, size: 18),
        ),
      ),
    );
  }

  Widget _contactItem({
    required Widget iconWidget,
    required String text,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            SizedBox(width: 30, child: Center(child: iconWidget)),
            const SizedBox(width: 16),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  maxLines: 1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: AppFont.w500,
                  ),
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white, size: 22),
          ],
        ),
      ),
    );
  }
}
