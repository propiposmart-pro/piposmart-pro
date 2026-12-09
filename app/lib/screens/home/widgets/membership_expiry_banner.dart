import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';

const _reminderWindowDays = 7;

class MembershipExpiryBanner extends StatelessWidget {
  const MembershipExpiryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final access = context.watch<SubscriptionProvider>().access;
    if (access == null || access.isExpired) return const SizedBox.shrink();
    if (access.daysLeft < 0 || access.daysLeft > _reminderWindowDays) {
      return const SizedBox.shrink();
    }

    final days = access.daysLeft;
    final title = access.isTrial
        ? 'Masa trial hampir habis'
        : 'Paket hampir habis';
    final detail = days == 0
        ? '${access.isTrial ? 'Trial' : access.planNama} berakhir hari ini'
        : '${access.isTrial ? 'Trial' : access.planNama} berakhir $days hari lagi';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppPalette.warning.withValues(alpha: 0.5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppPalette.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.hourglass_bottom_rounded,
                size: 18,
                color: AppPalette.warning,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.muted,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, '/membership'),
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.primary,
                textStyle: const TextStyle(fontWeight: AppFont.w800),
              ),
              child: const Text('Perpanjang'),
            ),
          ],
        ),
      ),
    );
  }
}
