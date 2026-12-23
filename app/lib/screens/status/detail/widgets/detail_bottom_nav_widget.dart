import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/notaprint_provider.dart';
import 'package:piposmart_pro/providers/permission_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/screens/settings/printer/kelolah_permission.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/send_nota_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../constants/app_colors.dart';

class DetailBottomNavWidget extends StatelessWidget {
  final VoidCallback? onEdit;
  final String? orderStatus;
  final bool isLunas;
  final VoidCallback? onExternalNavigation;

  const DetailBottomNavWidget({
    super.key,
    this.onEdit,
    this.orderStatus,
    this.isLunas = false,
    this.onExternalNavigation,
  });

  /// Ubah pesanan (harga, layanan, jumlah) hanya untuk yang punya izin
  /// transaksi:update. Default role karyawan tidak punya izin ini.
  bool _canEditOrder(BuildContext context) =>
      context.read<AuthProvider>().canAccess('transaksi', 'update');

  bool get _canEdit {
    final status = orderStatus?.toLowerCase() ?? '';
    if (status == 'selesai' || status == 'batal') return false;
    // Pesanan lunas tetap bisa diedit (parfum, jumlah item, catatan).
    return status == 'diterima' ||
        status == 'diproses' ||
        status == 'antrian' ||
        status == 'proses' ||
        isLunas;
  }

  Future<void> _printLabel(BuildContext context) async {
    final trx = context.read<TransactionProvider>().currentDetail;
    if (trx == null) {
      CustomToast.show(
        context,
        message: 'Data transaksi tidak tersedia',
        isError: true,
      );
      return;
    }

    final notaProvider = context.read<NotaPrintProvider>();
    final permProvider = context.read<PermissionProvider>();
    final isConnected = await permProvider.refreshConnectionStatus();
    if (!context.mounted) return;
    if (!isConnected) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PermissionPage()),
      );
      return;
    }

    await notaProvider.printLabel(context: context, trx: trx);
    if (!context.mounted) return;

    final error = notaProvider.lastError;
    if (error != null) {
      CustomToast.show(context, message: error, isError: true);
      notaProvider.clearError();
    } else {
      CustomToast.show(context, message: 'Label berhasil dicetak');
    }
  }

  Future<void> _sendWhatsApp(BuildContext context) async {
    final trx = context.read<TransactionProvider>().currentDetail;
    if (trx == null) {
      CustomToast.show(
        context,
        message: 'Data transaksi tidak tersedia',
        isError: true,
      );
      return;
    }

    final isBusiness = await showDialog<bool>(
      context: context,
      builder: (ctx) => const _WhatsAppChooserDialog(),
    );

    if (isBusiness == null || !context.mounted) return;

    final nota = context.read<NotaPrintProvider>().getNota(context);

    onExternalNavigation?.call();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SendNotaBottomSheet(
        hostContext: context,
        snapshot: trx.toJson(),
        customer: trx.customer,
        nota: nota,
        isBusiness: isBusiness,
      ),
    );

    if (!context.mounted) return;
    final error = context.read<NotaPrintProvider>().lastError;
    if (error != null) {
      CustomToast.show(context, message: error, isError: true);
      context.read<NotaPrintProvider>().clearError();
    }
  }

  Future<void> _navigateToPrintPage(BuildContext context) async {
    final permProvider = context.read<PermissionProvider>();
    final isConnected = await permProvider.refreshConnectionStatus();
    if (!context.mounted) return;
    if (!isConnected) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PermissionPage()),
      );
    }
    final isConnectedAfterPage = await permProvider.refreshConnectionStatus();
    if (context.mounted && isConnectedAfterPage) {
      _showPrintOptions(context);
    }
  }

  void _showPrintOptions(BuildContext context) {
    showDialog(context: context, builder: (ctx) => const _PrintOptionsSheet());
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
          child: Row(
            children: [
              _NavButton(
                asset: _kNavIcon('nav_edit'),
                label: 'Edit Pesan',
                color: const Color(0xFF2563EB),
                enabled: _canEdit && _canEditOrder(context),
                onTap: _canEdit && _canEditOrder(context) ? onEdit : null,
              ),
              _NavButton(
                asset: _kNavIcon('nav_send'),
                label: 'Kirim Struk',
                color: const Color(0xFF16A34A),
                onTap: () => _sendWhatsApp(context),
              ),
              _NavButton(
                asset: _kNavIcon('nav_print'),
                label: 'Print Nota',
                color: const Color(0xFFC91C39),
                onTap: () => _navigateToPrintPage(context),
              ),
              _NavButton(
                asset: _kNavIcon('nav_label'),
                label: 'Print Label',
                color: const Color(0xFFD97706),
                onTap: () => _printLabel(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _kNavIcon(String name) =>
    'assets/asset_piposmartPro/icons/nav/$name.webp';

class _NavButton extends StatelessWidget {
  final String asset;
  final String label;
  final Color color;
  final bool enabled;
  final VoidCallback? onTap;

  const _NavButton({
    required this.asset,
    required this.label,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    final fg = active ? color : Colors.grey.shade400;
    final Widget iconWidget = Image.asset(
      asset,
      width: 28,
      height: 28,
      color: fg,
      colorBlendMode: BlendMode.srcIn,
    );

    return Expanded(
      child: InkWell(
        onTap: active ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? color.withValues(alpha: 0.12)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: iconWidget,
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: AppFont.w700,
                    color: active
                        ? const Color(0xFF111827)
                        : Colors.grey.shade400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhatsAppChooserDialog extends StatefulWidget {
  const _WhatsAppChooserDialog();

  @override
  State<_WhatsAppChooserDialog> createState() => _WhatsAppChooserDialogState();
}

class _WhatsAppChooserDialogState extends State<_WhatsAppChooserDialog> {
  String? _warningMessage;
  bool _isChecking = false;

  Future<void> _handleOptionTap(bool isBusiness) async {
    if (_isChecking) return;

    setState(() {
      _isChecking = true;
      _warningMessage = null;
    });

    final provider = context.read<NotaPrintProvider>();
    final isInstalled = await provider.isWhatsAppInstalled(
      isBusiness: isBusiness,
    );

    if (!mounted) return;

    if (isInstalled) {
      Navigator.pop(context, isBusiness);
      return;
    }

    setState(() {
      _isChecking = false;
      _warningMessage = provider.getWhatsAppUnavailableMessage(
        isBusiness: isBusiness,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: screenWidth * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 32,
                color: AppColors.green,
              ),
              const SizedBox(height: 12),
              const Text(
                'Kirim via WhatsApp',
                style: TextStyle(fontSize: 16, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pilih aplikasi WhatsApp yang ingin digunakan',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              if (_warningMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFFC107)),
                  ),
                  child: Text(
                    _warningMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: AppFont.w500,
                      color: Color(0xFF8A5A00),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _WhatsAppOption(
                      label: 'WhatsApp',
                      sublabel: 'Personal',
                      color: AppColors.green,
                      bgColor: AppColors.greenLight,
                      onTap: () => _handleOptionTap(false),
                      isLoading: _isChecking,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _WhatsAppOption(
                      label: 'WA Business',
                      sublabel: 'Bisnis',
                      color: AppColors.primary,
                      bgColor: AppColors.primaryLight,
                      onTap: () => _handleOptionTap(true),
                      isLoading: _isChecking,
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
}

class _WhatsAppOption extends StatelessWidget {
  final String label;
  final String sublabel;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;
  final bool isLoading;

  const _WhatsAppOption({
    required this.label,
    required this.sublabel,
    required this.color,
    required this.bgColor,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 28,
                height: 28,
                child: AppCircularLoader(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              )
            else
              FaIcon(FontAwesomeIcons.whatsapp, size: 28, color: color),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: color,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                sublabel,
                style: TextStyle(
                  fontSize: 10,
                  color: color.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrintOptionsSheetState extends State<_PrintOptionsSheet> {
  Future<void> _print({required bool forMerchant}) async {
    final notaProvider = context.read<NotaPrintProvider>();
    final permProvider = context.read<PermissionProvider>();
    final trx = context.read<TransactionProvider>().currentDetail;

    if (trx == null) {
      CustomToast.show(
        context,
        message: 'Data transaksi tidak tersedia',
        isError: true,
      );
      return;
    }

    final isConnected = await permProvider.refreshConnectionStatus();
    if (!mounted) return;
    if (!isConnected) {
      Navigator.pop(context);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PermissionPage()),
      );
      return;
    }

    await notaProvider.printCopy(
      context: context,
      snapshot: trx.toJson(),
      customer: trx.customer,
      forMerchant: forMerchant,
    );

    if (!mounted) return;

    final error = notaProvider.lastError;
    if (error != null) {
      CustomToast.show(context, message: error, isError: true);
      notaProvider.clearError();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = context.watch<PermissionProvider>().connectedDevice;
    final isPrinting = context.watch<NotaPrintProvider>().isPrinting;
    final screenWidth = MediaQuery.of(context).size.width;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: screenWidth * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Print Nota',
                style: TextStyle(fontSize: 16, fontWeight: AppFont.w700),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.print, color: AppColors.green, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        device?.name ?? 'Printer Terhubung',
                        style: const TextStyle(
                          fontWeight: AppFont.w600,
                          color: AppColors.green,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _PrintCopyButton(
                label: 'Struk Merchant',
                subtitle: 'Salinan untuk pemilik outlet',
                icon: Icons.storefront_rounded,
                accent: AppColors.primary,
                busy: isPrinting,
                onPressed: () => _print(forMerchant: true),
              ),
              const SizedBox(height: 10),
              _PrintCopyButton(
                label: 'Struk Customer',
                subtitle: 'Salinan untuk pelanggan',
                icon: Icons.person_rounded,
                accent: const Color(0xFF2563EB),
                busy: isPrinting,
                onPressed: () => _print(forMerchant: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrintCopyButton extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final bool busy;
  final VoidCallback onPressed;

  const _PrintCopyButton({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : onPressed,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE6E9EF)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F1B2A4A),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: AppCircularLoader(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                      : Icon(icon, color: accent, size: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: Color(0xFF1B2A4A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8A94A6),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: accent.withValues(alpha: 0.7),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrintOptionsSheet extends StatefulWidget {
  const _PrintOptionsSheet();

  @override
  State<_PrintOptionsSheet> createState() => _PrintOptionsSheetState();
}
