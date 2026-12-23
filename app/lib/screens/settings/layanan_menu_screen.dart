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
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Layanan',
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: AppFont.size(18),
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          ManagementGreeting(
            outletName: outletName,
            caption: 'Kelola seluruh layanan Anda di sini.',
            fallbackIcon: Icons.local_laundry_service_rounded,
          ),
          const SizedBox(height: 10),
          Text(
            'Kategori Pengaturan',
            style: TextStyle(
              color: AppPalette.ink,
              fontSize: AppFont.size(15),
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

  Widget _buildMenu(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String caption,
    required Widget page,
  }) {
    return ManagementMenuTile(
      icon: icon,
      title: title,
      caption: caption,
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
    );
  }
}
