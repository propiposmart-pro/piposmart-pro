import 'dart:async';

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/data/models/customer_model.dart';
import 'package:piposmart_pro/data/models/setting_nota_model.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/setting_nota_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/nobu_qris_payment_screen.dart';
import 'package:piposmart_pro/screens/operational/transaction/payment/widgets/modal_uang_kembalian.dart';
import 'package:piposmart_pro/screens/operational/transaction/widgets/modal_succes_order.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:piposmart_pro/shared/widgets/loading_scren.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';

class PaymentBottomButton extends StatelessWidget {
  final TransactionProvider provider;
  final GlobalKey? paymentMethodKey;
  const PaymentBottomButton({
    super.key,
    required this.provider,
    this.paymentMethodKey,
  });

  bool _canProceed(bool isPaymentFeatureActive) {
    if (!provider.isLunasMode && provider.payWithDP && provider.dpAmount <= 0) {
      return false;
    }
    if (!provider.isLunasMode &&
        provider.payWithDP &&
        provider.dpAmount > provider.grandTotal) {
      return false;
    }
    if (!isPaymentFeatureActive) {
      return !provider.canShowPaymentMethod ||
          provider.selectedPaymentMethod != null;
    }
    if (provider.isLunasMode || provider.isPaidStatus) return true;
    if (!provider.isPaidStatus) {
      if (provider.payWithDP) {
        return provider.dpAmount > 0 && provider.selectedPaymentMethod != null;
      }
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final isLunasMode = provider.isLunasMode;
    final double bottomAmount = provider.totalToPay;
    final appProvider = context.watch<AppProvider>();
    final bool isPaymentFeatureActive =
        appProvider.outlet?.isMetodePembayaran == 1;
    // Transaksi tetap diperbolehkan setelah trial/paket berakhir.
    final canSubmit = _canProceed(isPaymentFeatureActive);
    // Metode pembayaran wajib hanya untuk Lunas atau Bayar DP.
    // Pesanan belum lunas (tanpa DP) boleh disimpan tanpa metode.
    final needsPaymentMethod =
        (isLunasMode || provider.isPaidStatus || provider.payWithDP) &&
        provider.selectedPaymentMethod == null;

    final String bottomLabel;
    if (isLunasMode) {
      bottomLabel = 'Total Pelunasan';
    } else if (provider.payWithDP) {
      bottomLabel = 'DP Dibayar';
    } else {
      bottomLabel = 'Total Pesanan';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEDEEF2))),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F7FA),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    bottomLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: AppFont.w800,
                      color: AppPalette.ink,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      currencyFormatter.format(bottomAmount),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (needsPaymentMethod)
              OutlinedButton(
                onPressed: () => _handlePayment(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(58),
                  foregroundColor: AppPalette.primary,
                  side: const BorderSide(color: AppPalette.primary, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shopping_bag_outlined, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Pilih Metode Pembayaran',
                      style: TextStyle(fontSize: 16, fontWeight: AppFont.w800),
                    ),
                  ],
                ),
              )
            else
              LoadingButton(
                height: 58,
                borderRadius: 18,
                icon: Icons.shopping_bag_outlined,
                label:
                    (isLunasMode || provider.isPaidStatus) &&
                        provider.selectedPaymentMethod == null
                    ? 'Pilih Metode Pembayaran'
                    : (isLunasMode || provider.isPaidStatus)
                    ? 'Konfirmasi Pelunasan'
                    : 'Buat Pesanan',
                isLoading: provider.isLoading,
                // Tombol tetap bisa ditekan saat metode belum dipilih, supaya
                // pengingat muncul (lihat _handlePayment).
                isDisabled:
                    (!canSubmit && !needsPaymentMethod) || provider.isLoading,
                onPressed: () => _handlePayment(context),
              ),
          ],
        ),
      ),
    );
  }

  bool _isCashPayment(String? category) {
    if (category == null) return false;
    return category.toLowerCase() == 'cash' ||
        category.toLowerCase() == 'tunai';
  }

  Future<void> _handlePayment(BuildContext context) async {
    final trxProvider = context.read<TransactionProvider>();
    // Validasi data pesanan (termasuk alamat jemput/antar) dulu, sebelum
    // dialog kembalian atau proses pembuatan pesanan dijalankan.
    if (!trxProvider.isLunasMode) {
      final orderError = trxProvider.validateOrderData();
      if (orderError != null) {
        CustomToast.show(context, message: orderError, isError: true);
        return;
      }
    }
    final isPaymentFeatureActive =
        context.read<AppProvider>().outlet?.isMetodePembayaran == 1;
    final selectedMethod = trxProvider.selectedPaymentMethod;
    final needsMethodNow =
        (trxProvider.isLunasMode ||
            trxProvider.isPaidStatus ||
            trxProvider.payWithDP) &&
        selectedMethod == null;
    if (isPaymentFeatureActive && needsMethodNow) {
      CustomToast.show(
        context,
        message: 'Pilih metode pembayaran terlebih dahulu',
        isError: true,
      );
      final target = paymentMethodKey?.currentContext;
      if (target != null) {
        await Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          alignment: 0.2,
        );
      }
      return;
    }
    final bool isPiutangMurni =
        !trxProvider.isLunasMode &&
        !trxProvider.isPaidStatus &&
        !trxProvider.payWithDP;

    if (!trxProvider.isLunasMode &&
        trxProvider.payWithDP &&
        trxProvider.dpAmount <= 0) {
      CustomToast.show(
        context,
        message: 'Nominal DP wajib diisi',
        isError: true,
      );
      return;
    }

    final totalToPay = trxProvider.totalToPay;
    final isCash =
        selectedMethod != null && _isCashPayment(selectedMethod.category);

    if (isPiutangMurni || !isCash) {
      await _processPayment(context);
      return;
    }

    double cashReceived = trxProvider.cashReceived;
    if (cashReceived <= 0) {
      cashReceived = totalToPay;
      trxProvider.setCashReceived(totalToPay);
    }

    if (cashReceived < totalToPay - 0.01) {
      final fmt = NumberFormat.currency(
        locale: 'id',
        symbol: 'Rp ',
        decimalDigits: 0,
      );
      CustomToast.show(
        context,
        message: 'Uang kurang dari total (${fmt.format(totalToPay)})!',
        isError: true,
      );
      return;
    }

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ChangeMoneyModal(
        cashReceived: cashReceived,
        totalAmount: totalToPay,
        onConfirm: () async => await _processPayment(context),
      ),
    );
  }

  Future<void> _processPayment(BuildContext context) async {
    final trxProvider = context.read<TransactionProvider>();
    final selectedMethodBeforeCreate = trxProvider.selectedPaymentMethod;
    final isNobuPayment = selectedMethodBeforeCreate?.isNobu == true;

    if (trxProvider.isLunasMode) {
      // Pelunasan via QRIS Nobu harus melalui pemindaian QR — jangan tandai
      // lunas manual lewat endpoint /payment. Rutekan ke layar QRIS (QR
      // idempoten di backend: bila masih ada QR aktif, dipakai ulang), dan
      // settlement mengalir dari callback/polling Nobu seperti transaksi baru.
      if (isNobuPayment) {
        final orderId = trxProvider.transactionIdFromDetail ?? '';
        if (orderId.isEmpty) {
          CustomToast.show(
            context,
            message: 'ID transaksi tidak ditemukan untuk QRIS',
            isError: true,
          );
          return;
        }
        final paid = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => NobuQrisPaymentScreen(orderId: orderId),
          ),
        );
        if (paid == true && context.mounted) {
          CustomToast.show(context, message: 'Pelunasan QRIS berhasil!');
          Navigator.pop(context, true);
        }
        return;
      }
      final res = await trxProvider.processLunas();
      if (!context.mounted) return;
      if (res['success'] == true) {
        CustomToast.show(
          context,
          message: res['message'] ?? 'Pelunasan berhasil!',
        );
        Navigator.pop(context, true);
      } else {
        CustomToast.show(
          context,
          message: res['message'] ?? 'Gagal memproses pelunasan',
          isError: true,
        );
      }
      return;
    }

    final notaProvider = context.read<NotaSettingsProvider>();
    final res = await trxProvider.createTransaction(
      forcePending: isNobuPayment,
    );
    if (!context.mounted) return;

    if (res['success'] == true) {
      final snapshot = res['snapshot'] as Map<String, dynamic>;

      // Pengaturan nota sudah diprefetch dari halaman pembayaran.
      final notaSettingsFuture = notaProvider.notaSettings == null
          ? notaProvider.fetchNotaSettings()
          : Future<void>.value();

      // Foto sebelum dicuci dari layar Buat Pesanan, diunggah ke transaksi baru.
      final fotoSebelum = trxProvider.pendingFotoSebelum;
      if (fotoSebelum != null) {
        final trxMap = res['transaction'] as Map<String, dynamic>?;
        final trxId =
            '${trxMap?['id'] ?? trxMap?['tr_id'] ?? snapshot['tr_id'] ?? ''}';
        if (trxId.isNotEmpty) {
          // Upload foto tidak boleh menahan layar sukses. Kompresi dan upload
          // berjalan di belakang setelah transaksi utama berhasil dibuat.
          unawaited(
            trxProvider.uploadLaundryPhoto(trxId, 'sebelum', fotoSebelum).then((
              error,
            ) {
              if (error != null) {
                debugPrint('Foto sebelum dicuci gagal diunggah: $error');
              }
            }),
          );
        }
        trxProvider.setPendingFotoSebelum(null);
      }
      await notaSettingsFuture;
      if (isNobuPayment) {
        final transaction = res['transaction'] as Map<String, dynamic>?;
        final orderId =
            '${transaction?['id'] ?? transaction?['tr_id'] ?? snapshot['tr_id'] ?? ''}';
        if (orderId.isEmpty) {
          CustomToast.show(
            context,
            message: 'ID transaksi tidak ditemukan untuk QRIS',
            isError: true,
          );
          return;
        }
        // Transaksi sudah dibuat (pending). Pembuatan QR + retry ditangani di
        // dalam NobuQrisPaymentScreen sehingga kegagalan sesaat dari Nobu
        // (500/timeout) tidak meninggalkan kasir di halaman pembayaran dengan
        // keranjang kosong.
        final paid = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => NobuQrisPaymentScreen(orderId: orderId),
          ),
        );
        if (paid == true && context.mounted) {
          // QRIS membayar penuh sisa tagihan; tandai snapshot lunas agar nota
          // dan struk yang dicetak akurat, lalu masuk ke alur sukses yang sama
          // dengan metode pembayaran lain (cetak/kirim nota).
          snapshot['payment_status'] = 'Lunas';
          snapshot['tr_status_pembayaran'] = 'Lunas';
          snapshot['payment_display'] =
              selectedMethodBeforeCreate?.name ??
              snapshot['payment_display'] ??
              'QRIS';
          await _showOrderSuccess(context, res, notaProvider);
        }
        return;
      }
      if (selectedMethodBeforeCreate != null) {
        snapshot['payment_display'] = selectedMethodBeforeCreate.isNobu
            ? 'QRIS Nobu'
            : selectedMethodBeforeCreate.category.toLowerCase() == 'qris'
            ? 'QRIS Outlet'
            : selectedMethodBeforeCreate.name;
      }
      await _showOrderSuccess(context, res, notaProvider);
    } else {
      CustomToast.show(
        context,
        message: res['message'] ?? 'Gagal membuat transaksi',
        isError: true,
      );
    }
  }

  /// Menampilkan layar sukses order (struk/nota) yang dipakai bersama oleh
  /// semua metode pembayaran, termasuk QRIS Nobu setelah pembayaran diterima.
  Future<void> _showOrderSuccess(
    BuildContext context,
    Map<String, dynamic> res,
    NotaSettingsProvider notaProvider,
  ) async {
    final snapshot = res['snapshot'] as Map<String, dynamic>;
    final customer = snapshot['customer'] as Customer?;
    NotaSettings? nota = notaProvider.notaSettings;
    if (nota == null) {
      await notaProvider.fetchNotaSettings();
      if (!context.mounted) return;
      nota = context.read<NotaSettingsProvider>().notaSettings;
    }

    final jemputAntar = snapshot['jemput_antar'] as Map<String, dynamic>?;
    final jemputBiaya =
        (jemputAntar?['jemput_biaya'] ?? snapshot['jemput_biaya'] ?? 0.0)
            .toDouble();
    final antarBiaya =
        (jemputAntar?['antar_biaya'] ?? snapshot['antar_biaya'] ?? 0.0)
            .toDouble();
    final double subtotalItems = (snapshot['subtotal'] ?? 0.0).toDouble();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => OrderSuccessModal(
          parentContext: context,
          snapshot: snapshot,
          nota: nota,
          customer: customer,
          customerId: customer?.kode ?? '000',
          customerName: customer?.name ?? '-',
          orderDetail: snapshot['order_detail'] ?? '-',
          perfume: snapshot['parfum_nama'] ?? '-',
          entryDate: DateFormat(
            'dd/MM/yyyy | HH:mm',
          ).format(snapshot['created_at'] as DateTime? ?? DateTime.now()),
          estimatedDate: snapshot['estimated_date'] != null
              ? DateFormat(
                  'dd/MM/yyyy | HH:mm',
                ).format(snapshot['estimated_date'] as DateTime)
              : '-',
          paymentStatus: snapshot['payment_status'] ?? '-',
          paymentMethod: snapshot['payment_display'] ?? 'Bayar Nanti',
          totalOrder: subtotalItems,
          nominalDP: (snapshot['dp_amount'] ?? 0.0).toDouble(),
          discount: (snapshot['discount_amount'] ?? 0.0).toDouble(),
          roundingAmount:
              (snapshot['rounding_amount'] ?? snapshot['tr_rounding'] ?? 0.0)
                  .toDouble(),
          total: (snapshot['grand_total'] ?? 0.0).toDouble(),
          sisaBayar:
              ((snapshot['grand_total'] ?? 0.0) -
                      (snapshot['dp_amount'] ?? 0.0))
                  .toDouble(),
          jemputBiaya: jemputBiaya,
          antarBiaya: antarBiaya,
        ),
      ),
      (route) => false,
    );
  }
}
