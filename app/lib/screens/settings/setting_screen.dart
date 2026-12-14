import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/subscription_provider.dart';
import 'package:piposmart_pro/screens/settings/tentangKami/tutorial_screen.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/responsive_center.dart';
import 'package:piposmart_pro/shared/widgets/app_asset_image.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/app_version_text.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/setting_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'edit_profile_owner_screen.dart';
import 'outlet/list_konfigurasi.dart';
import 'role/role_list_screen.dart';
import 'layanan_menu_screen.dart';
import 'keuangan/kategori%20pengeluaran/kategori_list.dart';
import 'printer/nota_settings_page.dart';
import 'printer/kelolah_permission.dart';
import 'tentangKami/tentang_kami.dart';
import 'feature_request/feature_request_screen.dart';
import 'support_chat_screen.dart';

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  bool _initialLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Jangan menahan halaman sampai endpoint pelengkap selesai. Endpoint
      // employees/app-settings bisa lambat; data akan masuk lewat notifyListeners
      // setelah halaman sudah tampil.
      context.read<SettingProvider>().fetchSettingsData();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (mounted) setState(() => _initialLoading = false);
    });
  }

  Future<void> _openCustomerSupport() async {
    final provider = context.read<SettingProvider>();
    if (provider.appSettings == null) {
      await provider.fetchSettingsData(silent: true);
    }
    if (!mounted) return;

    final rawNumber = provider.appSettings?['whatsapp_number']
        ?.toString()
        .trim();
    if (rawNumber == null || rawNumber.isEmpty) {
      CustomToast.show(
        context,
        message: 'Nomor Customer Support belum diatur oleh admin.',
        isError: true,
      );
      return;
    }

    var phone = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';
    if (!phone.startsWith('62')) phone = '62$phone';

    final url = Uri.https('wa.me', '/$phone', {
      'text': 'Halo Customer Support Piposmart Pro, saya membutuhkan bantuan.',
    });
    if (!await launchUrl(url, mode: LaunchMode.externalApplication) &&
        mounted) {
      CustomToast.show(
        context,
        message: 'WhatsApp tidak dapat dibuka.',
        isError: true,
      );
    }
  }

  TextStyle _menuTitleStyle(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium!.copyWith(
        fontSize: 15,
        fontWeight: AppFont.w600,
        color: const Color(0xFF2C3E50),
      );

  TextStyle _menuSubtitleStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall!.copyWith(
        fontSize: 12,
        fontWeight: AppFont.w500,
        color: Colors.grey.shade600,
      );

  TextStyle _metaLabelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium!.copyWith(
        fontSize: 11,
        fontWeight: AppFont.w600,
        color: Colors.grey.shade600,
        letterSpacing: 0,
      );

  TextStyle _sectionTitleStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: 13,
        fontWeight: AppFont.w700,
        color: Colors.blueGrey.shade500,
        letterSpacing: 0.2,
      );

  @override
  Widget build(BuildContext context) {
    final settingProv = context.watch<SettingProvider>();
    final authProv = context.watch<AuthProvider>();
    final appOutlet = context.watch<AppProvider>().outlet;
    final outlet =
        settingProv.outletData ??
        (appOutlet == null
            ? null
            : <String, dynamic>{
                'ot_nama': appOutlet.nama,
                'ot_alamat': appOutlet.alamat,
              });

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 25,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            SizedBox(
              width: 184,
              height: 52,
              child: Image.asset(
                'assets/asset_piposmartPro/logos/logo_piposmart_pro_wordmark.webp',
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
              ),
            ),
          ],
        ),
      ),
      // Pertahankan konten saat refresh background agar halaman tidak
      // berkedip dari skeleton ke layout utama setiap kali provider refresh.
      body: _initialLoading
          ? const SettingsHomeSkeleton()
          : ResponsiveCenter(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProfileHeader(outlet, authProv),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildModernInfoCard(
                            iconPath:
                                'assets/asset_piposmartPro/icons/ic3d_verified.webp',
                            iconColor: Colors.blue,
                            label: "Status Akun",
                            value: _membershipStatusLabel(),
                            valueColor: _membershipStatusColor(),
                            onTap: () =>
                                Navigator.pushNamed(context, '/membership'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildModernInfoCard(
                            iconPath:
                                'assets/asset_piposmartPro/icons/ic3d_team.webp',
                            iconColor: Colors.orange,
                            label: "Tim Pegawai",
                            value: "${settingProv.totalPegawaiRiil} Orang",
                            valueColor: Colors.black,
                            onTap: () =>
                                Navigator.pushNamed(context, '/pegawai-list'),
                          ),
                        ),
                      ],
                    ),
                    // Membership = OWNER-ONLY (billing).
                    if (authProv.isOwnerOrAdmin) ...[
                      const SizedBox(height: 16),
                      _buildMembershipCard(),
                    ],
                    const SizedBox(height: 25),

                    _buildSectionTitle("Konfigurasi"),

                    // Outlet & Role = OWNER-ONLY (pengaturan sensitif).
                    if (authProv.isOwnerOrAdmin) ...[
                      _buildMenuItem(
                        'assets/asset_piposmartPro/icons/ic3d_outlet.webp',
                        "Outlet",
                        "Konfigurasi Profil Outlet",
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const KonfigurasiProfilOutletPage(),
                          ),
                        ),
                      ),
                      _buildMenuItem(
                        'assets/asset_piposmartPro/icons/ic3d_role.webp',
                        "Role",
                        "Kelola Role dan Permission Role",
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RoleListScreen(),
                          ),
                        ),
                      ),
                    ],

                    _buildMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_service.webp',
                      "Layanan",
                      "Konfigurasi Layanan & Produk",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LayananMenuScreen(),
                        ),
                      ),
                    ),

                    _buildExpandableMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_finance.webp',
                      "Keuangan",
                      "Kelola Kategori Keuangan",
                      children: [
                        _buildSubMenuTile(
                          Icons.category_rounded,
                          "Kategori Pengeluaran",
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const KategoriPengeluaranListScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),

                    _buildExpandableMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_printer.webp',
                      "Printer",
                      "Kelola Printer dan Nota",
                      children: [
                        _buildSubMenuTile(
                          Icons.receipt_long_rounded,
                          "Kelola Format Nota",
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NotaSettingsPage(),
                            ),
                          ),
                        ),
                        _buildSubMenuTile(
                          Icons.security_rounded,
                          "Akses Cetak (Permission)",
                          () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PermissionPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                    _buildSectionTitle("Support"),
                    if (authProv.actorType == 'user')
                      _buildMenuItem(
                        'assets/asset_piposmartPro/icons/ic3d_support.webp',
                        'Chat Customer Support',
                        'Hubungi tim Piposmart Pro',
                        leadingIcon: const SupportChatIcon(size: 40),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SupportChatScreen(),
                          ),
                        ),
                      ),
                    _buildMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_support.webp',
                      "WhatsApp Customer Support",
                      "Pusat bantuan Teman Cuci",
                      onTap: _openCustomerSupport,
                    ),
                    _buildMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_request.webp',
                      "Request Fitur",
                      "Usulkan dan vote fitur berikutnya",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FeatureRequestScreen(),
                        ),
                      ),
                    ),
                    _buildMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_tutorial.webp',
                      "Tutorial",
                      "Panduan menggunakan piposmart",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TutorialScreen(),
                        ),
                      ),
                    ),
                    _buildMenuItem(
                      'assets/asset_piposmartPro/icons/ic3d_about.webp',
                      "Tentang Kami",
                      "Informasi Mengenai Aplikasi Piposmart Pro",
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TentangKamiPage(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "#LaundryCuanBisnisMaju",
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 15,
                            fontWeight: AppFont.w500,
                          ),
                        ),
                        const AppVersionText(
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 15,
                            fontWeight: AppFont.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildLogoutButton(context),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  // --- WIDGET COMPONENTS ---

  Widget _buildModernInfoCard({
    required String iconPath,
    required Color iconColor,
    required String label,
    required String value,
    required Color valueColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppDecorations.card(radius: 20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: AppAssetImage(iconPath, width: 30, height: 30),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: _metaLabelStyle(context)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: Theme.of(context).textTheme.titleSmall!.copyWith(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: valueColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(Map<String, dynamic>? outlet, AuthProvider auth) {
    final String userName = (auth.userName ?? 'User').trim();
    final String role = (auth.userRole ?? 'Owner').trim();
    final String outletName = outlet?['ot_nama'] ?? 'Piposmart Pro Laundry';
    final String initial = userName.isNotEmpty
        ? userName[0].toUpperCase()
        : 'U';

    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EditProfileOwnerScreen()),
      ),
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppDecorations.card(
              radius: 24,
              shadow: AppShadows.card,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppPalette.primary.withValues(alpha: 0.12),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: AppPalette.primary,
                      fontSize: 20,
                      fontWeight: AppFont.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 72),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          outletName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: AppFont.w900,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: AppFont.w500,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: Colors.black,
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppPalette.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                role,
                style: TextStyle(
                  color: AppPalette.primary,
                  fontSize: 11,
                  fontWeight: AppFont.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _membershipStatusLabel() {
    final a = context.watch<SubscriptionProvider>().access;
    if (a == null) return '-';
    if (a.isExpired) return 'Habis';
    return '${a.isTrial ? 'Trial' : a.planNama} • ${a.daysLeft} hari';
  }

  Color _membershipStatusColor() {
    final a = context.watch<SubscriptionProvider>().access;
    if (a == null) return AppPalette.muted;
    if (a.isExpired) return AppPalette.danger;
    if (a.isTrial || a.daysLeft <= 7) return AppPalette.warning;
    return Colors.green.shade700;
  }

  Widget _buildMembershipCard() {
    final a = context.watch<SubscriptionProvider>().access;
    final title = a == null
        ? 'Memuat…'
        : a.isExpired
        ? 'Tidak ada paket aktif'
        : a.isTrial
        ? 'Trial ${a.daysLeft} hari lagi'
        : 'Paket ${a.planNama}';
    final cta = a == null || a.isExpired || a.isTrial
        ? 'Pilih Paket'
        : 'Kelola';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/membership'),
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: AppPalette.brandGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppShadows.colored(AppPalette.primary),
          ),
          child: Row(
            children: [
              const AppAssetImage(
                'assets/asset_piposmartPro/icons/ic3d_membership.webp',
                width: 54,
                height: 54,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Membership Outlet",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: AppFont.w600,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: AppFont.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  cta,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppPalette.primary,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(title, style: _sectionTitleStyle(context)),
    );
  }

  Widget _buildMenuItem(
    String iconPath,
    String title,
    String sub, {
    required VoidCallback onTap,
    Widget? leadingIcon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: AppBorderSides.card,
        ),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: leadingIcon ?? _buildLeadingIcon(iconPath),
          title: Text(title, style: _menuTitleStyle(context)),
          subtitle: Text(sub, style: _menuSubtitleStyle(context)),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 12,
            color: Colors.grey,
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableMenuItem(
    String iconPath,
    String title,
    String sub, {
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.cardSoft,
      ),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: AppBorderSides.card,
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: _buildLeadingIcon(iconPath),
            title: Text(title, style: _menuTitleStyle(context)),
            subtitle: Text(sub, style: _menuSubtitleStyle(context)),
            iconColor: AppPalette.primary,
            collapsedIconColor: Colors.grey,
            childrenPadding: EdgeInsets.zero,
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFFAFBFC),
                  border: Border(top: BorderSide(color: Color(0xFFEFF1F4))),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(18),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Column(children: children),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingIcon(String iconPath) {
    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: AppAssetImage(
        iconPath,
        width: 38,
        height: 38,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildSubMenuTile(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppPalette.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: AppPalette.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontSize: 13,
                    fontWeight: AppFont.w600,
                    color: const Color(0xFF2C3E50),
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: auth.isLoading
            ? null
            : () => _showLogoutConfirmation(context),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          shape: const StadiumBorder(),
          elevation: 0,
        ),
        child: const Text(
          "LOGOUT",
          style: TextStyle(
            color: Colors.white,
            letterSpacing: 1.1,
            fontWeight: AppFont.w700,
          ),
        ),
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    HapticFeedback.mediumImpact();
    final rootContext = context;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppPalette.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.logout_rounded,
                        color: AppPalette.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "Keluar dari akun?",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: AppFont.w700,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  "Anda perlu login kembali untuk memakai aplikasi ini.",
                  style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade600,
                    fontWeight: AppFont.w500,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey.shade300),
                          foregroundColor: Colors.grey.shade700,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text(
                          "Batal",
                          style: TextStyle(fontWeight: AppFont.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(dialogContext);
                          rootContext.read<SettingProvider>().clearData();
                          rootContext.read<AppProvider>().logout();
                          await rootContext.read<AuthProvider>().logout();
                          if (!rootContext.mounted) return;
                          Navigator.pushNamedAndRemoveUntil(
                            rootContext,
                            '/login',
                            (route) => false,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppPalette.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text(
                          "Keluar",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: AppFont.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
