import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/shared/widgets/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class PaymentStatusSection extends StatefulWidget {
  const PaymentStatusSection({super.key});

  @override
  State<PaymentStatusSection> createState() => _PaymentStatusSectionState();
}

class _PaymentStatusSectionState extends State<PaymentStatusSection> {
  String selectedStatus = 'Belum Lunas';
  bool payWithDP = false;
  final TextEditingController dpController = TextEditingController();
  final FocusNode _dpFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    dpController.addListener(_syncDPAmountFromController);
    final provider = context.read<TransactionProvider>();

    if (provider.isLunasMode) {
      selectedStatus = 'Lunas';
      payWithDP = false;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        provider.setPayWithDP(false);
      });
      return;
    }

    selectedStatus = 'Belum Lunas';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (provider.selectedCustomer != null) {
        provider.setPendingOrder(dpAmount: 0.0, isPaid: false);
      }
    });
  }

  @override
  void dispose() {
    dpController.removeListener(_syncDPAmountFromController);
    dpController.dispose();
    _dpFocusNode.dispose();
    super.dispose();
  }

  void _syncDPAmountFromController() {
    _updateDPAmount(dpController.text);
  }

  bool _isDpAboveGrandTotal(TransactionProvider provider) {
    if (!payWithDP || selectedStatus != 'Belum Lunas') return false;
    final dpAmount = CurrencyFormatter.parseRupiahToDouble(dpController.text);
    return dpAmount > provider.grandTotal;
  }

  void _updateDPAmount(String rawValue) {
    if (payWithDP && selectedStatus == 'Belum Lunas') {
      double dpAmount = CurrencyFormatter.parseRupiahToDouble(rawValue);
      final provider = context.read<TransactionProvider>();

      provider.setPendingOrder(dpAmount: dpAmount, isPaid: false);
    }
  }

  void _setPayWithDp(bool value, TransactionProvider provider) {
    setState(() {
      payWithDP = value;
      if (!payWithDP) {
        dpController.clear();
      }
    });
    provider.setPayWithDP(value);
    if (!value) {
      provider.setPendingOrder(dpAmount: 0.0, isPaid: false);
      provider.clearPaymentMethod();
    }
  }

  bool get canSelectPaymentMethod {
    if (selectedStatus == 'Lunas') return true;
    if (selectedStatus == 'Belum Lunas' && payWithDP) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TransactionProvider>();
    final isFromDetail = provider.isLunasMode;
    final isDpInvalid = _isDpAboveGrandTotal(provider);
    final bool isBelum = selectedStatus == 'Belum Lunas';

    void pickLunas() {
      setState(() {
        selectedStatus = 'Lunas';
        payWithDP = false;
        dpController.clear();
      });
      provider.setPayWithDP(false);
      provider.setPendingOrder(dpAmount: 0.0, isPaid: true);
      provider.clearPaymentMethod();
    }

    void pickBelum() {
      setState(() {
        selectedStatus = 'Belum Lunas';
        payWithDP = false;
        dpController.clear();
      });
      provider.setPayWithDP(false);
      provider.setPendingOrder(dpAmount: 0.0, isPaid: false);
      provider.clearPaymentMethod();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFEDEEF2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Segmented control
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F7),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _Segment(
                      label: 'Lunas',
                      selected: selectedStatus == 'Lunas',
                      enabled: !(isFromDetail || payWithDP) || isFromDetail,
                      onTap: isFromDetail || payWithDP ? null : pickLunas,
                    ),
                  ),
                  Expanded(
                    child: _Segment(
                      label: 'Belum Lunas',
                      selected: isBelum,
                      enabled: !isFromDetail,
                      onTap: isFromDetail ? null : pickBelum,
                    ),
                  ),
                ],
              ),
            ),
            if (!isFromDetail) ...[
              const SizedBox(height: 14),
              // DP toggle row
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: isBelum
                    ? () => _setPayWithDp(!payWithDP, provider)
                    : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: payWithDP && isBelum
                        ? AppPalette.primarySoft
                        : const Color(0xFFF8F9FB),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        payWithDP && isBelum
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 22,
                        color: isBelum && payWithDP
                            ? AppPalette.primary
                            : Colors.grey.shade400,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Bayar DP (Down Payment)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: AppFont.w600,
                            color: isBelum
                                ? AppPalette.ink
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: payWithDP && isBelum
                    ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Nominal DP',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: AppFont.w700,
                                    color: AppPalette.muted,
                                  ),
                                ),
                                Text(
                                  'Maks ${CurrencyFormatter.formatToRupiah(provider.grandTotal)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: dpController,
                              focusNode: _dpFocusNode,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                CurrencyInputFormatter(),
                              ],
                              onChanged: _updateDPAmount,
                              onTapOutside: (_) => _dpFocusNode.unfocus(),
                              textInputAction: TextInputAction.done,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: AppFont.w800,
                                color: AppPalette.ink,
                              ),
                              decoration: InputDecoration(
                                hintText: '0',
                                prefixText: 'Rp ',
                                prefixStyle: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: AppFont.w800,
                                  color: AppPalette.ink,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF8F9FB),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide(
                                    color: isDpInvalid
                                        ? const Color(0xFFE57373)
                                        : const Color(0xFFEDEEF2),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: const BorderSide(
                                    color: AppPalette.primary,
                                    width: 1.5,
                                  ),
                                ),
                                errorText: isDpInvalid
                                    ? 'Nominal DP tidak boleh melebihi total transaksi'
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> getPaymentData() {
    return {
      'status': selectedStatus,
      'payWithDP': payWithDP,
      'dpAmount': payWithDP
          ? CurrencyFormatter.parseRupiahToDouble(dpController.text)
          : 0.0,
      'canSelectPaymentMethod': canSelectPaymentMethod,
    };
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const _Segment({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppPalette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w700,
            color: selected
                ? Colors.white
                : (enabled ? AppPalette.ink : Colors.grey.shade400),
          ),
        ),
      ),
    );
  }
}

class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final formatted = CurrencyFormatter.formatInputToRupiah(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
