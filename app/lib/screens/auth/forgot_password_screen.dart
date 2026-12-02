import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'widgets/auth_theme.dart';
import 'widgets/auth_hero_background.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:async';

import 'package:piposmart_pro/providers/auth_provider.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:piposmart_pro/shared/widgets/custom_textfield.dart';
import 'package:piposmart_pro/shared/widgets/custom_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String? initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  final _lookupController = TextEditingController();
  final _otpController = TextEditingController();
  final _otpFocusNode = FocusNode();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();

  int _currentStep = 0;
  String _lookupMethod = 'email';
  String? _otpChannel;
  String? _lookupToken;
  bool _canSendEmail = false;
  bool _canSendWA = false;
  String? _maskedEmail;
  String? _maskedPhone;
  String? _accountName;
  Timer? _timer;
  int _start = 30;
  bool _isResendLoading = false;
  bool _isPasswordVisible = false;
  bool _isConfirmVisible = false;
  bool _isSearchingAccount = false;
  late final AnimationController _searchAnimationController;

  @override
  void initState() {
    super.initState();
    _searchAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    final initialEmail = (widget.initialEmail ?? '').trim();
    if (initialEmail.isNotEmpty) {
      _lookupMethod = 'email';
      _lookupController.text = initialEmail;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _searchAnimationController.dispose();
    _pageController.dispose();
    _lookupController.dispose();
    _otpController.dispose();
    _otpFocusNode.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  void _setStep(int step) {
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
    setState(() => _currentStep = step);
  }

  void _startTimer() {
    _start = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0) {
        setState(() => timer.cancel());
      } else {
        setState(() => _start--);
      }
    });
  }

  Future<void> _lookupAccount() async {
    final value = _lookupController.text.trim();
    if (value.isEmpty) {
      CustomToast.show(
        context,
        message: _lookupMethod == 'email'
            ? 'Email wajib diisi'
            : 'Nomor HP wajib diisi',
        isError: true,
      );
      return;
    }

    setState(() => _isSearchingAccount = true);
    _searchAnimationController.repeat(reverse: true);
    final searchStartedAt = DateTime.now();

    final auth = context.read<AuthProvider>();
    Map<String, dynamic> res;
    try {
      res = await auth.forgotPasswordLookupAccount(
        method: _lookupMethod,
        value: value,
      );
    } finally {
      const minimumSearchAnimation = Duration(milliseconds: 1200);
      final elapsed = DateTime.now().difference(searchStartedAt);
      if (elapsed < minimumSearchAnimation) {
        await Future<void>.delayed(minimumSearchAnimation - elapsed);
      }
      _searchAnimationController.stop();
      if (mounted) setState(() => _isSearchingAccount = false);
    }
    if (!mounted) return;
    if (res['success'] != true) {
      CustomToast.show(
        context,
        message: res['message'] ?? 'Akun tidak ditemukan',
        isError: true,
      );
      return;
    }

    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
    setState(() {
      _accountName = data['name']?.toString();
      _lookupToken = data['lookup_token']?.toString();
      _maskedEmail = data['masked_email']?.toString();
      _maskedPhone = data['masked_phone']?.toString();
      _canSendEmail = data['can_send_email'] == true;
      _canSendWA = data['can_send_whatsapp'] == true;
      _otpChannel = _canSendEmail ? 'email' : (_canSendWA ? 'whatsapp' : null);
    });
    _setStep(1);
  }

  Future<void> _sendOtp({bool isResend = false}) async {
    if (_lookupToken == null || _otpChannel == null) {
      CustomToast.show(
        context,
        message: 'Akun belum siap diverifikasi',
        isError: true,
      );
      return;
    }

    if (isResend) {
      setState(() => _isResendLoading = true);
    }

    final auth = context.read<AuthProvider>();
    final res = await auth.forgotPasswordSendOtp(
      _lookupToken!,
      channel: _otpChannel!,
    );

    if (!mounted) return;
    if (isResend) {
      setState(() => _isResendLoading = false);
    }

    if (res['success'] == true) {
      CustomToast.show(
        context,
        message: _otpChannel == 'email'
            ? 'Kode OTP dikirim ke email'
            : 'Kode OTP dikirim ke WhatsApp',
      );
      _startTimer();
      _setStep(2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _otpFocusNode.requestFocus();
        }
      });
      return;
    }

    CustomToast.show(
      context,
      message: res['message'] ?? 'Gagal mengirim OTP',
      isError: true,
    );
  }

  Future<void> _verifyOtp() async {
    if (_lookupToken == null) {
      CustomToast.show(context, message: 'Akun tidak ditemukan', isError: true);
      return;
    }

    final otp = _otpController.text.trim();
    if (otp.length < 4) {
      CustomToast.show(context, message: 'Masukkan 4 digit OTP', isError: true);
      return;
    }

    final auth = context.read<AuthProvider>();
    final res = await auth.forgotPasswordVerifyOtp(_lookupToken!, otp);
    if (!mounted) return;
    if (res['success'] == true) {
      _setStep(3);
      return;
    }

    _otpController.clear();
    setState(() {});
    _otpFocusNode.requestFocus();
    CustomToast.show(
      context,
      message: res['message'] ?? 'OTP salah atau kedaluwarsa',
      isError: true,
    );
  }

  Future<void> _resetPassword() async {
    if (_lookupToken == null) {
      CustomToast.show(context, message: 'Akun tidak ditemukan', isError: true);
      return;
    }
    if (_passController.text.length < 6) {
      CustomToast.show(
        context,
        message: 'Password minimal 6 karakter',
        isError: true,
      );
      return;
    }
    if (_passController.text != _confirmPassController.text) {
      CustomToast.show(
        context,
        message: 'Konfirmasi password tidak cocok',
        isError: true,
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final res = await auth.forgotPasswordReset(
      lookupToken: _lookupToken!,
      otp: _otpController.text.trim(),
      newPassword: _passController.text,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      CustomToast.show(context, message: 'Password berhasil diubah');
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      return;
    }

    CustomToast.show(
      context,
      message: res['message'] ?? 'Gagal mereset password',
      isError: true,
    );
  }

  Future<void> _launchWhatsApp() async {
    final url = Uri.parse(
      'https://wa.me/6281170030030?text=Halo%20Admin%2C%20saya%20terkendala%20saat%20reset%20password%20Piposmart%20Pro.',
    );
    if (!await launchUrl(url, mode: LaunchMode.externalApplication) &&
        mounted) {
      CustomToast.show(
        context,
        message: 'Gagal membuka WhatsApp',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final screen = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: AppScaffold(
        backgroundColor: AppPalette.primary,
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(40),
                      ),
                    ),
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _stepLookup(auth),
                        _stepConfirm(auth),
                        _stepOtp(auth),
                        _stepReset(auth),
                      ],
                    ),
                  ),
                  if (_isSearchingAccount) _buildSearchOverlay(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return withAuthTheme(context, screen);
  }

  Widget _buildHeader() {
    String title = 'Lupa Kata Sandi?';
    if (_currentStep == 3) {
      title = 'RESET PASSWORD';
    }

    return CustomPaint(
      painter: const AuthHeroBackground(),
      child: Container(
        width: double.infinity,
        height: MediaQuery.of(context).padding.top + 124,
        padding: EdgeInsets.fromLTRB(
          18,
          MediaQuery.of(context).padding.top + 12,
          18,
          18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Kembali ke halaman masuk',
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.maybePop(context),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: AppFont.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildStepProgress(),
          ],
        ),
      ),
    );
  }

  /// Indikator 4 langkah pemulihan akun di header.
  Widget _buildStepProgress() {
    const totalSteps = 4;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: List.generate(totalSteps, (index) {
          final done = index <= _currentStep;
          return Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              margin: EdgeInsets.only(right: index == totalSteps - 1 ? 0 : 6),
              height: 4,
              decoration: BoxDecoration(
                color: done
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stepLookup(AuthProvider auth) {
    return _buildStepBase(
      content: [
        Row(
          children: [
            _buildLookupHero(),
            const SizedBox(width: 14),
            const Expanded(
              child: Text(
                'Cari akun Anda',
                style: TextStyle(
                  color: AppPalette.ink,
                  fontSize: 22,
                  fontWeight: AppFont.w900,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Pilih cara termudah untuk menerima kode pemulihan akun Piposmart Pro.',
          style: TextStyle(color: Color(0xFF64748B), fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F4F8),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildMethodChip(
                  'email',
                  'Email',
                  Icons.mail_outline_rounded,
                ),
              ),
              Expanded(
                child: _buildMethodChip(
                  'phone',
                  'WhatsApp',
                  Icons.chat_bubble_outline_rounded,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        CustomTextField(
          controller: _lookupController,
          labelText: _lookupMethod == 'email'
              ? 'Email akun'
              : 'No WhatsApp owner',
          hintText: _lookupMethod == 'email'
              ? 'Contoh: email@anda.com'
              : 'Contoh: 0812xxxx',
          prefixIcon: Icon(
            _lookupMethod == 'email'
                ? Icons.mail_outline_rounded
                : Icons.phone_iphone_rounded,
            color: AppPalette.primary,
            size: 20,
          ),
          keyboardType: _lookupMethod == 'email'
              ? TextInputType.emailAddress
              : TextInputType.number,
          inputFormatters: _lookupMethod == 'phone'
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ]
              : null,
          fillColor: const Color(0xFFF9F9F9),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 14,
              color: Color(0xFF8B98A8),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _lookupMethod == 'email'
                    ? 'Tautan reset akan dikirim ke alamat email ini.'
                    : 'Kode verifikasi akan dikirim ke WhatsApp ini.',
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPrimaryAction(
            onPressed: auth.isLoading || _isSearchingAccount
                ? null
                : _lookupAccount,
            label: 'Cari Akun Saya',
            icon: Icons.travel_explore_rounded,
          ),
          const SizedBox(height: 18),
          _buildLookupFooter(),
        ],
      ),
    );
  }

  /// Ikon kunci di atas judul untuk memperjelas konteks halaman.
  Widget _buildLookupHero() {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppPalette.primary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Icon(
        Icons.person_search_rounded,
        color: Colors.white,
        size: 26,
      ),
    );
  }

  Widget _stepConfirm(AuthProvider auth) {
    final canSendEmail = _canSendEmail;
    final canSendWA = _canSendWA;
    final name = (_accountName ?? '-').trim();
    final initial = name.isNotEmpty && name != '-'
        ? name.characters.first.toUpperCase()
        : '?';

    return _buildStepBase(
      content: [
        _buildStepInfo(
          'Apakah ini akun Anda?',
          'Pastikan data berikut sesuai sebelum kami mengirim kode OTP.',
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5EAF0)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppPalette.brandGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: AppFont.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: AppFont.w900,
                        color: Color(0xFF10192D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildAccountLine(
                      Icons.mail_outline_rounded,
                      _maskedEmail ?? '-',
                    ),
                    const SizedBox(height: 4),
                    _buildAccountLine(
                      Icons.phone_iphone_rounded,
                      _maskedPhone ?? '-',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'Kirim kode OTP lewat',
          style: TextStyle(
            fontSize: 14,
            fontWeight: AppFont.w800,
            color: Color(0xFF10192D),
          ),
        ),
        const SizedBox(height: 12),
        if (canSendEmail)
          _buildChannelTile(
            'email',
            'Email',
            _maskedEmail ?? '-',
            Icons.mail_outline_rounded,
          ),
        if (canSendWA) ...[
          if (canSendEmail) const SizedBox(height: 12),
          _buildChannelTile(
            'whatsapp',
            'WhatsApp',
            _maskedPhone ?? '-',
            Icons.chat_bubble_outline_rounded,
          ),
        ],
      ],
      bottom: _buildActionButtons(
        onNext: _sendOtp,
        onBack: () => _setStep(0),
        isLoading: auth.isLoading,
        nextLabel: 'KIRIM OTP',
      ),
    );
  }

  Widget _buildAccountLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFF8B98A8)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF50627A),
              fontWeight: AppFont.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChannelTile(
    String value,
    String title,
    String subtitle,
    IconData icon,
  ) {
    final active = _otpChannel == value;
    return Semantics(
      button: true,
      selected: active,
      label: 'Kirim OTP lewat $title',
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _otpChannel = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: active ? AppPalette.primary : const Color(0xFFE5EAF0),
                width: active ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: active
                        ? AppPalette.primarySoft
                        : const Color(0xFFF5F7FA),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: active
                        ? AppPalette.primary
                        : const Color(0xFF50627A),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: AppFont.w800,
                          color: Color(0xFF10192D),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8B98A8),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? AppPalette.primary : Colors.transparent,
                    border: Border.all(
                      color: active
                          ? AppPalette.primary
                          : const Color(0xFFCBD5E1),
                      width: 2,
                    ),
                  ),
                  child: active
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepOtp(AuthProvider auth) {
    final isEmail = _otpChannel == 'email';
    final destination = (isEmail ? _maskedEmail : _maskedPhone) ?? '-';
    final canResend = _start == 0;

    return _buildStepBase(
      content: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppPalette.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isEmail ? Icons.mark_email_read_outlined : Icons.sms_outlined,
              size: 32,
              color: AppPalette.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Masukkan kode OTP',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 22,
            fontWeight: AppFont.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Kode 4 digit sudah kami kirim ke',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            destination,
            style: const TextStyle(
              color: Color(0xFF10192D),
              fontSize: 14,
              fontWeight: AppFont.w800,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            onPressed: () => _setStep(1),
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Ubah tujuan',
              style: TextStyle(fontSize: 12, fontWeight: AppFont.w700),
            ),
          ),
        ),
        const SizedBox(height: 26),
        GestureDetector(
          onTap: () => _otpFocusNode.requestFocus(),
          child: Column(
            children: [
              SizedBox(
                height: 0,
                width: 0,
                child: TextField(
                  controller: _otpController,
                  focusNode: _otpFocusNode,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  maxLength: 4,
                  enableSuggestions: false,
                  autocorrect: false,
                  showCursor: false,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    isCollapsed: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(4, (index) => _buildOtpBox(index)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: _isResendLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: AppCircularLoader(strokeWidth: 2),
                )
              : canResend
              ? TextButton(
                  onPressed: () => _sendOtp(isResend: true),
                  child: const Text(
                    'Kirim ulang kode',
                    style: TextStyle(
                      color: AppPalette.primary,
                      fontWeight: AppFont.w800,
                      fontSize: 13,
                    ),
                  ),
                )
              : Text(
                  'Kirim ulang dalam 0:${_start.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: Color(0xFF8B98A8),
                    fontWeight: AppFont.w600,
                    fontSize: 13,
                  ),
                ),
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'Tidak ada di kotak masuk? Cek folder spam atau promosi.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF8B98A8),
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),
      ],
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildChatAdmin(),
          const SizedBox(height: 18),
          _buildActionButtons(
            onNext: _verifyOtp,
            onBack: () => _setStep(1),
            isLoading: auth.isLoading,
            nextLabel: 'VERIFIKASI',
          ),
        ],
      ),
    );
  }

  Widget _stepReset(AuthProvider auth) {
    final passOk = _passController.text.length >= 6;
    final alnumOk = RegExp(
      r'^(?=.*[a-zA-Z])(?=.*\d)',
    ).hasMatch(_passController.text);
    final matchOk =
        _confirmPassController.text.isNotEmpty &&
        _confirmPassController.text == _passController.text;

    return _buildStepBase(
      content: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppPalette.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.password_rounded,
              size: 32,
              color: AppPalette.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Buat password baru',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppPalette.ink,
            fontSize: 22,
            fontWeight: AppFont.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Gunakan password yang kuat dan belum pernah dipakai sebelumnya.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF64748B), fontSize: 13, height: 1.5),
        ),
        if (_accountName != null) ...[
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFE5EAF0)),
              ),
              child: Text(
                _accountName!,
                style: const TextStyle(
                  color: Color(0xFF10192D),
                  fontSize: 13,
                  fontWeight: AppFont.w800,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 26),
        CustomTextField(
          controller: _passController,
          labelText: 'Password Baru',
          hintText: 'Buat password baru',
          prefixIcon: const Icon(
            Icons.lock_outline_rounded,
            color: AppPalette.primary,
            size: 20,
          ),
          isPassword: true,
          isPasswordVisible: _isPasswordVisible,
          onTogglePassword: () =>
              setState(() => _isPasswordVisible = !_isPasswordVisible),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          controller: _confirmPassController,
          labelText: 'Konfirmasi Password',
          hintText: 'Ulangi password baru',
          prefixIcon: const Icon(
            Icons.verified_user_outlined,
            color: AppPalette.primary,
            size: 20,
          ),
          isPassword: true,
          isPasswordVisible: _isConfirmVisible,
          onTogglePassword: () =>
              setState(() => _isConfirmVisible = !_isConfirmVisible),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAF0)),
          ),
          child: Column(
            children: [
              _buildValidationRow('Minimal 6 karakter', passOk),
              const SizedBox(height: 10),
              _buildValidationRow('Kombinasi huruf dan angka', alnumOk),
              const SizedBox(height: 10),
              _buildValidationRow('Konfirmasi password cocok', matchOk),
            ],
          ),
        ),
      ],
      bottom: _buildActionButtons(
        onNext: _resetPassword,
        onBack: () => _setStep(2),
        isLoading: auth.isLoading,
        nextLabel: 'RESET PASSWORD',
      ),
    );
  }

  Widget _buildStepBase({
    required List<Widget> content,
    required Widget bottom,
  }) {
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                sliver: SliverList(delegate: SliverChildListDelegate(content)),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            MediaQuery.of(context).padding.bottom + 16,
          ),
          child: bottom,
        ),
      ],
    );
  }

  Widget _buildStepInfo(String title, String sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 22,
            fontWeight: AppFont.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          sub,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildMethodChip(String value, String label, IconData icon) {
    final active = _lookupMethod == value;
    return Semantics(
      button: true,
      selected: active,
      label: 'Cari akun lewat $label',
      child: Material(
        color: active ? AppPalette.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _lookupMethod = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: AppPalette.primary.withValues(alpha: .28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: active ? Colors.white : const Color(0xFF50627A),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: active ? Colors.white : const Color(0xFF50627A),
                    fontWeight: AppFont.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryAction({
    required VoidCallback? onPressed,
    required String label,
    required IconData icon,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        height: 50,
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 18),
          label: Text(
            label,
            style: const TextStyle(fontWeight: AppFont.w800, fontSize: 15),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppPalette.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppPalette.primary.withValues(alpha: 0.45),
            elevation: 4,
            shadowColor: AppPalette.primary.withValues(alpha: 0.35),
            shape: const StadiumBorder(),
          ),
        ),
      ),
    );
  }

  Widget _buildLookupFooter() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppPalette.primaryPale,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppPalette.primaryBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  size: 18,
                  color: AppPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Butuh bantuan?',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: AppFont.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: _launchWhatsApp,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Hubungi CS',
                  style: TextStyle(fontSize: 12, fontWeight: AppFont.w800),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          style: TextButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Ingat kata sandi? Masuk',
            style: TextStyle(fontSize: 12, fontWeight: AppFont.w800),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xFF132238).withValues(alpha: 0.26),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 142,
                height: 142,
                child: AnimatedBuilder(
                  animation: _searchAnimationController,
                  builder: (context, child) {
                    final progress = Curves.easeOut.transform(
                      _searchAnimationController.value,
                    );
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        _buildRadarRing(104 + (progress * 30), 1 - progress),
                        _buildRadarRing(
                          74 + (progress * 18),
                          .6 - (progress * .25),
                        ),
                        _buildRadarRing(48 + (progress * 10), .38),
                        Positioned(
                          top: 28 + (progress * 5),
                          right: 27 - (progress * 4),
                          child: _buildRadarDot(1 - (progress * .45)),
                        ),
                        Positioned(
                          bottom: 35 - (progress * 5),
                          left: 28 + (progress * 4),
                          child: _buildRadarDot(.5 + (progress * .5)),
                        ),
                        Transform.scale(
                          scale: 1 + (progress * .06),
                          child: Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 12,
                                  offset: Offset(0, 5),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.travel_explore_rounded,
                              color: AppPalette.primary,
                              size: 29,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mencari akun Anda',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: AppFont.w800,
                  fontSize: 17,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Mohon tunggu sebentar…',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFFFE8EE), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRadarRing(double size, double opacity) {
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildRadarDot(double opacity) {
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: Color(0xFFFFE8EE),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _buildOtpBox(int index) {
    final otpValue = _otpController.text;
    final digit = index < otpValue.length ? otpValue[index] : '';
    final isFocused = _otpFocusNode.hasFocus;
    final isActive = isFocused && otpValue.length == index;
    final hasValue = digit.isNotEmpty;
    final lineColor = isActive || hasValue
        ? AppPalette.primary
        : const Color(0xFFD5DCE5);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 60,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: lineColor, width: isActive ? 2.5 : 1.5),
        ),
      ),
      child: digit.isNotEmpty
          ? Text(
              digit,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: AppFont.w900,
                color: AppPalette.ink,
              ),
            )
          : isActive
          ? Container(width: 2, height: 26, color: AppPalette.primary)
          : null,
    );
  }

  Widget _buildActionButtons({
    required VoidCallback onNext,
    VoidCallback? onBack,
    bool isLoading = false,
    required String nextLabel,
  }) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: isLoading
                  ? null
                  : (onBack ?? () => Navigator.pop(context)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey.shade300,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'KEMBALI',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: AppFont.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: AnimatedScale(
            scale: isLoading ? 0.96 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: isLoading ? null : onNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.primary,
                  disabledBackgroundColor: AppPalette.primary.withValues(
                    alpha: 0.85,
                  ),
                  elevation: isLoading ? 0 : 3,
                  shadowColor: AppPalette.primary.withValues(alpha: 0.35),
                  shape: const StadiumBorder(),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child),
                  ),
                  child: isLoading
                      ? const SizedBox(
                          key: ValueKey('loader'),
                          height: 20,
                          width: 20,
                          child: AppCircularLoader(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          nextLabel,
                          key: const ValueKey('label'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: AppFont.w700,
                            fontSize: 11,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatAdmin() {
    return Column(
      children: [
        const Text(
          'Tidak menerima kode OTP?',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF2C3E50),
            fontWeight: AppFont.w600,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _launchWhatsApp,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/icons/wa_icon_kecil.webp', width: 22),
              const SizedBox(width: 8),
              const Text(
                'Chat Disini',
                style: TextStyle(
                  color: Color(0xFF2ECC71),
                  fontWeight: AppFont.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildValidationRow(String text, bool isValid) {
    const okColor = Color(0xFF15B86A);
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isValid ? okColor : Colors.white,
            border: Border.all(
              color: isValid ? okColor : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
          ),
          child: isValid
              ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: isValid
                  ? const Color(0xFF10192D)
                  : const Color(0xFF8B98A8),
              fontWeight: isValid ? AppFont.w700 : AppFont.w600,
            ),
          ),
        ),
      ],
    );
  }
}
