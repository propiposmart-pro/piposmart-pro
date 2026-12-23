import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/utils/payment_asset_util.dart';
import 'package:piposmart_pro/data/models/metode_pembayaran_model.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/metode_pembayaran_provider.dart';
import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/utils/quantity_formatter.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/screens/settings/outlet/metode_pembayaran/widgets/modal_add_metode_pembayaran.dart';

import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/providers/customer_deposit_provider.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';
import 'package:piposmart_pro/screens/operational/customer/customer_deposit_topup_screen.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:intl/intl.dart';

class PaymentMethodModal extends StatelessWidget {
  final Function(String category)? onCategorySelected;

  // Reset category dari luar setelah metode dipilih.
  final VoidCallback? onCategoryReset;
  final VoidCallback? onManageMethods;

  const PaymentMethodModal({
    super.key,
    this.onCategorySelected,
    this.onCategoryReset,
    this.onManageMethods,
  });

  static const _ink = Color(0xFF1F2937);
  static const _line = Color(0xFFE5E7EB);
  static const _muted = Color(0xFF9CA3AF);
  static const _fill = Color(0xFFF3F4F6);

  Future<void> _openAddMethodForm(BuildContext context) async {
    await showDialog(context: context, builder: (_) => const ModalAddPayment());

    if (context.mounted) {
      await context.read<PaymentMethodProvider>().fetchPaymentMethods();
    }
  }

  Future<void> _openDepositTopUp(BuildContext context) async {
    final customer = context.read<TransactionProvider>().selectedCustomer;
    if (customer == null) return;
    final navigator = Navigator.of(context);
    await navigator.push(
      MaterialPageRoute(
        builder: (_) => CustomerDepositTopupScreen(customer: customer),
      ),
    );
    if (!context.mounted) return;
    await Future.wait([
      context.read<CustomerDepositProvider>().fetch(customer.id),
      context.read<CustomerProvider>().fetchCustomers(),
    ]);
  }

  String _formatRupiah(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(amount);
  }

  void _selectDeposit(
    BuildContext context,
    TransactionProvider tp, {
    required String id,
    required String title,
    required String detail,
    bool partial = false,
  }) {
    tp.setPaymentMethod(
      PaymentMethod(
        id: id,
        outletId: '',
        name: title,
        description: detail,
        category: 'Deposit',
        status: 1,
      ),
    );
    tp.setCashReceived(0);
    onCategoryReset?.call();
    // Deposit sebagian: sheet tetap terbuka untuk memilih metode sisa.
    if (partial) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F7F9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHandleBar(),
          _buildHeader(context),
          Flexible(
            child: Consumer2<PaymentMethodProvider, TransactionProvider>(
              builder: (context, paymentProvider, transactionProvider, child) {
                final bool isPaymentFeatureActive =
                    context.watch<AppProvider>().outlet?.isMetodePembayaran ==
                    1;
                final depositProvider = context
                    .watch<CustomerDepositProvider>();

                if (paymentProvider.isLoading) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: AppCircularLoader(),
                    ),
                  );
                }

                final allMethods = <PaymentMethod>[
                  ...(isPaymentFeatureActive
                      ? paymentProvider.getActivePaymentMethods()
                      : [
                          if (paymentProvider.getCashPaymentMethod() != null)
                            paymentProvider.getCashPaymentMethod()!,
                        ]),
                ];
                final deposit = depositProvider.balance;
                final currentCustomerId =
                    transactionProvider.selectedCustomer?.id;
                if (!transactionProvider.payWithDP &&
                    deposit != null &&
                    currentCustomerId != null &&
                    deposit.customerId == currentCustomerId &&
                    (deposit.balanceRupiah > 0 || deposit.balanceKg > 0)) {
                  allMethods.add(
                    PaymentMethod(
                      id: 'DEPOSIT',
                      outletId: deposit.outletId,
                      name: 'Deposit',
                      description: 'Pilih saldo Rupiah atau Kg',
                      category: 'Deposit',
                      status: 1,
                    ),
                  );
                }
                final groupedMethods = _groupByCategory(allMethods);
                final categories = groupedMethods.keys.toList();

                if (categories.isEmpty) {
                  return _buildEmpty(context, isPaymentFeatureActive);
                }

                final sisaMethods = allMethods
                    .where((m) => m.category.toLowerCase() != 'deposit')
                    .toList();
                final rows = <Widget>[];
                for (final category in categories) {
                  final methods = groupedMethods[category]!;
                  final lower = category.toLowerCase();
                  if (lower == 'deposit') {
                    rows.addAll(
                      _depositRows(context, transactionProvider, sisaMethods),
                    );
                  } else if (lower == 'qris' && methods.length > 1) {
                    rows.addAll(
                      _qrisRows(context, methods, transactionProvider),
                    );
                  } else {
                    rows.add(
                      _categoryRow(
                        context,
                        category,
                        methods,
                        transactionProvider,
                      ),
                    );
                  }
                }

                return Stack(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'PILIH CARA BAYAR',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 0.8,
                              fontWeight: AppFont.w700,
                              color: _muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: _line),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: Column(children: _joinRows(rows)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (depositProvider.loading)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          color: AppPalette.primary,
                          backgroundColor: AppPalette.primaryPale,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, bool isPaymentFeatureActive) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _fill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.payment_rounded, color: _muted),
          ),
          const SizedBox(height: 14),
          const Text(
            'Tidak ada metode pembayaran',
            style: TextStyle(
              fontSize: 15,
              fontWeight: AppFont.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isPaymentFeatureActive
                ? 'Tambahkan metode pembayaran untuk outlet ini.'
                : 'Fitur metode pembayaran nonaktif. Transaksi hanya memakai Cash.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _muted),
          ),
          if (context.read<AuthProvider>().actorType == 'user') ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _openAddMethodForm(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah Metode'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.primary,
                side: const BorderSide(color: AppPalette.primaryBorder),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _joinRows(List<Widget> rows) {
    final out = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        out.add(
          const Divider(height: 1, thickness: 1, indent: 74, color: _line),
        );
      }
      out.add(rows[i]);
    }
    return out;
  }

  Widget _radio({required bool selected, required bool enabled}) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? AppPalette.primary : const Color(0xFFD1D5DB),
          width: selected ? 2 : 1.5,
        ),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppPalette.primary,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
    );
  }

  Widget _row({
    required Widget leading,
    required String title,
    required String subtitle,
    required bool enabled,
    required bool selected,
    required VoidCallback? onTap,
    Widget? trailing,
    bool warn = false,
  }) {
    return Material(
      color: selected
          ? AppPalette.primarySoft.withValues(alpha: 0.45)
          : Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: AppFont.w700,
                        color: enabled ? _ink : _muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: warn && !enabled ? AppPalette.danger : _muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              trailing ?? _radio(selected: selected, enabled: enabled),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconTile(IconData icon, {required bool active}) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: active ? AppPalette.primarySoft : _fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 22, color: active ? AppPalette.primary : _muted),
    );
  }

  Widget _categoryRow(
    BuildContext context,
    String category,
    List<PaymentMethod> methods,
    TransactionProvider tp,
  ) {
    final selected = tp.selectedPaymentMethod;
    final isSelected = selected?.category == category;
    final multi = methods.length > 1;

    return _row(
      leading: _buildLeadingIcon(category, isSelected, selected),
      title: _getDisplayName(category),
      subtitle: _getCategorySubtitle(category, methods.length),
      enabled: true,
      selected: isSelected,
      trailing: multi
          ? const Icon(Icons.chevron_right_rounded, color: _muted)
          : null,
      onTap: () {
        FocusScope.of(context).unfocus();
        if (!multi) {
          tp.setPaymentMethod(methods.first);
          if (methods.first.category.toLowerCase() != 'cash') {
            tp.setCashReceived(0);
          }
          onCategoryReset?.call();
          Navigator.pop(context);
        } else {
          tp.clearPaymentMethod();
          tp.setCashReceived(0);
          Navigator.pop(context);
          onCategorySelected?.call(category);
        }
      },
    );
  }

  List<Widget> _qrisRows(
    BuildContext context,
    List<PaymentMethod> methods,
    TransactionProvider tp,
  ) {
    final selected = tp.selectedPaymentMethod;
    return [
      for (final method in methods)
        _row(
          leading: _buildLeadingIcon('QRIS', selected?.id == method.id, method),
          title: method.isNobu ? 'QRIS Nobu' : 'QRIS Outlet',
          subtitle: method.isNobu
              ? 'QR dinamis · Otomatis'
              : 'Scan QR · Manual',
          enabled: true,
          selected: selected?.id == method.id,
          onTap: () {
            tp.setPaymentMethod(method);
            tp.setCashReceived(0);
            onCategoryReset?.call();
            Navigator.pop(context);
          },
        ),
    ];
  }

  List<Widget> _depositRows(
    BuildContext context,
    TransactionProvider tp,
    List<PaymentMethod> sisaMethods,
  ) {
    final deposit = context.watch<CustomerDepositProvider>().balance;
    // Pengaman: hanya pakai saldo bila benar milik pelanggan transaksi ini.
    final currentCustomerId = tp.selectedCustomer?.id;
    if (deposit == null ||
        currentCustomerId == null ||
        deposit.customerId != currentCustomerId) {
      return const [];
    }

    final cart = tp.displayCartItems;
    final totalKg = cart.fold<double>(0, (sum, item) => sum + item.qty);
    final allItemsKg =
        cart.isNotEmpty &&
        cart.every((item) => item.unit.trim().toLowerCase() == 'kg');
    final hasDelivery =
        tp.jemputAntar.jemputEnabled || tp.jemputAntar.antarEnabled;
    final totalToPay = tp.totalToPay;
    const deliveryReason = 'Deposit hanya untuk cucian, tanpa antar/jemput';

    // Deposit hanya untuk pelunasan penuh, tidak untuk DP / Belum Lunas.
    final isLunasPayment = tp.isLunasMode || tp.isPaidStatus;
    final rupiahEnabled =
        isLunasPayment && !hasDelivery && deposit.balanceRupiah > 0;
    final rupiahFull = deposit.balanceRupiah >= totalToPay;
    final kgEnabled =
        isLunasPayment &&
        allItemsKg &&
        totalKg > 0 &&
        deposit.balanceKg >= totalKg;
    final needTopUp =
        tp.selectedCustomer != null &&
        !hasDelivery &&
        (deposit.balanceRupiah < totalToPay ||
            (allItemsKg && deposit.balanceKg < totalKg));

    final rupiahDetail = hasDelivery
        ? deliveryReason
        : !isLunasPayment
        ? 'Hanya untuk pelunasan penuh'
        : !rupiahEnabled
        ? 'Saldo habis'
        : rupiahFull
        ? 'Saldo ${_formatRupiah(deposit.balanceRupiah)}'
        : 'Saldo ${_formatRupiah(deposit.balanceRupiah)} · sisa ${_formatRupiah(totalToPay - deposit.balanceRupiah)} dibayar lain';
    final kgDetail = hasDelivery
        ? deliveryReason
        : !isLunasPayment
        ? 'Hanya untuk pelunasan penuh'
        : kgEnabled
        ? 'Saldo ${formatCompactQuantity(deposit.balanceKg)} Kg'
        : !allItemsKg
        ? 'Tidak tersedia · Campuran Kg & Pcs'
        : totalKg > 0 && deposit.balanceKg < totalKg
        ? 'Kurang ${formatCompactQuantity(totalKg - deposit.balanceKg)} Kg'
        : 'Saldo tidak cukup';

    final selectedId = tp.selectedPaymentMethod?.id;
    return [
      _row(
        leading: _iconTile(
          Icons.account_balance_wallet_outlined,
          active: rupiahEnabled,
        ),
        title: 'Deposit Rupiah',
        subtitle: rupiahDetail,
        enabled: rupiahEnabled,
        selected: selectedId == 'DEPOSIT_RUPIAH',
        warn: true,
        onTap: () => _selectDeposit(
          context,
          tp,
          id: 'DEPOSIT_RUPIAH',
          title: 'Deposit Rupiah',
          detail: rupiahDetail,
          partial: !rupiahFull,
        ),
      ),
      _row(
        leading: _iconTile(Icons.scale_outlined, active: kgEnabled),
        title: 'Deposit Kg',
        subtitle: kgDetail,
        enabled: kgEnabled,
        selected: selectedId == 'DEPOSIT_KG',
        warn: true,
        onTap: () => _selectDeposit(
          context,
          tp,
          id: 'DEPOSIT_KG',
          title: 'Deposit Kg',
          detail: kgDetail,
        ),
      ),
      if (needTopUp)
        _row(
          leading: _iconTile(Icons.add_rounded, active: true),
          title: 'Top Up Deposit',
          subtitle: 'Saldo kurang? Isi saldo pelanggan ini',
          enabled: true,
          selected: false,
          trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
          onTap: () => _openDepositTopUp(context),
        ),
      if (selectedId == 'DEPOSIT_RUPIAH' && rupiahEnabled && !rupiahFull) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Text(
            'Sisa ${_formatRupiah(totalToPay - deposit.balanceRupiah)} dibayar dengan',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: AppFont.w700,
              color: _muted,
            ),
          ),
        ),
        for (final method in sisaMethods)
          _row(
            leading: _iconTile(Icons.payments_outlined, active: true),
            title: method.name,
            subtitle: method.category,
            enabled: true,
            selected: tp.selectedSisaPaymentMethod?.id == method.id,
            onTap: () {
              tp.setSisaPaymentMethod(
                method,
                amount: totalToPay - deposit.balanceRupiah,
              );
              onCategoryReset?.call();
              Navigator.pop(context);
            },
          ),
      ],
    ];
  }

  Widget _buildSelectedSubtitle(PaymentMethod method) {
    final methodCategory = method.category.toLowerCase();

    if (methodCategory == 'transfer') {
      String bankLabel = '';
      if (method.bankName != null && method.bankName!.isNotEmpty) {
        final fullBankName = _getFullBankName(method.bankName!);
        bankLabel = fullBankName != method.bankName!
            ? '$fullBankName (${method.bankName})'
            : method.bankName!;
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bankLabel.isNotEmpty)
            Text(
              bankLabel,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (method.accountHolder != null && method.accountHolder!.isNotEmpty)
            Text(
              method.accountHolder!,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (method.accountNumber != null && method.accountNumber!.isNotEmpty)
            Text(
              method.accountNumber!,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      );
    } else if (methodCategory == 'e-wallet') {
      final providerName = method.ewalletProvider != null
          ? _getEwalletDisplayName(method.ewalletProvider!)
          : '';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (providerName.isNotEmpty)
            Text(
              providerName,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (method.accountHolder != null && method.accountHolder!.isNotEmpty)
            Text(
              method.accountHolder!,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (method.accountNumber != null && method.accountNumber!.isNotEmpty)
            Text(
              method.accountNumber!,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      );
    }

    return Text(
      'Terpilih',
      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
    );
  }

  Widget _buildLeadingIcon(
    String category,
    bool isSelected,
    PaymentMethod? selected,
  ) {
    String iconPath;
    if (isSelected && selected != null) {
      final selectedCategory = selected.category.toLowerCase();
      if (selectedCategory == 'transfer' && selected.bankName != null) {
        iconPath =
            PaymentAssetUtil.getBankLogo(selected.bankName!) ??
            PaymentAssetUtil.getCategoryImage(category);
      } else if (selectedCategory == 'e-wallet' &&
          selected.ewalletProvider != null) {
        iconPath =
            PaymentAssetUtil.getEwalletLogo(selected.ewalletProvider!) ??
            PaymentAssetUtil.getCategoryImage(category);
      } else {
        iconPath = PaymentAssetUtil.getCategoryImage(category);
      }
    } else {
      iconPath = PaymentAssetUtil.getCategoryImage(category);
    }

    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _getIconBackgroundColor(category),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Image.asset(
        iconPath,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            _getFallbackIcon(category),
            size: 24,
            color: _getIconColor(category),
          );
        },
      ),
    );
  }

  Color _getIconBackgroundColor(String category) {
    switch (category.toLowerCase()) {
      case 'cash':
        return const Color(0xFFE8F5E9);
      case 'transfer':
        return const Color(0xFFE3F2FD);
      case 'e-wallet':
        return const Color(0xFFF3E5F5);
      case 'qris':
        return const Color(0xFFFFF3E0);
      case 'deposit':
        return const Color(0xFFFFF0E8);
      default:
        return Colors.grey.shade100;
    }
  }

  Color _getIconColor(String category) {
    switch (category.toLowerCase()) {
      case 'cash':
        return const Color(0xFF4CAF50);
      case 'transfer':
        return const Color(0xFF2196F3);
      case 'e-wallet':
        return const Color(0xFF9C27B0);
      case 'qris':
        return AppPalette.warning;
      case 'deposit':
        return AppPalette.primary;
      default:
        return Colors.grey.shade600;
    }
  }

  IconData _getFallbackIcon(String category) {
    switch (category.toLowerCase()) {
      case 'cash':
        return Icons.account_balance_wallet;
      case 'transfer':
        return Icons.account_balance;
      case 'e-wallet':
        return Icons.phone_android;
      case 'qris':
        return Icons.qr_code_scanner;
      case 'deposit':
        return Icons.account_balance_wallet_outlined;
      default:
        return Icons.payment;
    }
  }

  Map<String, List<PaymentMethod>> _groupByCategory(
    List<PaymentMethod> methods,
  ) {
    final Map<String, List<PaymentMethod>> grouped = {};
    for (var method in methods.where((e) => e.isActive)) {
      final category = _canonicalCategory(method.category);
      grouped.putIfAbsent(category, () => []).add(method);
    }
    final order = ['Cash', 'Transfer', 'E-Wallet', 'QRIS', 'Deposit'];
    return {
      for (var key in order)
        if (grouped.containsKey(key)) key: grouped[key]!,
    };
  }

  String _canonicalCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'cash':
      case 'tunai':
        return 'Cash';
      case 'transfer':
        return 'Transfer';
      case 'e-wallet':
      case 'ewallet':
      case 'e_wallet':
        return 'E-Wallet';
      case 'qris':
        return 'QRIS';
      default:
        return category;
    }
  }

  String _getDisplayName(String category) {
    const displayNames = {
      'Transfer': 'Transfer Bank',
      'Cash': 'Cash',
      'E-Wallet': 'E-wallet',
      'QRIS': 'QRIS',
      'Deposit': 'Saldo Deposit',
    };
    return displayNames[category] ?? category;
  }

  String _getEwalletDisplayName(String provider) {
    final Map<String, String> ewalletNames = {
      'gopay': 'GoPay',
      'ovo': 'OVO',
      'dana': 'DANA',
      'shopeepay': 'ShopeePay',
      'linkaja': 'LinkAja',
      'jenius': 'Jenius',
    };
    final lowerProvider = provider.toLowerCase();
    for (var entry in ewalletNames.entries) {
      if (entry.key == lowerProvider) return entry.value;
    }
    return provider.substring(0, 1).toUpperCase() + provider.substring(1);
  }

  String _getFullBankName(String bankName) {
    final Map<String, String> shortToFullNames = {
      'BCA': 'Bank Central Asia',
      'BNI': 'Bank Negara Indonesia',
      'BRI': 'Bank Rakyat Indonesia',
      'Mandiri': 'Bank Mandiri',
      'CIMB': 'CIMB Niaga',
      'BSI': 'Bank Syariah Indonesia',
      'Permata': 'Bank Permata',
      'Danamon': 'Bank Danamon',
      'BTPN': 'Bank BTPN',
      'Mega': 'Bank Mega',
      'OCBC NISP': 'Bank OCBC NISP',
      'Panin': 'Bank Panin',
      'UOB': 'Bank UOB Indonesia',
    };
    if (shortToFullNames.containsKey(bankName)) {
      return shortToFullNames[bankName]!;
    }
    final upperBankName = bankName.toUpperCase();
    for (var entry in shortToFullNames.entries) {
      if (entry.key.toUpperCase() == upperBankName) {
        return entry.value;
      }
    }
    return bankName;
  }

  String _getCategorySubtitle(String category, int count) {
    switch (category.toLowerCase()) {
      case 'cash':
        return 'Bayar di tempat';
      case 'transfer':
        return 'BCA, Mandiri, BNI, BRI..';
      case 'e-wallet':
        return 'GoPay, OVO, Dana, ShopeePay..';
      case 'qris':
        return 'Scan QR untuk bayar';
      default:
        if (count > 1) return '$count pilihan tersedia';
        return 'Bayar via ${_getDisplayName(category)}';
    }
  }

  Widget _buildHandleBar() {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 6),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: const Color(0xFFD5D9E2),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final bool isPaymentFeatureActive =
        context.watch<AppProvider>().outlet?.isMetodePembayaran == 1;
    final canAdd =
        isPaymentFeatureActive &&
        context.read<AuthProvider>().actorType == 'user';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 16, 16),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Metode Pembayaran',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
          if (canAdd)
            InkWell(
              onTap: onManageMethods ?? () => _openAddMethodForm(context),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      size: 18,
                      color: AppPalette.primary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Tambah',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: AppFont.w700,
                        color: AppPalette.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
