import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/providers/addon_provider.dart';
import 'package:piposmart_pro/providers/app_provider.dart';

bool shouldEnforceAddonLock(BuildContext context) {
  // Paket subscription sudah memperhitungkan trial (trial = fitur Pro),
  // jadi bila status sudah dimuat, kunci selalu mengikuti paket.
  if (context.read<AddonProvider>().hasPlanFeatures) return true;
  final outlet = context.read<AppProvider>().outlet;
  if (outlet == null) return true;
  if (outlet.activatedAt != null) return true;
  return !DateTime.now().isBefore(outlet.trialExpiresAt);
}

bool hasAddonAccess({required BuildContext context, required bool hasAddon}) {
  return !shouldEnforceAddonLock(context) || hasAddon;
}
