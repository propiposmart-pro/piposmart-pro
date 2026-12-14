import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:piposmart_pro/core/utils/api_client.dart';
import 'package:piposmart_pro/core/utils/auth_storage.dart';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/customer_provider.dart';
import 'package:piposmart_pro/providers/transaction_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:provider/provider.dart';

class _ResetOption {
  final String value;
  final String label;
  final String description;
  final String warning;
  const _ResetOption({
    required this.value,
    required this.label,
    required this.description,
    required this.warning,
  });
}

const _resetOptions = [
  _ResetOption(
    value: 'full',
    label: 'Reset Penuh',
    description:
        'Kembalikan outlet ke kondisi awal: transaksi, pelanggan, deposit, pegawai, dan data master default',
    warning:
        'Semua transaksi, pelanggan, pegawai, layanan, item, parfum, metode pembayaran, dan kategori pengeluaran akan dihapus. Data master akan dikembalikan ke default.',
  ),
  _ResetOption(
    value: 'transactions_only',
    label: 'Hanya Transaksi',
    description:
        'Hapus transaksi dan pengeluaran, profil pelanggan tetap disimpan',
    warning:
        'Semua transaksi outlet akan dihapus. Data pelanggan tetap disimpan.',
  ),
  _ResetOption(
    value: 'customers_only',
    label: 'Hanya Pelanggan',
    description: 'Hapus profil pelanggan, tetapi riwayat transaksi tetap ada',
    warning:
        'Semua profil pelanggan akan dihapus. Riwayat transaksi tetap ada.',
  ),
];

/// Dialog input kata sandi. Controller dimiliki dialog ini sendiri
/// agar tidak dibuang saat TextField masih ada di animasi penutupan.
class _PasswordConfirmDialog extends StatefulWidget {
  const _PasswordConfirmDialog();

  @override
  State<_PasswordConfirmDialog> createState() => _PasswordConfirmDialogState();
}

class _PasswordConfirmDialogState extends State<_PasswordConfirmDialog> {
  final _controller = TextEditingController();
  bool _visible = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Konfirmasi kata sandi',
        style: TextStyle(fontWeight: AppFont.w800, fontSize: 17),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Masukkan kata sandi akun owner untuk melanjutkan.',
            style: TextStyle(height: 1.4),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: !_visible,
            decoration: InputDecoration(
              labelText: 'Kata sandi owner',
              suffixIcon: IconButton(
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _visible = !_visible),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
          onPressed: () {
            final text = _controller.text;
            if (text.isEmpty) return;
            Navigator.pop(context, text);
          },
          child: const Text('Reset data'),
        ),
      ],
    );
  }
}

class ResetDataOutletScreen extends StatefulWidget {
  const ResetDataOutletScreen({super.key});

  @override
  State<ResetDataOutletScreen> createState() => _ResetDataOutletScreenState();
}

class _ResetDataOutletScreenState extends State<ResetDataOutletScreen> {
  String _selected = 'full';
  bool _submitting = false;

  _ResetOption get _option =>
      _resetOptions.firstWhere((o) => o.value == _selected);

  Future<void> _onContinue() async {
    final option = _option;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Yakin ingin mereset data?',
          style: TextStyle(fontWeight: AppFont.w800, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              option.label,
              style: const TextStyle(
                fontWeight: AppFont.w700,
                color: AppPalette.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(option.warning, style: const TextStyle(height: 1.4)),
            const SizedBox(height: 10),
            const Text(
              'Tindakan ini tidak dapat dibatalkan. Data yang dihapus hanya bisa dikembalikan dari riwayat reset oleh tim kami.',
              style: TextStyle(
                fontSize: 12,
                color: AppPalette.danger,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, lanjutkan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    final password = await _askPassword();
    if (password == null || !mounted) return;
    await _submit(password);
  }

  Future<String?> _askPassword() {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _PasswordConfirmDialog(),
    );
  }

  Future<void> _submit(String password) async {
    setState(() => _submitting = true);
    try {
      final response = await ApiClient.post(
        '/outlet/reset-data',
        body: {'reset_type': _selected, 'password': password},
        token: AuthStorage.token,
      );
      if (!mounted) return;

      if (response.statusCode == 404) {
        CustomToast.show(
          context,
          message:
              'Fitur reset data belum tersedia di server ini. Hubungi admin.',
          isError: true,
        );
        return;
      }

      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['status'] == true) {
        CustomToast.show(context, message: 'Data outlet berhasil direset.');
        context.read<AppProvider>().fetchOutletProfile();
        // Data di memori (pelanggan, deposit, transaksi) harus dimuat ulang
        // supaya tidak menampilkan data lama tanpa perlu restart aplikasi.
        final customers = context.read<CustomerProvider>();
        final transactions = context.read<TransactionProvider>();
        unawaited(
          Future.wait([
            customers.fetchCustomers(),
            transactions.fetchAllTransactions(),
          ]).catchError((_) => <void>[]),
        );
        Navigator.pop(context, true);
      } else {
        CustomToast.show(
          context,
          message: (body['message'] ?? 'Gagal mereset data outlet.').toString(),
          isError: true,
        );
      }
    } on FormatException {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Respons server tidak valid. Coba lagi nanti.',
          isError: true,
        );
      }
    } catch (_) {
      if (mounted) {
        CustomToast.show(
          context,
          message: 'Koneksi bermasalah. Coba lagi.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.black,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Reset Data Outlet',
          style: TextStyle(
            color: Colors.black,
            fontSize: 16,
            fontWeight: AppFont.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFD6D6)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: AppPalette.danger),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reset data hanya dapat dilakukan oleh Owner dan tidak bisa dibatalkan. Pastikan data sudah dicadangkan bila diperlukan.',
                    style: TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Jenis Reset',
            style: TextStyle(
              fontSize: 14,
              fontWeight: AppFont.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 10),
          ..._resetOptions.map((option) {
            final picked = _selected == option.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _submitting
                    ? null
                    : () => setState(() => _selected = option.value),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: picked
                          ? AppPalette.primary
                          : const Color(0xFFEEF0F4),
                      width: picked ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        picked
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: picked ? AppPalette.primary : AppPalette.muted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              option.label,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: AppFont.w700,
                                color: AppPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              option.description,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.muted,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _submitting ? null : _onContinue,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Lanjutkan',
                      style: TextStyle(fontWeight: AppFont.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
