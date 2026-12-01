import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/addon_gate_helper.dart';
import 'package:piposmart_pro/providers/addon_provider.dart';
import 'package:piposmart_pro/providers/inventory_provider.dart';
import 'package:piposmart_pro/shared/widgets/addon_locked_placeholder.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Satu pintu UI untuk seluruh halaman Inventory.
///
/// Gate lokal memberi tampilan cepat, sedangkan [InventoryProvider.addonRequired]
/// adalah fallback otoritatif ketika API mengembalikan 402 karena entitlement
/// lokal stale atau belum selesai dimuat.
class InventoryAddonGuard extends StatelessWidget {
  final Widget child;

  const InventoryAddonGuard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final hasAddon = context.watch<AddonProvider>().isFeatureActive(
      'INVENTORY',
    );
    final allowedLocally = hasAddonAccess(context: context, hasAddon: hasAddon);

    if (!inventory.addonRequired && allowedLocally) return child;

    return const InventoryAddonLockedScreen();
  }
}

class InventoryAddonLockedScreen extends StatelessWidget {
  const InventoryAddonLockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppPalette.ink,
            size: 20,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Inventory',
          style: TextStyle(
            color: AppPalette.ink,
            fontWeight: AppFont.w800,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: AddonLockedPlaceholder(
        title: 'Add-on Inventory',
        message:
            'Upgrade paket membership Inventory untuk mengelola persediaan dan memantau pergerakan stok operasional laundry.',
        features: const [
          'Pencatatan stok masuk, keluar, dan penyesuaian',
          'Stock opname serta riwayat pergerakan barang',
          'Peringatan stok menipis dan analitik inventory',
        ],
        onActionTap: () => Navigator.pushNamed(context, '/membership', arguments: 'INVENTORY'),
      ),
    );
  }
}
