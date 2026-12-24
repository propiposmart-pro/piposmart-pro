import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/shared/widgets/empty_state_widget.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import '../../../../providers/metode_pembayaran_provider.dart';

import '../../../../data/models/metode_pembayaran_model.dart';
import '../../../../shared/widgets/custom_toast.dart';
import './widgets/modal_add_metode_pembayaran.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/image_picker_helper.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/shared/widgets/app_cached_network_image.dart';

class PaymentMethodPage extends StatefulWidget {
  final String outletId;
  const PaymentMethodPage({super.key, required this.outletId});

  @override
  State<PaymentMethodPage> createState() => _PaymentMethodPageState();
}

class _PaymentMethodPageState extends State<PaymentMethodPage> {
  static const Color _ink = Color(0xFF2C3E50);
  static const Color _muted = Color(0xFF8B98A8);
  static const Color _border = Color(0xFFEDEFF2);
  static const Color _sheet = Color(0xFFF8FAFC);

  bool _isGlobalFeatureLoading = false;
  String _filter = 'all'; // all | active | inactive

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PaymentMethodProvider>().fetchMethods();
    });
  }

  Future<void> _toggleGlobalFeature(bool value) async {
    setState(() => _isGlobalFeatureLoading = true);
    final res = await context.read<AppProvider>().updateOutletProfile(
      isMetodePembayaran: value ? 1 : 0,
    );
    setState(() => _isGlobalFeatureLoading = false);

    if (!mounted) return;
    if (res['success']) {
      CustomToast.show(
        context,
        message:
            "Fitur metode pembayaran ${value ? 'diaktifkan' : 'dinonaktifkan'}",
      );
    } else {
      CustomToast.show(context, message: res['message'], isError: true);
    }
  }

  Future<void> _toggleMethod(PaymentMethod item) async {
    final provider = context.read<PaymentMethodProvider>();
    final res = await provider.togglePaymentMethodStatus(item.id, item.status);
    if (!mounted) return;
    if (res['success'] == true) {
      await provider.fetchMethods();
    } else {
      CustomToast.show(
        context,
        message: res['message'] ?? 'Gagal mengubah status',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final payProvider = context.watch<PaymentMethodProvider>();
    final outletProfile = context.watch<AppProvider>().outlet;

    final bool isFeatureActive = outletProfile?.isMetodePembayaran == 1;

    final activeMethods = payProvider.paymentMethods
        .where((m) => m.status == 1)
        .toList();
    final inactiveMethods = payProvider.paymentMethods
        .where((m) => m.status == 0)
        .toList();

    final List<PaymentMethod> visible = switch (_filter) {
      'active' => activeMethods,
      'inactive' => inactiveMethods,
      _ => payProvider.paymentMethods,
    };

    return AppScaffold(
      backgroundColor: AppPalette.primaryDeep,
      body: Column(
        children: [
          _buildHero(activeMethods.length, inactiveMethods.length),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: _sheet,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => payProvider.fetchMethods(),
                      color: AppPalette.primary,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                        children: [
                          _buildFeatureCard(isFeatureActive),
                          const SizedBox(height: 16),
                          _buildFilterTabs(
                            all: payProvider.paymentMethods.length,
                            active: activeMethods.length,
                            inactive: inactiveMethods.length,
                          ),
                          const SizedBox(height: 16),
                          if (payProvider.isLoading &&
                              payProvider.paymentMethods.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(child: AppCircularLoader()),
                            )
                          else if (visible.isEmpty)
                            _buildEmpty()
                          else
                            ...visible.map(
                              (m) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildPaymentItem(m),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: _buildInfoNote(),
                  ),
                  if (_isOwner(context)) _buildAddButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(int activeCount, int inactiveCount) {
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
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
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
                        width: 34,
                        height: 34,
                        child: Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      "Metode Pembayaran",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: AppFont.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Text(
                  "Atur pilihan pembayaran yang tampil saat kasir memproses transaksi.",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureCard(bool isActive) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: AppPalette.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Fitur Pembayaran",
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: AppFont.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  "Tampilkan pilihan metode saat checkout",
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          _isGlobalFeatureLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: AppCircularLoader(strokeWidth: 2),
                )
              : Switch(
                  value: isActive,
                  onChanged: _toggleGlobalFeature,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppPalette.primary,
                ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs({
    required int all,
    required int active,
    required int inactive,
  }) {
    Widget tab(String key, String label) {
      final bool selected = _filter == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _filter = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppPalette.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : _ink,
                fontSize: 12,
                fontWeight: AppFont.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          tab('all', 'Semua ($all)'),
          tab('active', 'Aktif ($active)'),
          tab('inactive', 'Nonaktif ($inactive)'),
        ],
      ),
    );
  }

  /// Rekening bank & QRIS hanya boleh diubah Owner (API juga membatasi).
  bool _isOwner(BuildContext context) =>
      context.watch<AuthProvider>().actorType == 'user';

  Widget _buildPaymentItem(PaymentMethod item) {
    final category = item.category.toLowerCase();
    final bool isCash = category == 'cash';
    String displayName = item.name;
    String infoUtama = "";
    String infoPemilik = item.accountHolder ?? "";

    if (isCash) {
      displayName = "Tunai / Cash";
      infoUtama = "Pembayaran tunai langsung di kasir";
      infoPemilik = "";
    } else if (category == 'transfer') {
      displayName = item.name;
      infoUtama = "${item.bankName ?? 'Bank'} • ${item.accountNumber ?? '-'}";
    } else if (category == 'e-wallet') {
      displayName = item.name;
      infoUtama =
          "${item.ewalletProvider ?? 'E-Wallet'} • ${item.phoneNumber ?? '-'}";
    } else if (category == 'qris') {
      displayName = item.isNobu ? "QRIS Nobu" : "QRIS Outlet";
      infoUtama = item.isNobu
          ? "Pembayaran QRIS otomatis via Nobu"
          : "Scan QR outlet · Konfirmasi manual";
    }

    final bool isActive = item.status == 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Ikon tanpa kartu latar; redup bila nonaktif.
              Container(
                alignment: Alignment.center,
                width: 52,
                height: 52,
                child: Opacity(
                  opacity: isActive ? 1 : 0.5,
                  child: Image.asset(
                    _leadingAsset(item),
                    width: PaymentAssetUtil.displaySize(
                      _leadingAsset(item),
                      37,
                    ),
                    height: PaymentAssetUtil.displaySize(
                      _leadingAsset(item),
                      37,
                    ),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      _getIcon(item.category),
                      color: isActive ? AppPalette.primary : _muted,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: AppFont.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      infoUtama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (infoPemilik.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        infoPemilik,
                        style: const TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              Switch(
                value: isActive,
                onChanged: (_) => _toggleMethod(item),
                activeThumbColor: Colors.white,
                activeTrackColor: AppPalette.primary,
              ),
            ],
          ),
          if (!isCash) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                isActive ? "Tampil di kasir" : "Disembunyikan dari kasir",
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ),
            if (item.category.toLowerCase() == 'qris' &&
                item.qrisImage != null) ...[
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _previewQris(item),
                child: Row(
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE6EAF0)),
                      ),
                      child: AppCachedNetworkImage(
                        imageUrl: ApiClient.resolveUploadUrl(item.qrisImage),
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QRIS terpasang',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: AppFont.w700,
                              color: _ink,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Ketuk untuk memperbesar dan memastikan QRIS sudah benar.',
                            style: TextStyle(fontSize: 11, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              runSpacing: 8,
              children: [
                if (item.category.toLowerCase() == 'qris' &&
                    _isOwner(context)) ...[
                  _pillButton(
                    icon: item.qrisImage == null
                        ? Icons.add_photo_alternate_outlined
                        : Icons.photo_library_outlined,
                    label: item.qrisImage == null ? "Foto QRIS" : "Ganti QRIS",
                    onTap: () => _pickQris(item),
                  ),
                  const SizedBox(width: 8),
                ],
                if (_isOwner(context)) ...[
                  _pillButton(
                    icon: Icons.edit_outlined,
                    label: "Ubah",
                    onTap: () => _showModalForm(existing: item),
                  ),
                  const SizedBox(width: 8),
                  _pillButton(
                    icon: Icons.delete_outline_rounded,
                    label: null,
                    color: AppPalette.primary,
                    onTap: () => _confirmDelete(item.id),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _previewQris(PaymentMethod item) {
    final url = ApiClient.resolveUploadUrl(item.qrisImage);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                        color: AppPalette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                "Pastikan ini QRIS yang benar sebelum kasir menggunakannya.",
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 460),
                  child: SizedBox(
                    width: double.infinity,
                    child: AppCachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.fitWidth,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickQris(PaymentMethod item) async {
    final file = await ImagePickerHelper.pickImageFromGallery(context);
    if (file == null || !mounted) return;
    final result = await context.read<PaymentMethodProvider>().uploadQris(
      item.id,
      file,
    );
    if (!mounted) return;
    CustomToast.show(
      context,
      message: result['message']?.toString() ?? '',
      isError: result['success'] != true,
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String? label,
    required VoidCallback onTap,
    Color color = _ink,
  }) {
    return Material(
      color: const Color(0xFFF3F5F8),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: label == null ? 10 : 12,
            vertical: 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              if (label != null) ...[
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return const Padding(
      padding: EdgeInsets.only(top: 40),
      child: Column(
        children: [
          EmptyArt(
            asset: 'assets/no-data/empty_metode_pembayaran.webp',
            size: 200,
          ),
          SizedBox(height: 12),
          Text(
            "Tidak ada metode pembayaran",
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_outlined, color: AppPalette.primary, size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              "Kasir hanya dapat memilih metode yang berstatus aktif saat menyelesaikan pembayaran.",
              style: TextStyle(color: _ink, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return Container(
      width: double.infinity,
      color: _sheet,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: () => _showModalForm(),
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text(
                "Tambah Metode",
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

  // Logo bank/e-wallet bila dikenali, selain itu ikon kategori dari aset.
  String _leadingAsset(dynamic item) {
    final category = item.category.toLowerCase();
    if (category == 'transfer') {
      return PaymentAssetUtil.getBankLogo(item.bankName ?? item.name) ??
          PaymentAssetUtil.getCategoryImage('Transfer');
    }
    if (category == 'e-wallet') {
      return PaymentAssetUtil.getEwalletLogo(item.name) ??
          PaymentAssetUtil.getCategoryImage('E-Wallet');
    }
    if (category == 'qris') {
      return PaymentAssetUtil.getCategoryImage('QRIS');
    }
    return PaymentAssetUtil.getCategoryImage('Cash');
  }

  IconData _getIcon(String category) {
    switch (category.toLowerCase()) {
      case 'cash':
        return Icons.payments_rounded;
      case 'transfer':
        return Icons.account_balance_rounded;
      case 'e-wallet':
        return Icons.qr_code_scanner_rounded;
      case 'qris':
        return Icons.qr_code_2_rounded;
      default:
        return Icons.credit_card_rounded;
    }
  }

  void _showModalForm({PaymentMethod? existing}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ModalAddPayment(existing: existing),
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Hapus Metode?",
          style: TextStyle(fontWeight: AppFont.w700, fontSize: 16),
        ),
        content: const Text(
          "Metode yang sudah memiliki riwayat transaksi tidak dapat dihapus.",
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "BATAL",
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final safeContext = context;
              Navigator.pop(safeContext);
              final res = await safeContext
                  .read<PaymentMethodProvider>()
                  .deleteMethod(id);
              if (!mounted || !safeContext.mounted) return;
              if (!res['success']) {
                CustomToast.show(
                  safeContext,
                  message: res['message'],
                  isError: true,
                );
              } else {
                CustomToast.show(
                  safeContext,
                  message: "Metode berhasil dihapus",
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.primary,
            ),
            child: const Text(
              "HAPUS",
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
