import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

const _reminderWindowDays = 7;
const _expiryMascot = MascotAssets.robot;

/// Popup tengah bergaya kartu hitung mundur.
/// Maskot menyembul di tepi atas, angka sisa hari besar di tengah, lalu tombol OK.
class MembershipExpiryDialog {
  const MembershipExpiryDialog._();

  static Future<void> showIfNeeded(BuildContext context) async {
    final access = context.read<SubscriptionProvider>().access;
    if (access == null || access.isExpired) return;
    if (access.daysLeft < 0 || access.daysLeft > _reminderWindowDays) return;
    if (!context.mounted) return;

    final days = access.daysLeft;
    final title = access.isTrial
        ? 'Masa trial Anda sebentar lagi berakhir'
        : 'Paket Anda sebentar lagi berakhir';
    // Kalimat dibuat ringan: memberi tahu, tanpa mendesak untuk membayar.
    final detail = access.isTrial
        ? days == 0
              ? 'Trial Anda berakhir hari ini. Terima kasih sudah mencoba Piposmart.'
              : 'Tersisa $days hari untuk mencoba semua fitur. Terima kasih sudah mencoba Piposmart.'
        : days == 0
        ? 'Paket ${access.planNama} Anda berakhir hari ini. Perpanjang kapan saja agar operasional tetap lancar.'
        : 'Paket ${access.planNama} Anda berakhir $days hari lagi. Perpanjang kapan saja agar operasional tetap lancar.';

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (dialogContext, _, _) => Center(
        child: Material(
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36),
            child: SizedBox(
              width: 300,
              child: Stack(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 52),
                    padding: const EdgeInsets.fromLTRB(22, 64, 22, 22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x26000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CountdownBadge(days: days),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: AppFont.w800,
                            color: AppPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          detail,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppPalette.muted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppPalette.ink,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text(
                              'OK',
                              style: TextStyle(fontWeight: AppFont.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Image.asset(
                      _expiryMascot,
                      height: 104,
                      fit: BoxFit.contain,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}

class _CountdownBadge extends StatelessWidget {
  const _CountdownBadge({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final isToday = days == 0;
    return Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppPalette.primary, width: 4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$days',
            style: const TextStyle(
              fontSize: 30,
              height: 1,
              fontWeight: AppFont.w800,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isToday ? 'hari ini' : 'hari',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: AppFont.w800,
              color: AppPalette.muted,
            ),
          ),
        ],
      ),
    );
  }
}
