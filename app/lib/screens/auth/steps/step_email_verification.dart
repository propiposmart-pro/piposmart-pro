import 'dart:async';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:convert';

import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/api_client.dart';
import '../../../providers/register_provider.dart';

class StepEmailVerification extends StatefulWidget {
  const StepEmailVerification({
    super.key,
    required this.onNext,
    required this.onBack,
  });
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  State<StepEmailVerification> createState() => _StepEmailVerificationState();
}

class _StepEmailVerificationState extends State<StepEmailVerification> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Timer? _timer;
  String? _sentTo;
  String _sentVia = 'email';
  String? _error;
  int _remaining = 0;
  bool _busy = false;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  /// Kirim kode lewat WA. Kalau belum ada nomor WA yang terverifikasi,
  /// minta nomornya dulu, lalu verifikasi lewat endpoint yang sama dengan langkah WA.
  Future<void> _sendViaWhatsApp() async {
    final provider = context.read<RegisterProvider>();
    if (provider.phoneVerificationToken == null) {
      final number = await _askWhatsAppNumber();
      if (number == null || !mounted) return;
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        final res = await ApiClient.post(
          '/auth/register/send-otp',
          body: {'usr_nohp': number},
        );
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final token = data['data']?['verification_token'];
        if (!mounted) return;
        if (res.statusCode != 200 || token is! String || token.isEmpty) {
          setState(() {
            _busy = false;
            _error =
                data['message']?.toString() ??
                'Nomor WhatsApp belum aktif atau tidak valid.';
          });
          return;
        }
        provider.phoneVerificationToken = token;
        setState(() => _busy = false);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'Gagal memeriksa nomor WhatsApp. Coba lagi.';
        });
        return;
      }
    }
    await _submit(verify: false, channel: 'whatsapp');
  }

  Future<String?> _askWhatsAppNumber() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nomor WhatsApp'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: 'Contoh: 081234567890'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppPalette.primary),
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(ctx, value);
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _submit({required bool verify, String channel = 'email'}) async {
    if (_busy) return;
    final provider = context.read<RegisterProvider>();
    final email = _sentTo ?? provider.emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Masukkan alamat email yang valid.');
      return;
    }
    if (verify && _code.text.length != 4) {
      setState(() => _error = 'Masukkan 4 digit kode verifikasi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await ApiClient.post(
        verify
            ? '/auth/register/verify-email-otp'
            : '/auth/register/send-email-otp',
        body: verify
            ? {'email': email, 'otp_code': _code.text}
            : {
                'email': email,
                'channel': channel,
                if (channel == 'whatsapp')
                  'phone_verification_token': provider.phoneVerificationToken,
              },
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(
          () =>
              _error = data['message']?.toString() ?? 'Verifikasi email gagal.',
        );
        return;
      }
      if (verify) {
        final token = data['verification_token'];
        if (token is! String || token.isEmpty) {
          setState(() => _error = 'Sesi verifikasi belum tersedia. Coba lagi.');
          return;
        }
        provider.emailController.text = email;
        provider.setOtpVerificationToken(token);
        widget.onNext();
      } else {
        provider.setOtpVerificationToken(null);
        _code.clear();
        _timer?.cancel();
        setState(() {
          _sentTo = email;
          _sentVia = channel;
          _remaining = 30;
        });
        _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() => _remaining--);
          if (_remaining == 0) timer.cancel();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Tidak dapat terhubung. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RegisterProvider>();
    final sentTo = _sentTo;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: AppPalette.primarySoft,
                  child: Icon(
                    Icons.mark_email_read_outlined,
                    color: AppPalette.primary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                sentTo == null ? 'Verifikasi email' : 'Periksa email Anda',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: AppFont.w800),
              ),
              const SizedBox(height: 8),
              Text(
                sentTo == null
                    ? 'Masukkan alamat email untuk menerima kode verifikasi.'
                    : _sentVia == 'whatsapp'
                    ? 'Masukkan 4 digit kode yang dikirim ke WhatsApp Anda.'
                    : 'Masukkan 4 digit kode yang dikirim ke $sentTo. Periksa folder spam jika kode belum terlihat.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF52647C), height: 1.4),
              ),
              const SizedBox(height: 20),
              if (sentTo == null)
                TextField(
                  controller: provider.emailController,
                  readOnly:
                      provider.isSocialLogin &&
                      provider.emailController.text.isNotEmpty,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Alamat email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  onSubmitted: (_) => _submit(verify: false),
                )
              else
                _buildCodeInput(),
              if (_error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    message,
                    style: const TextStyle(color: AppPalette.primary),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _busy ? null : () => _submit(verify: sentTo != null),
                child: Text(
                  _busy
                      ? 'Mohon tunggu…'
                      : sentTo == null
                      ? 'Kirim kode'
                      : 'Verifikasi kode',
                ),
              ),
              if (sentTo != null) ...[
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.primary,
                  ),
                  onPressed: _busy || _remaining > 0
                      ? null
                      : () => _submit(verify: false),
                  child: Text(
                    _remaining > 0
                        ? 'Kirim ulang dalam $_remaining detik'
                        : 'Kirim ulang kode',
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.primary,
                  ),
                  icon: Image.asset(
                    'assets/icons/wa_icon_kecil.webp',
                    width: 18,
                    height: 18,
                  ),
                  onPressed: _busy || _remaining > 0 ? null : _sendViaWhatsApp,
                  label: const Text('Kirim kode lewat WhatsApp'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.primary,
                  ),
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _timer?.cancel();
                          _sentTo = null;
                          _error = null;
                        }),
                  child: const Text('Kembali ke email'),
                ),
              ] else
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppPalette.primary,
                  ),
                  onPressed: _busy ? null : widget.onBack,
                  child: const Text('Kembali'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCodeInput() => Stack(
    children: [
      ExcludeSemantics(
        child: ListenableBuilder(
          listenable: Listenable.merge([_code, _codeFocus]),
          builder: (context, _) {
            final code = _code.text;
            final active = _code.selection.extentOffset.clamp(0, 3);
            return Row(
              children: List.generate(4, (index) {
                final focused = _codeFocus.hasFocus && index == active;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index == 3 ? 0 : 6),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: focused
                            ? AppPalette.primarySoft
                            : const Color(0xFFF5F7FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: focused
                              ? AppPalette.primary
                              : const Color(0xFFDBE2EA),
                          width: focused ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        index < code.length ? code[index] : '',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: AppFont.w700,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
      Positioned.fill(
        child: Semantics(
          label: 'Kode verifikasi 4 digit',
          child: TextField(
            controller: _code,
            focusNode: _codeFocus,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            style: const TextStyle(color: Colors.transparent),
            showCursor: false,
            decoration: const InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: false,
            ),
            onSubmitted: (_) => _submit(verify: true),
          ),
        ),
      ),
    ],
  );
}
