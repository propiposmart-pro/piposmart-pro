import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/shared/widgets/management_ui.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class KelolaKaryawanScreen extends StatelessWidget {
  const KelolaKaryawanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final outletName =
        context.watch<AppProvider>().outlet?.nama ?? 'Outlet Anda';
    final isEmployee = auth.actorType == 'pegawai';
    final menus = <_MenuData>[
      if (isEmployee) ...[
        _MenuData(
          icon: Icons.fact_check_rounded,
          title: 'Absensi Saya',
          subtitle: 'Lakukan absen masuk, pulang, dan lihat riwayat kehadiran',
          route: '/employee-attendance',
        ),
        _MenuData(
          icon: Icons.assignment_turned_in_rounded,
          title: 'Performa Saya',
          subtitle: 'Lihat progress pekerjaan dan transaksi yang dikerjakan',
          route: '/pegawai-log-kerja',
        ),
      ] else ...[
        if (auth.hasAccess('pegawai', 'read'))
          _MenuData(
            icon: Icons.fact_check_rounded,
            title: 'Kelola Absen',
            subtitle: 'Catat dan pantau kehadiran karyawan',
            route: '/pegawai-absen',
          ),
        if (auth.hasAccess('pegawai', 'read'))
          _MenuData(
            icon: Icons.assignment_turned_in_rounded,
            title: 'Performa Karyawan',
            subtitle: 'Pantau aktivitas dan pekerjaan karyawan',
            route: '/pegawai-log-kerja',
          ),
        if (auth.isOwnerOrAdmin)
          _MenuData(
            icon: Icons.payments_rounded,
            title: 'Penggajian',
            subtitle: 'Ringkasan upah dan pembayaran karyawan',
            route: '/pegawai-gaji',
          ),
      ],
    ];

    return AppScaffold(
      backgroundColor: AppPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Absensi & Payroll',
          style: TextStyle(
            color: AppPalette.ink,
            fontWeight: AppFont.w800,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          ManagementGreeting(
            outletName: outletName,
            caption: isEmployee
                ? 'Lihat absensi dan performa kerja Anda.'
                : 'Kelola absensi, performa, dan penggajian karyawan.',
            fallbackIcon: Icons.groups_rounded,
          ),
          if (menus.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Menu Karyawan',
              style: TextStyle(
                color: AppPalette.ink,
                fontSize: 15,
                fontWeight: AppFont.w800,
              ),
            ),
            const SizedBox(height: 12),
            for (final menu in menus)
              ManagementMenuTile(
                icon: menu.icon,
                title: menu.title,
                caption: menu.subtitle,
                onTap: () => Navigator.pushNamed(context, menu.route),
              ),
          ],
        ],
      ),
    );
  }
}

class _MenuData {
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  const _MenuData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });
}
