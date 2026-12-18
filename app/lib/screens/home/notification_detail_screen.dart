import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/models/notif_model.dart';
import '../../core/utils/api_client.dart';
import '../../shared/widgets/app_cached_network_image.dart';
import '../../shared/widgets/tappable_notification_image.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import '../../core/service/notification_navigation_service.dart';
import '../../providers/auth_provider.dart';
import '../settings/support_chat_screen.dart';

class NotificationDetailScreen extends StatelessWidget {
  final NotifModel notif;

  const NotificationDetailScreen({super.key, required this.notif});

  static const _langganan = {
    'MEMBERSHIP',
    'SUBSCRIPTION',
    'LANGGANAN',
    'BILLING',
  };

  String get _categoryLabel {
    final k = notif.kategori.trim().toUpperCase();
    if (_langganan.contains(k)) return 'Langganan';
    switch (k) {
      case 'PROMO':
        return 'Promo';
      case 'INFO':
        return 'Info';
      case 'TRANSAKSI':
        return 'Transaksi';
      default:
        return 'Pengumuman';
    }
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = _resolveImageUrl(notif.imageUrl);
    final canAskAboutPromo =
        notif.isPromo &&
        context.select<AuthProvider, bool>((auth) => auth.actorType == 'user');
    final hasAction = NotificationNavigationService.hasUsefulAction(
      notif.payload,
    );
    final buttonLabel = hasAction
        ? (notif.ctaLabel?.trim().isNotEmpty == true
              ? notif.ctaLabel!.trim()
              : 'Buka Selengkapnya')
        : 'Selesai';

    return AppScaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail $_categoryLabel',
          style: const TextStyle(
            fontWeight: AppFont.w700,
            fontSize: 17,
            color: AppPalette.ink,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageUrl != null)
              TappableNotificationImage(
                imageUrl: imageUrl,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AppCachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 1280,
                    maxWidthDiskCache: 1280,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _categoryLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: AppFont.w600,
                        color: AppPalette.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F3F5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: AppPalette.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          DateFormat(
                            'EEEE, d MMMM yyyy',
                            'id_ID',
                          ).format(notif.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF4A5563),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    notif.judul,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: AppFont.w700,
                      height: 1.35,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    notif.pesan,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: Color(0xFF374151),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasAction || !canAskAboutPromo)
                Center(
                  child: Container(
                    width: 220,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: AppPalette.heroGradient,
                      ),
                    ),
                    child: ElevatedButton(
                      onPressed: () async {
                        if (hasAction) {
                          await NotificationNavigationService.open(
                            notif.payload,
                          );
                          return;
                        }
                        if (context.mounted) Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        buttonLabel,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: AppFont.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              if (canAskAboutPromo) ...[
                if (hasAction) const SizedBox(height: 8),
                SizedBox(
                  height: 50,
                  child: hasAction
                      ? OutlinedButton.icon(
                          onPressed: () => _openPromoChat(context),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Tanya promo ini'),
                        )
                      : FilledButton.icon(
                          onPressed: () => _openPromoChat(context),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Tanya promo ini'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openPromoChat(BuildContext context) {
    final title = String.fromCharCodes(notif.judul.trim().runes.take(200));
    final id = String.fromCharCodes(notif.masterId.trim().runes.take(80));
    final subject = title.isEmpty ? 'promo ini' : 'promo “$title”';
    final reference = id.isEmpty ? '' : '\nReferensi promo: $id';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportChatScreen(
          initialDraft: 'Halo, saya ingin bertanya tentang $subject.$reference',
        ),
      ),
    );
  }

  String? _resolveImageUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    return ApiClient.resolveImageVariantUrl(path, width: 1280, quality: 82);
  }
}
