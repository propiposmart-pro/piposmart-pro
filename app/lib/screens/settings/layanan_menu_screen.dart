import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:provider/provider.dart';

import '../operational/services/service_list_screen.dart';
import 'diskon/diskon_list_screen.dart';
import 'item/item_list_screen.dart';
import 'parfum/parfum_list_screen.dart';
import 'rak/rak_list_screen.dart';

class LayananMenuScreen extends StatelessWidget {
  const LayananMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final outletName =
        context.watch<AppProvider>().outlet?.nama ?? 'Outlet Anda';

    return AppScaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppPalette.ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Layanan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 18,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _buildGreeting(outletName),
          const SizedBox(height: 10),
          const Text(
            'Kategori Pengaturan',
            style: TextStyle(
              color: AppPalette.ink,
              fontSize: 15,
              fontWeight: AppFont.w800,
            ),
          ),
          const SizedBox(height: 12),
          _buildMenu(
            context,
            icon: Icons.sell_rounded,
            title: 'Layanan',
            caption: 'Kelola paket cuci dan harga',
            page: const ServiceListScreen(),
          ),
          _buildMenu(
            context,
            icon: Icons.opacity_rounded,
            title: 'Parfum',
            caption: 'Pilih wewangian laundry',
            page: const ParfumListScreen(),
          ),
          _buildMenu(
            context,
            icon: Icons.checkroom_rounded,
            title: 'Item yang Dicuci',
            caption: 'Daftar jenis item cucian',
            page: const ItemListScreen(),
          ),
          _buildMenu(
            context,
            icon: Icons.shelves,
            title: 'Rak Penyimpanan',
            caption: 'Atur lokasi rak cucian',
            page: const RakListScreen(),
          ),
          _buildMenu(
            context,
            icon: Icons.percent_rounded,
            title: 'Diskon',
            caption: 'Atur diskon',
            page: const DiskonListScreen(),
          ),
        ],
      ),
    );
  }

  Widget _buildGreeting(String outletName) {
    return ManagementCard(
      child: Row(
        children: [
          Image.asset(
            'assets/asset_piposmartPro/mascots/mascot_robot.webp',
            width: 60,
            height: 60,
            errorBuilder: (_, _, _) => const ManagementIconTile(
              icon: Icons.local_laundry_service_rounded,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hai, $outletName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Kelola seluruh layanan laundry Anda di sini.',
                  style: TextStyle(
                    color: AppPalette.muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenu(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String caption,
    required Widget page,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: managementBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ManagementIconTile(icon: icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        caption,
                        style: const TextStyle(
                          color: AppPalette.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
