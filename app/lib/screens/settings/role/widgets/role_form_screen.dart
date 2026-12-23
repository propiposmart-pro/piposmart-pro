import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../data/models/role_model.dart';
import '../../../../providers/role_provider.dart';
import '../../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class RoleFormScreen extends StatefulWidget {
  final Role? existingRole;
  const RoleFormScreen({super.key, this.existingRole});

  @override
  State<RoleFormScreen> createState() => _RoleFormScreenState();
}

class _RoleFormScreenState extends State<RoleFormScreen> {
  static const Color _ink = Color(0xFF2C3E50);
  static const Color _muted = Color(0xFF8B98A8);
  static const Color _border = Color(0xFFEDEFF2);
  static const Color _sheet = Color(0xFFF8FAFC);

  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  bool _isLoading = false;

  // Definisi modul UI dan mapping-nya ke key backend
  final Map<String, List<String>> _uiModuleMapping = {
    'transaksi': ['transaksi'],
    'pelanggan': ['pelanggan'],
    'pengeluaran': ['pengeluaran'],
    'layanan_&_konfigurasi': ['layanan', 'item', 'parfum', 'diskon'],
    'pegawai': ['pegawai'],
    'absensi': ['absensi'],
    'payroll': ['payroll'],
    'inventory': ['inventory'],
    'laporan': ['laporan'],
    'membership': ['membership'],
  };

  // Modul yang dulu belum ada di form; selalu disimpan eksplisit (meski
  // kosong) supaya API tidak memakai aturan kompatibilitas role lama.
  static const _explicitModules = [
    'absensi',
    'payroll',
    'inventory',
    'membership',
  ];

  List<String> get _uiModules => _uiModuleMapping.keys.toList();

  final List<String> _commonActions = ['create', 'read', 'update', 'delete'];
  Map<String, List<String>> _selectedPermissions = {};

  // Modul yang sedang dibuka (satu saja, seperti accordion)
  String? _expandedModule;

  static const Map<String, String> _moduleLabels = {
    'transaksi': 'Transaksi',
    'pelanggan': 'Pelanggan',
    'pengeluaran': 'Pengeluaran',
    'layanan_&_konfigurasi': 'Layanan & Konfigurasi',
    'pegawai': 'Karyawan',
    'absensi': 'Absensi',
    'payroll': 'Payroll',
    'inventory': 'Inventory',
    'laporan': 'Laporan',
    'membership': 'Membership',
  };

  static const Map<String, IconData> _moduleIcons = {
    'transaksi': Icons.receipt_long_rounded,
    'pelanggan': Icons.people_alt_rounded,
    'pengeluaran': Icons.payments_rounded,
    'layanan_&_konfigurasi': Icons.tune_rounded,
    'pegawai': Icons.badge_rounded,
    'absensi': Icons.fact_check_outlined,
    'payroll': Icons.account_balance_wallet_outlined,
    'inventory': Icons.inventory_2_outlined,
    'laporan': Icons.bar_chart_rounded,
    'membership': Icons.workspace_premium_rounded,
  };

  static const Map<String, String> _actionLabels = {
    'all': 'Semua akses',
    'create': 'Buat',
    'read': 'Lihat',
    'update': 'Ubah',
    'delete': 'Hapus',
    'update_status': 'Ubah status',
    'update_delivery_fee': 'Ubah biaya antar/jemput',
    'update_detail': 'Ubah layanan, jumlah & harga',

    'read_home_summary': 'Ringkasan beranda',
    'read_daily_summary': 'Ringkasan harian',
    'read_sales_summary': 'Ringkasan penjualan',
    'read_omset': 'Laporan Penjualan',
    'read_pengeluaran': 'Laporan Pengeluaran',
    'read_pendapatan': 'Laporan Pendapatan',
    'read_profit_loss': 'Laporan Laba Rugi',
    'read_keuntungan': 'Laporan Keuntungan',
    'read_transaction': 'Laporan Transaksi',
    'read_service_summary': 'Laporan Ringkasan Layanan',
    'read_customer': 'Laporan Pelanggan',
    'read_debt': 'Laporan Piutang',
    'read_analisa_omset': 'Laporan Analisa Omset',
  };

  @override
  void initState() {
    super.initState();
    if (widget.existingRole != null) {
      _namaController.text = widget.existingRole!.nama;

      // Map existing backend permissions to UI modules
      widget.existingRole!.permissions.forEach((backendKey, actions) {
        // Cari UI module mana yang mengandung backend key ini
        String? uiModule;
        _uiModuleMapping.forEach((key, list) {
          if (list.contains(backendKey)) uiModule = key;
        });

        if (uiModule != null) {
          if (!_selectedPermissions.containsKey(uiModule)) {
            _selectedPermissions[uiModule!] = [];
          }
          for (var action in actions) {
            if (!_selectedPermissions[uiModule]!.contains(action)) {
              _selectedPermissions[uiModule]!.add(action);
            }
          }
        }
      });
    }
    // Role lama belum punya Absensi/Payroll: tampilkan izin yang selama ini
    // berlaku (mengikuti Karyawan) supaya tidak hilang saat disimpan ulang.
    final legacy = widget.existingRole?.permissions;
    if (legacy != null) {
      final pegawai = (legacy['pegawai'] as List?)?.cast<String>() ?? const [];
      for (final module in const ['absensi', 'payroll']) {
        if (legacy.containsKey(module)) continue;
        final carried = pegawai
            .where((a) => const ['all', 'read', 'update'].contains(a))
            .toList();
        if (carried.isNotEmpty) _selectedPermissions[module] = carried;
      }
    }
    _expandedModule = _uiModules.first;
  }

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  List<String> _availableActions(String moduleName) {
    if (moduleName == 'membership') {
      // Lihat status/riwayat paket, dan beli/perpanjang paket.
      return ['all', 'read', 'update'];
    }
    if (moduleName == 'laporan') {
      return [
        'all',
        // Laporan: urutan tetap, prioritas utama
        'read_omset',
        'read_analisa_omset',
        'read_pengeluaran',
        'read_pendapatan',
        // Laporan lainnya
        'read_profit_loss',
        'read_keuntungan',
        'read_transaction',
        'read_service_summary',
        'read_customer',
        'read_debt',
        // Ringkasan
        'read_sales_summary',
        'read_daily_summary',
        'read_home_summary',
      ];
    }
    if (moduleName == 'absensi' || moduleName == 'payroll') {
      return ['all', 'read', 'update'];
    }
    final actions = ['all', ..._commonActions];
    if (moduleName == 'transaksi') {
      actions.addAll([
        'update_status',
        'update_delivery_fee',
        'update_detail',
        'update_tanggal',
      ]);
    }
    return actions;
  }

  void _togglePermission(String module, String action) {
    HapticFeedback.lightImpact();
    setState(() {
      if (!_selectedPermissions.containsKey(module)) {
        _selectedPermissions[module] = [];
      }

      if (action == 'all') {
        if (_selectedPermissions[module]!.contains('all')) {
          _selectedPermissions[module]!.remove('all');
        } else {
          _selectedPermissions[module] = ['all'];
        }
      } else {
        _selectedPermissions[module]!.remove('all');
        if (_selectedPermissions[module]!.contains(action)) {
          _selectedPermissions[module]!.remove(action);
        } else {
          _selectedPermissions[module]!.add(action);
        }
      }

      if (_selectedPermissions[module]!.isEmpty) {
        _selectedPermissions.remove(module);
      }
    });
  }

  void _enableAllModules() {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedPermissions = {
        for (final module in _uiModules) module: ['all'],
      };
    });
  }

  int get _totalActiveActions =>
      _selectedPermissions.values.fold(0, (sum, list) => sum + list.length);

  String _moduleLabel(String moduleName) {
    return _moduleLabels[moduleName] ?? moduleName.replaceAll('_', ' ').trim();
  }

  String _actionLabel(String action, String moduleName) {
    if (moduleName == 'transaksi' && action == 'delete') return 'Hapus Pesanan';
    if (moduleName == 'transaksi' && action == 'update_tanggal') {
      return 'Ubah Tanggal';
    }
    if (moduleName == 'membership' && action == 'update') return 'Beli paket';
    return _actionLabels[action] ?? action.replaceAll('_', ' ').trim();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedPermissions.isEmpty) {
      CustomToast.show(
        context,
        message: "Minimal pilih satu izin akses",
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    // Transform UI modules back to backend keys
    Map<String, List<String>> finalPermissions = {};
    _selectedPermissions.forEach((uiModule, actions) {
      final backendKeys = _uiModuleMapping[uiModule] ?? [uiModule];
      for (var key in backendKeys) {
        finalPermissions[key] = List<String>.from(actions);
      }
    });

    for (final key in _explicitModules) {
      finalPermissions.putIfAbsent(key, () => <String>[]);
    }

    final res = await context.read<RoleProvider>().saveRole(
      id: widget.existingRole?.id,
      nama: _namaController.text.trim().toUpperCase(),
      permissions: finalPermissions,
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (res['success']) {
        CustomToast.show(context, message: res['message']);
        Navigator.pop(context);
      } else {
        CustomToast.show(context, message: res['message'], isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEdit = widget.existingRole != null;

    return AppScaffold(
      backgroundColor: AppPalette.primaryDeep,
      body: Form(
        key: _formKey,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Column(
            children: [
              _buildHero(isEdit),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: _sheet,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                          children: [
                            _buildNameCard(),
                            const SizedBox(height: 24),
                            _buildModulesHeader(),
                            const SizedBox(height: 12),
                            ..._uiModules.map(
                              (module) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildModuleCard(module),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildSaveBar(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero(bool isEdit) {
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Material(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(context),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      isEdit ? "Edit Role" : "Tambah Role",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      "$_totalActiveActions Izin Aktif",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: AppFont.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Text(
                  "Sesuaikan nama peran dan izin akses modul untuk karyawan Anda.",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNameCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Nama role",
                  style: TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              const Text(
                "Wajib diisi",
                style: TextStyle(
                  color: AppPalette.primary,
                  fontSize: 11,
                  fontWeight: AppFont.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _namaController,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: AppFont.w700,
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? "Nama role wajib diisi"
                : null,
            decoration: InputDecoration(
              hintText: "Contoh: ADMIN / KASIR",
              hintStyle: const TextStyle(color: _muted, fontSize: 14),
              prefixIcon: const Icon(
                Icons.badge_outlined,
                color: _ink,
                size: 20,
              ),
              filled: true,
              fillColor: const Color(0xFFF3F5F8),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppPalette.primary,
                  width: 1.5,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppPalette.danger),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModulesHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            "Hak akses modul",
            style: TextStyle(
              color: _ink,
              fontSize: 16,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        TextButton(
          onPressed: _enableAllModules,
          style: TextButton.styleFrom(
            foregroundColor: AppPalette.primary,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            "Aktifkan semua",
            style: TextStyle(fontSize: 12, fontWeight: AppFont.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildModuleCard(String moduleName) {
    final List<String>? selected = _selectedPermissions[moduleName];
    final bool hasPermission = selected != null && selected.isNotEmpty;
    final bool hasAll = selected?.contains('all') ?? false;
    final bool isOpen = _expandedModule == moduleName;
    final int activeCount = selected?.length ?? 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isOpen ? AppPalette.primaryBorder : _border),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() {
              _expandedModule = isOpen ? null : moduleName;
            }),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hasPermission
                          ? AppPalette.primarySoft
                          : const Color(0xFFF1F3F5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _moduleIcons[moduleName] ?? Icons.apps_rounded,
                      size: 20,
                      color: hasPermission ? AppPalette.primary : _muted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _moduleLabel(moduleName),
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: AppFont.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasAll
                              ? "Semua akses aktif"
                              : "$activeCount izin aktif",
                          style: TextStyle(
                            color: hasPermission
                                ? const Color(0xFF15803D)
                                : _muted,
                            fontSize: 11,
                            fontWeight: AppFont.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isOpen) ...[
            const Divider(height: 1, color: _border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: _availableActions(moduleName).map((action) {
                  // Saat "Semua akses" aktif, semua aksi ikut tercentang.
                  // Aksi satuan dikunci; untuk mengubahnya, matikan dulu
                  // "Semua akses".
                  final bool isSelected =
                      hasAll || (selected?.contains(action) ?? false);
                  final bool locked = hasAll && action != 'all';
                  return CheckboxListTile(
                    dense: true,
                    value: isSelected,
                    onChanged: locked
                        ? null
                        : (_) => _togglePermission(moduleName, action),
                    controlAffinity: ListTileControlAffinity.trailing,
                    activeColor: AppPalette.primary,
                    checkboxShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(
                      _actionLabel(action, moduleName),
                      style: TextStyle(
                        color: action == 'all' ? AppPalette.primary : _ink,
                        fontSize: 13,
                        fontWeight: action == 'all'
                            ? AppFont.w800
                            : AppFont.w500,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSaveBar() {
    return Container(
      width: double.infinity,
      color: _sheet,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleSave,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppPalette.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: AppCircularLoader(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      "Simpan Role",
                      style: TextStyle(fontWeight: AppFont.w800, fontSize: 15),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
