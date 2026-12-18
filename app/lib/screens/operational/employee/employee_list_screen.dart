import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// ignore_for_file: use_build_context_synchronously
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/screens/operational/employee/employee_detail_screen.dart';
import 'package:piposmart_pro/screens/operational/employee/widgets/employee_form_screen.dart';
import 'package:piposmart_pro/screens/settings/membership/membership_screen.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../../../providers/pegawai_provider.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../data/models/pegawai_model.dart';
import '../../../shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/constants/mascot_assets.dart';

class EmployeeListScreen extends StatefulWidget {
  final bool openSalarySettings;

  const EmployeeListScreen({super.key, this.openSalarySettings = false});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.wait([
        context.read<PegawaiProvider>().fetchEmployees(),
        context.read<AppProvider>().fetchOutletProfile(),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PegawaiProvider>();
    final appProvider = context.watch<AppProvider>();
    final auth = context.watch<AuthProvider>();
    const Color primaryColor = AppPalette.primary;
    const Color darkColor = Color(0xFF2C3E50);

    return AppScaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, color: darkColor, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Manajemen Karyawan",
          style: TextStyle(
            color: darkColor,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: _buildPillAddButton(provider.isLimitReached),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  provider.fetchEmployees(),
                  appProvider.fetchOutletProfile(force: true),
                ]);
              },
              color: primaryColor,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderSummary(
                      provider,
                      appProvider,
                      canSwitch:
                          auth.actorType == 'user' || auth.allOutletAccess,
                    ),
                    const SizedBox(height: 26),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            "Daftar Pegawai",
                            style: TextStyle(
                              fontWeight: AppFont.w800,
                              fontSize: 16,
                              color: darkColor,
                            ),
                          ),
                        ),
                        Text(
                          "${provider.employees.length} orang",
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: AppFont.w600,
                            color: Color(0xFF8A94A6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (provider.isLoading && provider.employees.isEmpty)
                      const ManagementListSkeleton(
                        showSearch: false,
                        itemCount: 4,
                      )
                    else if (provider.employees.isEmpty)
                      SizedBox(
                        // Tinggi mengikuti layar agar area kosong tetap
                        // bisa di-scroll dan tidak terkunci.
                        height: MediaQuery.sizeOf(context).height * 0.55,
                        child: Center(
                          child: EmptyStateWidget(
                            imagePath: MascotAssets.emptyPegawai,
                            imageWidth: 200,
                            title: "Belum ada pegawai",
                            message: "Silahkan tambahkan pegawai baru.",
                          ),
                        ),
                      )
                    else
                      ...provider.employees.map(
                        (emp) => _buildEmployeeCard(emp),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSummary(
    PegawaiProvider provider,
    AppProvider appProvider, {
    required bool canSwitch,
  }) {
    final outlet = appProvider.outlet;
    final int activeCount = provider.activeEmployeeCount;
    final int inactiveCount = provider.inactiveEmployeeCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: AppPalette.primary,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OUTLET AKTIF',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 10,
                        fontWeight: AppFont.w800,
                        letterSpacing: .8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      outlet?.nama ?? 'Memuat outlet...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (canSwitch)
                InkWell(
                  onTap: () async {
                    await Navigator.pushNamed(context, '/manage-outlet');
                    if (!mounted) return;
                    await Future.wait([
                      context.read<AppProvider>().fetchOutletProfile(
                        force: true,
                      ),
                      context.read<PegawaiProvider>().fetchEmployees(),
                    ]);
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.swap_horiz_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                _buildStatItem(
                  "Total",
                  provider.employees.length.toString(),
                  Colors.white,
                ),
                _buildVerticalDivider(),
                _buildStatItem("Aktif", activeCount.toString(), Colors.white),
                _buildVerticalDivider(),
                _buildStatItem(
                  "Nonaktif",
                  inactiveCount.toString(),
                  const Color(0xFFFFD6DE),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: AppFont.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: AppFont.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      height: 30,
      width: 1,
      color: Colors.white.withValues(alpha: 0.12),
    );
  }

  Widget _buildEmployeeCard(Pegawai emp) {
    const Color primaryColor = AppPalette.primary;
    const Color darkColor = Color(0xFF2C3E50);

    Color themeColor;
    String badgeText;
    String footerText;

    switch (emp.statusType) {
      case EmployeeStatusType.base:
        themeColor = primaryColor;
        badgeText = "PEGAWAI";
        footerText = "Kuota gratis";
        break;
      case EmployeeStatusType.addonActive:
        themeColor = const Color(0xFF00BFA5); // Teal / Green
        badgeText = "ADDON AKTIF";
        footerText =
            "Aktif s/d ${PegawaiProvider.formatTanggalIndo(emp.activeUntil!)}";
        break;
      case EmployeeStatusType.addonInactive:
        themeColor = Colors.orange.shade700;
        badgeText = "BELUM AKTIF";
        footerText = "Menunggu aktivasi / Belum dibeli";
        break;
      case EmployeeStatusType.addonExpired:
        themeColor = Colors.red.shade600;
        badgeText = "KADALUARSA";
        footerText =
            "Masa aktif habis pd ${PegawaiProvider.formatTanggalIndo(emp.activeUntil!)}";
        break;
    }

    // Karyawan dimatikan manual (pg_status = 0) padahal kuota/add-on-nya aktif.
    // Kasus add-on belum aktif sudah tertangani lewat badge "BELUM AKTIF",
    // jadi hindari redundansi — tandai hanya base / add-on aktif yang di-OFF.
    final bool isManuallyInactive =
        emp.status == 0 &&
        (emp.statusType == EmployeeStatusType.base ||
            emp.statusType == EmployeeStatusType.addonActive);

    final String initial = emp.nama.trim().isEmpty
        ? '?'
        : emp.nama.trim()[0].toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8EBF0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F2937).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => widget.openSalarySettings
                    ? EmployeeFormScreen(existing: emp, initialStep: 1)
                    : EmployeeDetailScreen(emp: emp),
              ),
            ).then((_) {
              if (context.mounted) {
                context.read<PegawaiProvider>().fetchEmployees();
              }
            });
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: themeColor,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        emp.nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: AppFont.w800,
                          fontSize: 15,
                          color: emp.isExpired ? Colors.grey : darkColor,
                          decoration: emp.isExpired
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const SizedBox(height: 6),
                      Text(
                        "${emp.role?.nama ?? "Staff"} · $footerText",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          color: Color(0xFF8A94A6),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      spacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: themeColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: AppFont.w800,
                              color: themeColor,
                              letterSpacing: .3,
                            ),
                          ),
                        ),
                        if (isManuallyInactive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "NON-AKTIF",
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: AppFont.w800,
                                color: Colors.red.shade600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    _buildActionButtons(emp),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(Pegawai emp) {
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert_rounded, color: Colors.grey.shade600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 4,
      offset: const Offset(0, 40),
      onSelected: (value) {
        if (value == 'edit') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EmployeeFormScreen(existing: emp),
            ),
          );
        } else if (value == 'delete') {
          _confirmDelete(emp.id, emp.nama);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: const [
              Icon(Icons.edit_rounded, color: Colors.green, size: 20),
              SizedBox(width: 12),
              Text(
                'Edit Pegawai',
                style: TextStyle(fontSize: 13, fontWeight: AppFont.w600),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: const [
              Icon(
                Icons.delete_outline_rounded,
                color: AppPalette.primary,
                size: 20,
              ),
              SizedBox(width: 12),
              Text(
                'Hapus',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFont.w600,
                  color: AppPalette.primary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- TOMBOL TAMBAH PILL ROUNDED (FLOATING STYLE) ---
  Widget _buildPillAddButton(bool isLimit) {
    final buttonColor = isLimit ? Colors.amber[800]! : AppPalette.primary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width * 0.68,
          height: 54,
          child: ElevatedButton(
            onPressed: () {
              if (isLimit) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MembershipScreen(),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const EmployeeFormScreen(),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: buttonColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
                side: BorderSide(color: buttonColor, width: 1.5),
              ),
              elevation: 0,
              shadowColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isLimit
                      ? Icons.shopping_cart_checkout_rounded
                      : Icons.person_add_alt_1_rounded,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isLimit ? "BELI SLOT PEGAWAI PRO" : "TAMBAH PEGAWAI",
                      maxLines: 1,
                      style: const TextStyle(
                        fontWeight: AppFont.w900,
                        fontSize: 14,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(String id, String name) {
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          "Hapus Pegawai?",
          style: TextStyle(fontWeight: AppFont.w900),
        ),
        content: Text("Akses '$name' akan dicabut permanen. Lanjutkan?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              "BATAL",
              style: TextStyle(color: Colors.grey, fontWeight: AppFont.w700),
            ),
          ),
          TextButton(
            onPressed: () async {
              final res = await context.read<PegawaiProvider>().deleteEmployee(
                id,
              );
              Navigator.pop(ctx);
              CustomToast.show(
                context,
                message: res['message'],
                isError: !res['success'],
              );
            },
            child: const Text(
              "HAPUS",
              style: TextStyle(
                color: AppPalette.primary,
                fontWeight: AppFont.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
