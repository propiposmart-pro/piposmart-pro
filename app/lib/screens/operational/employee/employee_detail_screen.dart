// ignore_for_file: use_build_context_synchronously
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/data/models/pegawai_model.dart';
import 'package:piposmart_pro/screens/operational/employee/widgets/employee_form_screen.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/pegawai_provider.dart';
import '../../../providers/role_provider.dart';

class EmployeeDetailScreen extends StatefulWidget {
  final Pegawai emp;

  const EmployeeDetailScreen({super.key, required this.emp});

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen> {
  bool? _pendingActive;

  bool _actionBusy = false;

  Pegawai _resolveEmp() =>
      context.read<PegawaiProvider>().employeeByIdOr(widget.emp.id, widget.emp);

  Future<void> _toggleStatus(bool value) async {
    final provider = context.read<PegawaiProvider>();

    setState(() => _pendingActive = value);

    final res = await provider.updateEmployeeStatus(
      employee: _resolveEmp(),
      isActive: value,
    );

    if (!mounted) return;

    // Lepas override: build akan mengambil status asli dari provider
    // (sukses = status baru, gagal = status lama otomatis ter-revert).
    setState(() => _pendingActive = null);

    CustomToast.show(
      context,
      message: res['success'] == true
          ? (res['message'] ?? 'Status karyawan berhasil diperbarui')
          : (res['message'] ?? 'Gagal memperbarui status karyawan'),
      isError: res['success'] != true,
    );
  }

  @override
  Widget build(BuildContext context) {
    // watch → layar rebuild otomatis saat data pegawai berubah di provider
    // (mis. setelah edit atau toggle status).
    final employees = context.watch<PegawaiProvider>().employees;
    final emp = employees.firstWhere(
      (e) => e.id == widget.emp.id,
      orElse: () => widget.emp,
    );
    final bool isActive = _pendingActive ?? (emp.status == 1);
    final String loginLabel = emp.type == 'addon'
        ? (emp.activeUntil != null && emp.activeUntil!.isAfter(DateTime.now())
              ? 'Login aktif s/d ${PegawaiProvider.formatDateOrDash(emp.activeUntil)}'
              : 'Login add-on sudah habis')
        : 'Login selamanya selama status aktif';

    return AppScaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: AppPalette.ink, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Detail karyawan',
          style: TextStyle(
            color: AppPalette.ink,
            fontWeight: AppFont.w800,
            fontSize: 16,
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          40 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _sectionCard(child: _profileRow(emp)),
          const SizedBox(height: 16),
          _sectionCard(child: _statusRow(isActive, loginLabel)),
          const SizedBox(height: 16),
          _panel(
            title: 'Informasi karyawan',
            children: [
              _infoRow(
                Icons.email_outlined,
                'Email',
                emp.email.isEmpty ? '-' : emp.email,
              ),
              _infoRow(
                Icons.phone_outlined,
                'Telepon',
                emp.nohp.isEmpty ? '-' : emp.nohp,
              ),
              _infoRow(
                Icons.cake_outlined,
                'Tanggal lahir',
                PegawaiProvider.formatDateOrDash(emp.tanggalLahir),
                last: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _panel(
            title: 'Akses',
            children: [
              _navRow(
                Icons.shield_outlined,
                'Hak akses modul',
                () => _showPermissionSheet(context),
              ),
              _navRow(
                Icons.logout_rounded,
                'Paksa logout',
                () => _forceLogout(context),
                last: true,
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () => _confirmDelete(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text(
                'Hapus karyawan',
                style: TextStyle(fontWeight: AppFont.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.danger,
                side: BorderSide(
                  color: AppPalette.danger.withValues(alpha: 0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({required Widget child}) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFEDEFF3)),
    ),
    child: child,
  );

  Widget _profileRow(Pegawai emp) {
    final initial = emp.nama.trim().isEmpty
        ? '?'
        : emp.nama.trim()[0].toUpperCase();
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            initial,
            style: const TextStyle(
              color: AppPalette.primary,
              fontSize: 22,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                emp.nama,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 18,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                emp.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Text(
                '${emp.role?.nama ?? 'Staff'} · ${emp.type == 'base' ? 'Base' : 'Add-on'}',
                style: const TextStyle(
                  color: AppPalette.primary,
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Edit',
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EmployeeFormScreen(existing: emp),
              ),
            );
            if (!mounted) return;
            await context.read<PegawaiProvider>().fetchEmployees();
          },
          icon: const Icon(Icons.edit_outlined, color: AppPalette.primary),
        ),
      ],
    );
  }

  Widget _statusRow(bool isActive, String loginLabel) {
    final color = isActive ? AppPalette.success : AppPalette.muted;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isActive ? 'Akun aktif' : 'Akun nonaktif',
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: AppFont.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                loginLabel,
                style: const TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Switch(
          value: isActive,
          activeThumbColor: Colors.white,
          activeTrackColor: AppPalette.primary,
          onChanged: _pendingActive != null ? null : _toggleStatus,
        ),
      ],
    );
  }

  Widget _navRow(
    IconData icon,
    String title,
    VoidCallback onTap, {
    bool last = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0xFFF5EEF0))),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppPalette.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 14,
                  fontWeight: AppFont.w700,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppPalette.muted),
          ],
        ),
      ),
    );
  }

  Widget _panel({required String title, required List<Widget> children}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(title),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFEDEFF3)),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _sectionHeading(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 14,
          decoration: BoxDecoration(
            color: AppPalette.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 14,
            fontWeight: AppFont.w800,
          ),
        ),
      ],
    ),
  );

  Widget _infoRow(
    IconData icon,
    String label,
    String value, {
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFF5EEF0))),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFFBF5F6),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 17, color: AppPalette.primary),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(color: AppPalette.muted, fontSize: 12.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 13.5,
                fontWeight: AppFont.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPermissionSheet(BuildContext context) {
    final permissions = widget.emp.role?.permissions ?? {};
    final roleName = widget.emp.role?.nama ?? 'Staff';
    final totalAksi = permissions.values.fold<int>(
      0,
      (sum, v) => sum + (v is List ? v.length : 0),
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.82,
          decoration: const BoxDecoration(
            color: Color(0xFFFCF9FA),
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE3D9DC),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppPalette.heroGradient,
                        ),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hak akses modul',
                            style: const TextStyle(
                              color: AppPalette.ink,
                              fontSize: 16,
                              fontWeight: AppFont.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Role $roleName · ${permissions.length} modul · $totalAksi izin',
                            style: const TextStyle(
                              color: AppPalette.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppPalette.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    4,
                    20,
                    24 + MediaQuery.viewPaddingOf(ctx).bottom,
                  ),
                  children: [
                    if (permissions.isEmpty)
                      _permissionEmptyCard()
                    else
                      ...permissions.entries.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _permissionCard(entry.key, entry.value),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _permissionCard(String moduleKey, dynamic actionsValue) {
    final actions = actionsValue is List ? actionsValue : const [];
    final moduleLabel = RoleProvider.moduleLabel(moduleKey);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0E4E7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.grid_view_rounded,
                  size: 17,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  moduleLabel,
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              Text(
                '${actions.length} izin',
                style: const TextStyle(
                  color: AppPalette.muted,
                  fontSize: 11.5,
                  fontWeight: AppFont.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: actions.map<Widget>((action) {
              final text = RoleProvider.actionLabel(
                action.toString(),
                module: moduleKey,
              );
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F7FA),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: AppPalette.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      text,
                      style: const TextStyle(
                        color: AppPalette.ink,
                        fontSize: 11.5,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _permissionEmptyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0E4E7)),
      ),
      child: const Column(
        children: [
          Icon(Icons.lock_outline_rounded, color: AppPalette.muted, size: 28),
          SizedBox(height: 10),
          Text(
            'Role ini belum punya permission yang tercatat.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppPalette.muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Karyawan?'),
        content: Text('Data "${widget.emp.nama}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('BATAL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'HAPUS',
              style: TextStyle(color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !context.mounted || _actionBusy) return;

    setState(() => _actionBusy = true);
    final res = await context.read<PegawaiProvider>().deleteEmployee(
      widget.emp.id,
    );
    if (!context.mounted) return;
    setState(() => _actionBusy = false);

    final bool ok = res['success'] == true;
    // Tampilkan toast SEBELUM pop (overlay root bertahan setelah route ditutup).
    CustomToast.show(
      context,
      message:
          res['message'] ??
          (ok ? 'Karyawan dihapus' : 'Gagal menghapus karyawan'),
      isError: !ok,
    );
    // Tutup layar HANYA bila hapus berhasil.
    if (ok) {
      Navigator.pop(context);
    }
  }

  Future<void> _forceLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Paksa Logout?'),
        content: Text(
          'Karyawan "${widget.emp.nama}" akan dikeluarkan dari semua sesi aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('BATAL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'LOGOUT',
              style: TextStyle(color: AppPalette.warning),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted || _actionBusy) return;

    setState(() => _actionBusy = true);
    final res = await context.read<PegawaiProvider>().forceLogoutEmployee(
      widget.emp.id,
    );

    if (!context.mounted) return;
    setState(() => _actionBusy = false);

    final bool ok = res['success'] == true;
    CustomToast.show(
      context,
      message:
          res['message'] ??
          (ok ? 'Sesi karyawan diakhiri' : 'Gagal memaksa logout karyawan'),
      isError: !ok,
    );
  }
}
