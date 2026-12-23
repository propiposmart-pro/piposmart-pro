import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import '../../../../providers/pegawai_provider.dart';
import '../../../../providers/role_provider.dart';
import '../../../../providers/auth_provider.dart';
import '../../../../providers/app_provider.dart';
import '../../../../providers/payroll_provider.dart';
import '../../../../data/models/pegawai_model.dart';
import '../../../../data/models/role_model.dart';
import '../../../../shared/widgets/custom_toast.dart';
import '../../../../shared/widgets/custom_textfield.dart';
import '../../../../shared/widgets/currency_formatter.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'day_of_month_picker.dart';
import 'salary_form_fields.dart';

part 'salary_settings_embedded.dart';

class EmployeeFormScreen extends StatefulWidget {
  final Pegawai? existing;
  final int initialStep;

  const EmployeeFormScreen({super.key, this.existing, this.initialStep = 0});

  @override
  State<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends State<EmployeeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _nohpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storage = const FlutterSecureStorage();

  String? _selectedRoleId;
  DateTime? _tanggalLahir;
  int _status = 1;
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  bool _isEditingSelf = false;
  bool _allOutletAccess = false;
  final Set<String> _selectedOutletIds = {};
  int _currentStep = 0;
  String? _savedEmployeeId;
  final _salaryFormKey = GlobalKey<SalarySettingsScreenEmbeddedState>();

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep == 1 ? 1 : 0;
    _initData();

    if (widget.existing != null) {
      _namaController.text = widget.existing!.nama;
      _emailController.text = widget.existing!.email;
      _nohpController.text = widget.existing!.nohp;
      _selectedRoleId = widget.existing!.roleId;
      _tanggalLahir = widget.existing!.tanggalLahir;
      _status = widget.existing!.status;
      _allOutletAccess = widget.existing!.allOutletAccess;
      _selectedOutletIds.addAll(widget.existing!.outletAccessIds);
    }
  }

  Future<void> _initData() async {
    context.read<RoleProvider>().fetchRoles();
    context.read<PayrollProvider>().fetchConfigs(silent: true);

    final currentActorId = await _storage.read(key: 'actor_id');
    final savedEmail = await _storage.read(key: 'saved_email');

    if (mounted) {
      setState(() {
        _isEditingSelf =
            widget.existing != null &&
            ((widget.existing?.id == currentActorId) ||
                (widget.existing?.email == savedEmail));
      });
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _nohpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSave({bool includeSalaryConfig = false}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRoleId == null) {
      CustomToast.show(
        context,
        message: "Pilih jabatan terlebih dahulu",
        isError: true,
      );
      return;
    }

    final salaryState = _salaryFormKey.currentState;
    if (includeSalaryConfig) {
      final salaryError = salaryState?.validateCurrentDraft();
      if (salaryError != null) {
        CustomToast.show(context, message: salaryError, isError: true);
        return;
      }
    }

    final auth = context.read<AuthProvider>();
    if (_isEditingSelf &&
        auth.actorType != 'user' &&
        _selectedRoleId != widget.existing?.roleId) {
      CustomToast.show(
        context,
        message: "Aksi ditolak: Anda tidak bisa mengubah jabatan sendiri",
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    final employeeId = widget.existing?.id ?? _savedEmployeeId;
    final res = await context.read<PegawaiProvider>().saveEmployee(
      id: employeeId,
      nama: _namaController.text.trim(),
      email: _emailController.text.trim(),
      roleId: _selectedRoleId!,
      nohp: _nohpController.text.trim(),
      tanggalLahir: _tanggalLahir,
      password: _passwordController.text.isNotEmpty
          ? _passwordController.text
          : null,
      status: _status,
      allOutletAccess: auth.actorType == 'user' ? _allOutletAccess : null,
      outletAccessIds: auth.actorType == 'user' && !_allOutletAccess
          ? _selectedOutletIds.toList()
          : null,
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (res['success']) {
        final savedData = res['data'];
        if (_savedEmployeeId == null) {
          final dynamic returnedId = savedData is Map ? savedData['id'] : null;
          if (returnedId != null) {
            _savedEmployeeId = returnedId.toString();
          }
        }

        // Pegawai baru yang melewati kuota base → backend menyimpannya sebagai
        // add-on non-aktif (status 0). Harus diberitahukan ke owner, jangan
        // tertelan oleh pesan sukses simpan gaji.
        final bool isNewAddonPending =
            employeeId == null &&
            savedData is Map &&
            savedData['type']?.toString() == 'addon' &&
            (savedData['status'] == 0 ||
                savedData['status']?.toString() == '0');

        if (includeSalaryConfig) {
          final currentEmployeeId =
              widget.existing?.id ?? _savedEmployeeId ?? employeeId;
          final salaryPayload = salaryState?.currentPayload();
          if (salaryPayload == null) {
            CustomToast.show(
              context,
              message: "Lengkapi pengaturan gaji terlebih dahulu",
              isError: true,
            );
            return;
          }
          if (currentEmployeeId == null || currentEmployeeId.isEmpty) {
            CustomToast.show(
              context,
              message:
                  "ID karyawan belum tersedia untuk menyimpan pengaturan gaji",
              isError: true,
            );
            return;
          }

          final payrollRes = await context
              .read<PayrollProvider>()
              .saveSalaryConfig(
                pegawaiId: currentEmployeeId,
                payload: salaryPayload,
              );

          if (!mounted) return;

          if (payrollRes['success'] == true) {
            if (_isEditingSelf) {
              await auth.silentRefreshToken();
              await context.read<AppProvider>().fetchAppData(force: true);
            }
            if (isNewAddonPending) {
              _showAddonPendingDialog(
                res['message']?.toString() ??
                    'Karyawan ditambahkan sebagai add-on dan belum aktif. Aktifkan untuk mengaktifkannya.',
              );
            } else {
              CustomToast.show(context, message: payrollRes['message']);
              Navigator.pop(context);
            }
            return;
          }

          CustomToast.show(
            context,
            message: payrollRes['message'],
            isError: true,
          );
          return;
        }

        if (_isEditingSelf) {
          await auth.silentRefreshToken();
          await context.read<AppProvider>().fetchAppData(force: true);
        }
        if (isNewAddonPending) {
          _showAddonPendingDialog(
            res['message']?.toString() ??
                'Karyawan ditambahkan sebagai add-on dan belum aktif. Aktifkan untuk mengaktifkannya.',
          );
        } else {
          CustomToast.show(context, message: res['message']);
          Navigator.pop(context);
        }
      } else {
        if (res['is_limit'] == true) {
          _showLimitDialog(res['message']);
        } else {
          CustomToast.show(context, message: res['message'], isError: true);
        }
      }
    }
  }

  void _showLimitDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Kuota Penuh",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("TUTUP"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/membership', arguments: 'PEGAWAI');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
            ),
            child: const Text(
              "BELI SLOT",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddonPendingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Karyawan Add-on (Non-aktif)",
          style: TextStyle(fontWeight: AppFont.w700),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
            },
            child: const Text("NANTI"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pop(context);
              Navigator.pushNamed(context, '/membership', arguments: 'PEGAWAI');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
            ),
            child: const Text(
              "AKTIFKAN",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _goNextStep() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRoleId == null) {
      CustomToast.show(
        context,
        message: "Pilih jabatan terlebih dahulu",
        isError: true,
      );
      return;
    }
    setState(() => _currentStep = 1);
  }

  void _skipSalaryAndSave() {
    _handleSave(includeSalaryConfig: false);
  }

  @override
  Widget build(BuildContext context) {
    final List<Role> roles = context.watch<RoleProvider>().roles;
    final bool isRoleLoading = context.watch<RoleProvider>().isLoading;
    final auth = context.watch<AuthProvider>();
    final pegawaiProv = context.watch<PegawaiProvider>();
    final payrollProv = context.watch<PayrollProvider>();
    final Map<String, dynamic>? employeeSalaryConfig = widget.existing == null
        ? null
        : _findEmployeeSalaryConfig(payrollProv.configs, widget.existing!.id);

    int baseCount = pegawaiProv.employees.where((e) => e.type == 'base').length;
    bool willBeAddon = widget.existing == null && baseCount >= 2;

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentStep == 1 && mounted) {
          setState(() => _currentStep = 0);
        }
      },
      child: AppScaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
            onPressed: () {
              if (_currentStep == 1) {
                setState(() => _currentStep = 0);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          title: Text(
            widget.existing != null ? "EDIT KARYAWAN" : "TAMBAH KARYAWAN",
            style: const TextStyle(
              color: Colors.black,
              fontSize: 16,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        body: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStepIndicator(),
                const SizedBox(height: 18),
                if (_currentStep == 0) ...[
                  if (willBeAddon) _buildQuotaWarning(),
                  const SizedBox(height: 20),
                  _buildDataStep(roles, isRoleLoading, auth),
                  const SizedBox(height: 32),
                  _buildPrimaryButton(
                    text: "LANJUTKAN",
                    onPressed: _goNextStep,
                  ),
                ] else ...[
                  SalarySettingsScreenEmbedded(
                    key: _salaryFormKey,
                    initialConfig: employeeSalaryConfig,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSecondaryButton(
                          text: "LEWATI",
                          onPressed: () => _skipSalaryAndSave(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPrimaryButton(
                          text: "SIMPAN",
                          onPressed: _isLoading
                              ? null
                              : () => _handleSave(includeSalaryConfig: true),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 70),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic>? _findEmployeeSalaryConfig(
    List<Map<String, dynamic>> configs,
    String employeeId,
  ) {
    for (final config in configs) {
      if (config['pegawai_id']?.toString() == employeeId) {
        return config;
      }
    }
    return null;
  }

  Widget _buildStepIndicator() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: _currentStep == 0
                      ? AppPalette.primary
                      : const Color(0xFFD0D5DD),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: _currentStep == 1
                      ? AppPalette.primary
                      : const Color(0xFFD0D5DD),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                "Informasi Karyawan",
                style: TextStyle(
                  color: _currentStep == 0 ? AppPalette.ink : AppPalette.muted,
                  fontWeight: AppFont.w800,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Pengaturan Gaji",
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: _currentStep == 1 ? AppPalette.ink : AppPalette.muted,
                  fontWeight: AppFont.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDataStep(List<Role> roles, bool isLoading, AuthProvider auth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _formSectionCard(
          icon: Icons.badge_outlined,
          title: 'Identitas',
          children: [
            CustomTextField(
              controller: _namaController,
              labelText: "NAMA KARYAWAN",
              hintText: "Contoh: Budi Santoso",
              isRequired: true,
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Nama karyawan wajib diisi'
                  : null,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _emailController,
              labelText: "EMAIL LOGIN",
              hintText: "budi@mail.com",
              keyboardType: TextInputType.emailAddress,
              isRequired: true,
              readOnly: _isEditingSelf,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Email login wajib diisi';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
                  return 'Format email tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _nohpController,
              labelText: "NOMOR HP",
              hintText: "0812...",
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 16),
            _buildTanggalLahirField(),
          ],
        ),
        const SizedBox(height: 14),
        _formSectionCard(
          icon: Icons.admin_panel_settings_outlined,
          title: 'Peran & akses',
          children: [
            _buildRoleSection(roles, isLoading, auth),
            if (auth.actorType == 'user') ...[
              const SizedBox(height: 16),
              _buildAllOutletAccessToggle(),
              if (!_allOutletAccess) ...[
                const SizedBox(height: 14),
                _buildBranchAccessPicker(),
              ],
            ],
          ],
        ),
        const SizedBox(height: 14),
        _formSectionCard(
          icon: Icons.lock_outline_rounded,
          title: 'Keamanan',
          children: [
            CustomTextField(
              controller: _passwordController,
              labelText: "PASSWORD BARU",
              hintText: widget.existing != null
                  ? "Kosongkan jika tidak diganti"
                  : "Minimal 8 karakter",
              isPassword: true,
              isPasswordVisible: _isPasswordVisible,
              onTogglePassword: () =>
                  setState(() => _isPasswordVisible = !_isPasswordVisible),
              isRequired: widget.existing == null,
              validator: (v) {
                final t = v ?? '';
                if (widget.existing == null) {
                  if (t.isEmpty) return 'Password wajib diisi';
                  if (t.length < 8) return 'Password minimal 8 karakter';
                } else if (t.isNotEmpty && t.length < 8) {
                  return 'Password minimal 8 karakter';
                }
                return null;
              },
            ),
            if (widget.existing != null) ...[
              const SizedBox(height: 16),
              _buildStatusToggle(auth),
            ],
          ],
        ),
      ],
    );
  }

  Widget _formSectionCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEEF0F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: AppPalette.primary),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 15,
                  fontWeight: AppFont.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildQuotaWarning() {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.blue, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "INFO KUOTA KARYAWAN",
                  style: TextStyle(
                    fontWeight: AppFont.w700,
                    fontSize: 12,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Kuota gratis sudah penuh. Karyawan baru akan otomatis berstatus 'Add-on' dan non-aktif.",
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.blue[900],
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

  Widget _buildTanggalLahirField() {
    final String displayText = _tanggalLahir == null
        ? 'Opsional'
        : DateFormat('dd MMM yyyy', 'id_ID').format(_tanggalLahir!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "TANGGAL LAHIR",
          style: TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w700,
            color: Color(0xFF2C3E50),
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickTanggalLahir,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F9F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.cake_rounded,
                  color: AppPalette.primary,
                  size: 17,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    displayText,
                    style: TextStyle(
                      fontSize: 13,
                      color: _tanggalLahir == null
                          ? Colors.black45
                          : const Color(0xFF2C3E50),
                    ),
                  ),
                ),
                if (_tanggalLahir != null)
                  GestureDetector(
                    onTap: () => setState(() => _tanggalLahir = null),
                    behavior: HitTestBehavior.opaque,
                    child: const SizedBox(
                      width: 28,
                      height: 28,
                      child: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: Colors.grey,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          "Tidak wajib diisi.",
          style: TextStyle(fontSize: 11, color: AppPalette.muted),
        ),
      ],
    );
  }

  Future<void> _pickTanggalLahir() async {
    final now = DateTime.now();
    final initial =
        _tanggalLahir ?? DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Pilih tanggal lahir',
    );
    if (picked != null && mounted) {
      setState(() => _tanggalLahir = picked);
    }
  }

  Widget _buildRoleSection(
    List<Role> roles,
    bool isLoading,
    AuthProvider auth,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "JABATAN / ROLE",
              style: TextStyle(
                fontSize: 13,
                fontWeight: AppFont.w700,
                color: Color(0xFF2C3E50),
              ),
            ),
            if (!_isEditingSelf || auth.actorType == 'user')
              TextButton(
                onPressed: () => Navigator.pushNamed(context, '/kelola-role'),
                child: const Text(
                  "KELOLA",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: AppFont.w800,
                    color: AppPalette.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isEditingSelf && auth.actorType != 'user')
          _buildReadOnlyRoleBox()
        else if (isLoading)
          const LinearProgressIndicator(
            color: AppPalette.primary,
            backgroundColor: Color(0xFFF9F9F9),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: roles
                .map((role) => _buildRoleSelectionCard(role))
                .toList(),
          ),
      ],
    );
  }

  Widget _buildReadOnlyRoleBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: Colors.grey, size: 18),
          const SizedBox(width: 10),
          Text(
            widget.existing?.role?.nama ?? "Role Tidak Diketahui",
            style: const TextStyle(
              fontWeight: AppFont.w700,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // Mode "pilih cabang": owner mencentang cabang yang boleh diakses pegawai.
  // Cabang utama pegawai selalu termasuk dan tidak bisa dihapus.
  Widget _buildBranchAccessPicker() {
    final appProvider = context.watch<AppProvider>();
    final primaryOutletId =
        widget.existing?.outletId ?? appProvider.outlet?.id ?? '';
    String? primaryName;
    for (final o in appProvider.outlets) {
      if (o.id == primaryOutletId) primaryName = o.nama;
    }
    final otherOutlets = appProvider.outlets
        .where((o) => o.id != primaryOutletId)
        .toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilih cabang yang bisa diakses',
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFont.w800,
              color: Color(0xFF2C3E50),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Cabang utama${primaryName != null ? ': $primaryName' : ''} selalu bisa diakses.',
            style: const TextStyle(fontSize: 11, color: AppPalette.muted),
          ),
          if (otherOutlets.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Belum ada cabang lain. Tambahkan cabang dulu untuk memberi akses.',
                style: TextStyle(fontSize: 12, color: AppPalette.muted),
              ),
            )
          else
            for (final outlet in otherOutlets)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppPalette.primary,
                title: Text(
                  outlet.nama,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                value: _selectedOutletIds.contains(outlet.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selectedOutletIds.add(outlet.id);
                  } else {
                    _selectedOutletIds.remove(outlet.id);
                  }
                }),
              ),
        ],
      ),
    );
  }

  Widget _buildAllOutletAccessToggle() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _allOutletAccess
            ? AppPalette.primary.withValues(alpha: 0.06)
            : const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _allOutletAccess
              ? AppPalette.primary.withValues(alpha: 0.35)
              : const Color(0xFFE0E0E0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppPalette.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: AppPalette.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Akses Semua Outlet',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: AppFont.w800,
                    color: Color(0xFF2C3E50),
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Bisa berpindah ke seluruh cabang saat ini dan cabang baru.',
                  style: TextStyle(fontSize: 11, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _allOutletAccess,
            activeTrackColor: AppPalette.primary,
            onChanged: (value) => setState(() => _allOutletAccess = value),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleSelectionCard(Role role) {
    bool isSelected = _selectedRoleId == role.id;
    return InkWell(
      onTap: () => setState(() => _selectedRoleId = role.id),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppPalette.primary.withValues(alpha: 0.1)
              : const Color(0xFFF9F9F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppPalette.primary : const Color(0xFFE0E0E0),
          ),
        ),
        child: Text(
          role.nama,
          style: TextStyle(
            fontSize: 13,
            fontWeight: AppFont.w700,
            color: isSelected ? AppPalette.primary : Colors.black54,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusToggle(AuthProvider auth) {
    bool canChangeStatus = !_isEditingSelf || auth.actorType == 'user';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            "KARYAWAN AKTIF",
            style: TextStyle(
              fontWeight: AppFont.w800,
              color: Color(0xFF2C3E50),
            ),
          ),
          Switch(
            value: _status == 1,
            onChanged: canChangeStatus
                ? (v) => setState(() => _status = v ? 1 : 0)
                : null,
            activeThumbColor: AppPalette.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String text,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
        child: _isLoading && text == "SIMPAN"
            ? const SizedBox(
                height: 20,
                width: 20,
                child: AppCircularLoader(color: Colors.white, strokeWidth: 2),
              )
            : Text(
                text,
                style: const TextStyle(
                  fontWeight: AppFont.w900,
                  fontSize: 14,
                  letterSpacing: 1,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildSecondaryButton({
    required String text,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFD0D5DD)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: AppFont.w900,
            fontSize: 14,
            color: Color(0xFF667085),
          ),
        ),
      ),
    );
  }
}
