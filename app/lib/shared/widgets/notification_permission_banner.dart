import 'package:flutter/material.dart';
import '../../core/theme/app_font.dart';
import '../../core/theme/app_palette.dart';

class NotificationPermissionBanner extends StatelessWidget {
  const NotificationPermissionBanner({
    super.key,
    required this.onEnable,
    this.isBusy = false,
  });

  final VoidCallback onEnable;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                color: AppPalette.primaryDeep,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Notifikasi perangkat belum aktif',
                      style: TextStyle(fontSize: 13, fontWeight: AppFont.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pesan tetap ada di sini. Aktifkan izin agar pemberitahuan penting muncul di perangkat.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: AppFont.w400,
                      ),
                    ),
                    TextButton(
                      onPressed: isBusy ? null : onEnable,
                      child: Text(isBusy ? 'Memeriksa…' : 'Aktifkan'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
