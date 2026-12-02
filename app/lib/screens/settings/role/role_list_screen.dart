import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/settings/role/widgets/role_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/role_provider.dart';
import '../../../data/models/role_model.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

// Modul yang bisa diatur di form role, dengan label yang tampil di kartu.
// Urutan di sini juga menentukan urutan chip modul.
const List<MapEntry<String, String>> _roleModules = [
  MapEntry('transaksi', 'Kasir POS'),
  MapEntry('pelanggan', 'Pelanggan'),
  MapEntry('pengeluaran', 'Pengeluaran'),
  MapEntry('layanan_&_konfigurasi', 'Layanan'),
  MapEntry('pegawai', 'Pegawai'),
  MapEntry('laporan', 'Laporan'),
];

class RoleListScreen extends StatefulWidget {
  const RoleListScreen({super.key});

  @override
  State<RoleListScreen> createState() => _RoleListScreenState();
}

class _RoleListScreenState extends State<RoleListScreen> {
  static const Color _ink = Color(0xFF2C3E50);
  static const Color _muted = Color(0xFF8B98A8);
  static const Color _track = Color(0xFFEEF1F5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        final provider = context.read<RoleProvider>();
        await provider.fetchRoles();

        if (mounted && provider.errorMessage != null) {
          CustomToast.show(
            context,
            message: provider.errorMessage!,
            isError: true,
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoleProvider>();
    final bool showAddButton = provider.errorMessage == null;

    return AppScaffold(
      backgroundColor: AppPalette.primaryDeep,
      body: Column(
        children: [
          _buildHero(provider),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Expanded(child: _buildListArea(provider)),
                  if (showAddButton) _buildAddButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(RoleProvider provider) {
    final int roleCount = provider.roles.length;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppPalette.primaryDeep, AppPalette.primary],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _circleIconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      "Hak Akses & Role",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Text(
                  "Kendalikan modul apa saja yang dapat dibuka setiap posisi di outlet Anda.",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      icon: Icons.admin_panel_settings_outlined,
                      value: "$roleCount Role",
                      label: "Terdaftar aktif",
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard(
                      icon: Icons.grid_view_rounded,
                      value: "${_roleModules.length} Modul",
                      label: "Sistem outlet",
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListArea(RoleProvider provider) {
    return RefreshIndicator(
      onRefresh: () => provider.fetchRoles(),
      color: AppPalette.primary,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Daftar Peran",
                  style: TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              if (provider.roles.isNotEmpty)
                const Text(
                  "Ketuk peran untuk atur izin",
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (provider.isLoading && provider.roles.isEmpty)
            const ManagementListSkeleton(showSearch: false, itemCount: 4)
          else if (provider.errorMessage != null)
            _buildErrorState(provider.errorMessage!)
          else if (provider.roles.isEmpty)
            _buildEmptyState()
          else
            ...provider.roles.map(
              (role) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildRoleCard(role),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 40),
          const Icon(Icons.lock_person_rounded, size: 70, color: Colors.amber),
          const SizedBox(height: 16),
          const Text(
            "Akses Terbatas",
            style: TextStyle(fontSize: 18, fontWeight: AppFont.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 14),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primarySoft,
              elevation: 0,
              foregroundColor: AppPalette.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text("KEMBALI KE PENGATURAN"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppPalette.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.admin_panel_settings_outlined,
              size: 34,
              color: AppPalette.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "Belum ada role",
            style: TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: AppFont.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Buat role pertama untuk mengatur akses karyawan.",
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Set<String> _activeModuleKeys(Role role) {
    const mapping = {
      'layanan': 'layanan_&_konfigurasi',
      'item': 'layanan_&_konfigurasi',
      'parfum': 'layanan_&_konfigurasi',
      'diskon': 'layanan_&_konfigurasi',
      'pembayaran': 'layanan_&_konfigurasi',
      'metode_pembayaran': 'layanan_&_konfigurasi', // fallback
    };
    final validKeys = _roleModules.map((m) => m.key).toSet();
    final Set<String> active = {};
    role.permissions.forEach((key, actions) {
      if (actions.isNotEmpty) {
        final String uiKey = mapping[key] ?? key;
        if (validKeys.contains(uiKey)) active.add(uiKey);
      }
    });
    return active;
  }

  Widget _buildRoleCard(Role role) {
    final Set<String> active = _activeModuleKeys(role);
    final List<String> activeLabels = _roleModules
        .where((m) => active.contains(m.key))
        .map((m) => m.value)
        .toList();
    final int moduleCount = activeLabels.length;
    final int totalModules = _roleModules.length;
    final bool isFull = moduleCount == totalModules;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RoleFormScreen(existingRole: role),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isFull
                  ? AppPalette.primaryBorder
                  : const Color(0xFFEDEFF2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isFull
                          ? AppPalette.primary
                          : AppPalette.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.shield_outlined,
                      color: isFull ? Colors.white : AppPalette.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                role.nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 15,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppPalette.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                "$moduleCount/$totalModules Modul",
                                style: const TextStyle(
                                  color: AppPalette.primary,
                                  fontSize: 10,
                                  fontWeight: AppFont.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isFull
                              ? "Akses penuh ke seluruh modul outlet"
                              : "Akses ke $moduleCount dari $totalModules modul outlet",
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: "Hapus role",
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.grey.shade500,
                      size: 20,
                    ),
                    onPressed: () => _confirmDelete(role.id, role.nama),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: List.generate(totalModules, (i) {
                  final bool filled = i < moduleCount;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(
                        right: i == totalModules - 1 ? 0 : 4,
                      ),
                      height: 5,
                      decoration: BoxDecoration(
                        color: filled ? AppPalette.primary : _track,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    isFull ? "Semua modul aktif" : "Ketuk untuk mengatur",
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                  const Spacer(),
                  const Text(
                    "Atur",
                    style: TextStyle(
                      color: AppPalette.primary,
                      fontSize: 12,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppPalette.primary,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return Container(
      width: double.infinity,
      color: const Color(0xFFF8FAFC),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RoleFormScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text(
                "Buat Role Baru",
                style: TextStyle(fontWeight: AppFont.w800, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(String id, String name) {
    HapticFeedback.heavyImpact();
    final scaffoldContext = context;
    showDialog(
      context: context,
      builder: (dContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          "Hapus Role?",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: Text(
          "Apakah Anda yakin ingin menghapus role '$name'? Role yang masih digunakan oleh pegawai tidak dapat dihapus.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dContext),
            child: const Text(
              "BATAL",
              style: TextStyle(color: Colors.grey, fontWeight: AppFont.w700),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final provider = scaffoldContext.read<RoleProvider>();
              Navigator.pop(dContext);
              final res = await provider.deleteRole(id);
              if (!mounted) return;
              if (res['success']) {
                CustomToast.show(
                  scaffoldContext,
                  message: "Role berhasil dihapus",
                );
              } else {
                CustomToast.show(
                  scaffoldContext,
                  message: res['message'],
                  isError: true,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: const Text(
              "HAPUS",
              style: TextStyle(color: Colors.white, fontWeight: AppFont.w700),
            ),
          ),
        ],
      ),
    );
  }
}
