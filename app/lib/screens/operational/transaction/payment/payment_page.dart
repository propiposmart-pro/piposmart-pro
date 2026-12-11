import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/providers/metode_pembayaran_provider.dart';
import 'package:piposmart_pro/screens/operational/transaction/order/antar_jemput.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/discount_section.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/payment_method.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/widgets/payment_button.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/payment_info_section.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/widgets/payment_status_section.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/widgets/price_rounding.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/widgets/transaction_summary_section.dart';
import 'package:piposmart_pro/shared/orange_spinner.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../providers/transaction_provider.dart';

class PaymentPage extends StatefulWidget {
  const PaymentPage({super.key});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  final GlobalKey _paymentMethodKey = GlobalKey();
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<TransactionProvider>();
      final paymentMethodProvider = context.read<PaymentMethodProvider>();
      final isPaymentFeatureActive =
          context.read<AppProvider>().outlet?.isMetodePembayaran == 1;

      paymentMethodProvider.fetchPaymentMethods().then((_) {
        if (!mounted || isPaymentFeatureActive) return;

        final cashMethod = paymentMethodProvider.getCashPaymentMethod();
        if (cashMethod != null) {
          provider.setPaymentMethod(cashMethod);
        }
      });

      if (!provider.isLunasMode) {
        if (provider.selectedCustomer != null) {
          provider.setPayWithDP(false);
          provider.clearPaymentMethod();
          provider.setRoundingMode(RoundingMode.none);
          provider.setPendingOrder(dpAmount: 0.0, isPaid: false);
        }
      } else {
        provider.setRoundingMode(RoundingMode.none);
        // FIX: prefill data jemput/antar dari nota yang sudah ada
        provider.prefillJemputAntarFromPendingOrder();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TransactionProvider>(
      builder: (context, provider, child) {
        final bool isPelunasan = provider.isLunasMode;
        final appProvider = context.watch<AppProvider>();
        final authProvider = context.watch<AuthProvider>();
        final bool isDiskonEnabled = appProvider.outlet?.isFiturDiskon == 1;
        final bool isPaymentFeatureActive =
            appProvider.outlet?.isMetodePembayaran == 1;

        bool showRounding = false;

        if (!isPelunasan) {
          showRounding = true;
        } else {
          showRounding = provider.canRoundInPelunasan;
        }

        return Stack(
          children: [
            AppScaffold(
              backgroundColor: Colors.white,
              appBar: AppBar(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new,
                    color: Colors.black,
                    size: 20,
                  ),
                  onPressed: provider.isLoading
                      ? null
                      : () => Navigator.pop(context),
                ),
                title: Text(
                  isPelunasan ? 'Pelunasan Nota' : 'Pembayaran',
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 16,
                    fontWeight: AppFont.w800,
                  ),
                ),
              ),
              body: IgnorePointer(
                ignoring: provider.isLoading,
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _SummaryHeader(
                        name: provider.selectedCustomer?.name ?? 'Pelanggan',
                        itemCount: provider.displayCartItems.length,
                        total: provider.grandTotal,
                      ),

                      // 1. Status pembayaran (mode transaksi baru)
                      if (!isPelunasan) ...[
                        const _StepHeader(
                          number: 1,
                          title: 'Status pembayaran',
                        ),
                        const PaymentStatusSection(),
                      ],

                      // 2. Diskon
                      if (!isPelunasan && isDiskonEnabled) ...[
                        const _StepHeader(number: 2, title: 'Diskon'),
                        const DiscountSection(),
                      ],

                      // 3. Layanan
                      const _StepHeader(number: 3, title: 'Layanan'),
                      TransactionSummarySection(
                        cartItems: provider.displayCartItems,
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: JemputAntarWidget(
                          initialData: provider.jemputAntar,
                          lockDeliveryFee:
                              isPelunasan && !authProvider.canUpdateDeliveryFee,
                          onUnauthorizedFeeEdit: () {
                            CustomToast.show(
                              context,
                              message:
                                  'Anda tidak memiliki izin untuk mengubah biaya antar/jemput.',
                              isError: true,
                            );
                          },
                          startExpanded: isPelunasan ? false : null,
                          onChanged: provider.setJemputAntar,
                        ),
                      ),

                      const PaymentInfoSection(),

                      if (showRounding) const RoundingSelector(),

                      // 4. Metode pembayaran
                      const _StepHeader(number: 4, title: 'Metode pembayaran'),
                      if (provider.canShowPaymentMethod ||
                          !isPaymentFeatureActive)
                        PaymentMethodSection(key: _paymentMethodKey)
                      else
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F7FA),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 20,
                                color: AppPalette.muted,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Pilih Lunas atau centang Bayar DP untuk memilih metode pembayaran.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
              bottomNavigationBar: IgnorePointer(
                ignoring: provider.isLoading,
                child: PaymentBottomButton(
                  provider: provider,
                  paymentMethodKey: _paymentMethodKey,
                ),
              ),
            ),

            // Loading overlay
            if (provider.isLoading)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.5),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OrangeSpinner(size: 80),
                        SizedBox(height: 16),
                        Text(
                          'Memproses pembayaran...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: AppFont.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StepHeader extends StatelessWidget {
  final int number;
  final String title;

  const _StepHeader({required this.number, required this.title});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w800,
            color: AppPalette.ink,
          ),
        ),
      ),
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  final String name;
  final int itemCount;
  final double total;

  const _SummaryHeader({
    required this.name,
    required this.itemCount,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((e) => e[0].toUpperCase())
              .join();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: AppFont.w800,
                color: AppPalette.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: AppFont.w800,
                    color: AppPalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$itemCount layanan',
                  style: const TextStyle(fontSize: 12, color: AppPalette.muted),
                ),
              ],
            ),
          ),
          Text(
            CurrencyFormatter.formatToRupiah(total),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: AppFont.w900,
              color: AppPalette.primary,
            ),
          ),
        ],
      ),
    );
  }
}
