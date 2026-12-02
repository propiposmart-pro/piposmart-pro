import 'package:piposmart_pro/core/theme/app_palette.dart';
import 'widgets/auth_theme.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
// lib/screens/auth/login_screen.dart

import 'package:piposmart_pro/core/theme/app_font.dart';
import 'dart:io';
import 'package:piposmart_pro/providers/app_provider.dart';
import 'package:piposmart_pro/providers/register_provider.dart';
import 'package:piposmart_pro/screens/auth/forgot_password_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'widgets/auth_hero_background.dart';
import 'package:piposmart_pro/shared/widgets/app_shimmer.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../shared/widgets/custom_toast.dart';
import '../../shared/widgets/app_version_text.dart';
import '../../shared/widgets/app_asset_image.dart';
import '../../shared/widgets/app_brand_logo.dart';

/// Aktif hanya di build internal: `flutter build ... --dart-define=IMPERSONATION=true`.
/// Default false → tombol impersonation TIDAK ADA di build store.
const bool kImpersonationEnabled = bool.fromEnvironment('IMPERSONATION');

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storage = const FlutterSecureStorage();

  bool _rememberMe = false;
  bool _isPasswordVisible = false;

  bool get _supportsAppleSignIn =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail ?? '';
    _loadRememberMeStatus();
  }

  Future<void> _loadRememberMeStatus() async {
    // Baca status dari storage
    final rememberMeStr = await _storage.read(key: 'remember_me');
    final savedEmail = await _storage.read(key: 'saved_email');

    if (!mounted) return;
    if (rememberMeStr == 'true') {
      setState(() {
        _rememberMe = true;
        if (widget.initialEmail == null &&
            _emailController.text.isEmpty &&
            savedEmail != null) {
          _emailController.text = savedEmail;
        }
      });
    }
  }

  void _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      CustomToast.show(
        context,
        message: "Email dan Password wajib diisi",
        isError: true,
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final appProv = context.read<AppProvider>();

    // --- LOGIKA REMEMBER ME ---
    if (_rememberMe) {
      // Simpan flag dan email jika dicentang
      await _storage.write(key: 'remember_me', value: 'true');
      await _storage.write(key: 'saved_email', value: email);
    } else {
      // Hapus jika tidak dicentang agar saat logout data bersih
      await _storage.write(key: 'remember_me', value: 'false');
      await _storage.delete(key: 'saved_email');
    }

    final result = await auth.login(email, password, rememberMe: _rememberMe);

    if (result['success']) {
      if (result['has_outlet'] == true) {
        // Jangan tunggu data beranda: navigasi langsung, data dimuat di background.
        appProv.fetchAppData(force: true).then((_) {
          final String? outletId = appProv.outlet?.id.toString();
          if (outletId != null) appProv.initRealtime(outletId);
        });
      }

      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
        CustomToast.show(context, message: "Selamat Datang Kembali!");
      }
    } else {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: result['message'] ?? 'Login Gagal',
        isError: true,
      );
    }
  }

  // Dialog impersonation (build internal): masukkan email user + secret,
  // lalu masuk sebagai user itu. Hanya muncul bila kImpersonationEnabled.
  void _handleImpersonate() async {
    final emailCtrl = TextEditingController();
    final secretCtrl = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Impersonate User (Internal)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email user'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: secretCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Secret'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Masuk'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;

    final auth = context.read<AuthProvider>();
    final appProv = context.read<AppProvider>();
    final result = await auth.impersonate(emailCtrl.text, secretCtrl.text);
    if (!mounted) return;
    if (result['success'] == true) {
      if (result['has_outlet'] == true) {
        await appProv.fetchAppData(force: true);
        if (!mounted) return;
        final String? outletId = appProv.outlet?.id.toString();
        if (outletId != null) appProv.initRealtime(outletId);
      }
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
      CustomToast.show(context, message: "Masuk sebagai ${emailCtrl.text}");
    } else {
      CustomToast.show(
        context,
        message: result['message'] ?? 'Impersonation gagal',
        isError: true,
      );
    }
  }

  void _handleGoogleLogin() async {
    final auth = context.read<AuthProvider>();
    final regProv = context.read<RegisterProvider>();
    final appProv = context.read<AppProvider>();

    // Simpan status remember me untuk sesi Google juga
    if (_rememberMe) {
      await _storage.write(key: 'remember_me', value: 'true');
    } else {
      await _storage.write(key: 'remember_me', value: 'false');
    }

    final result = await auth.signInWithGoogle(rememberMe: _rememberMe);

    if (result['success']) {
      if (result['is_registered'] == false) {
        if (!mounted) return;
        regProv.reset();
        regProv.initGoogleData(result['google_data']);
        Navigator.pushNamed(context, '/register');
      } else {
        if (result['has_outlet'] == true) {
          await appProv.fetchAppData(force: true);
          if (!mounted) return;
          final String? outletId = appProv.outlet?.id.toString();
          if (outletId != null) appProv.initRealtime(outletId);
        }

        if (mounted) {
          if (result['has_outlet'] == true) {
            Navigator.pushReplacementNamed(context, '/home');
          } else {
            Navigator.pushReplacementNamed(
              context,
              Platform.isIOS ? '/home' : '/setup-outlet',
            );
          }
          CustomToast.show(context, message: "Login Google Berhasil");
        }
      }
    } else if (result['message'] != 'Proses masuk dibatalkan') {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: result['message'] ?? 'Google Login Gagal',
        isError: true,
      );
    }
  }

  void _handleAppleLogin() async {
    final auth = context.read<AuthProvider>();
    final regProv = context.read<RegisterProvider>();
    final appProv = context.read<AppProvider>();

    await _storage.write(key: 'remember_me', value: _rememberMe.toString());

    final result = await auth.signInWithApple(rememberMe: _rememberMe);
    if (result['success']) {
      if (result['is_registered'] == false) {
        if (!mounted) return;
        regProv.initAppleData(result['apple_data']);
        Navigator.pushNamed(context, '/register');
        CustomToast.show(context, message: "Silakan lengkapi pendaftaran Anda");
      } else {
        if (result['has_outlet'] == true) {
          await appProv.fetchAppData(force: true);
          if (!mounted) return;
          final String? outletId = appProv.outlet?.id.toString();
          if (outletId != null) appProv.initRealtime(outletId);
        }

        if (mounted) {
          if (result['has_outlet'] == true) {
            Navigator.pushReplacementNamed(context, '/home');
          } else {
            Navigator.pushReplacementNamed(
              context,
              Platform.isIOS ? '/home' : '/setup-outlet',
            );
          }
          CustomToast.show(context, message: "Login Apple Berhasil");
        }
      }
    } else if (result['message'] != 'Proses masuk dibatalkan') {
      if (!mounted) return;
      CustomToast.show(
        context,
        message: result['message'] ?? 'Apple Login Gagal',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    final screen = AppScaffold(
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: Colors.white,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CustomPaint(
                        painter: const AuthHeroBackground(),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                24,
                                MediaQuery.paddingOf(context).top +
                                    (viewport.maxHeight * .075)
                                        .clamp(20.0, 64.0)
                                        .toDouble(),
                                24,
                                (viewport.maxHeight * .09)
                                    .clamp(28.0, 76.0)
                                    .toDouble(),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: const AppBrandLogo(
                                      width: 190,
                                      height: 62,
                                      alignment: Alignment.centerLeft,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'Hallo Juragan!',
                                    style: TextStyle(
                                      fontSize: 30,
                                      height: 1.1,
                                      fontWeight: AppFont.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Selamat Datang kembali Ke Piposmart Pro',
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: Color(0xFFFFEBEF),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  24,
                                  24,
                                  24,
                                  MediaQuery.paddingOf(context).bottom + 16,
                                ),
                                child: AutofillGroup(
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const Text(
                                        'Masuk ke akun',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: AppFont.w800,
                                          color: Color(0xFF10192D),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _loginField(),
                                      const SizedBox(height: 12),
                                      _loginField(password: true),
                                      const SizedBox(height: 4),
                                      _buildOptionsRow(),
                                      const SizedBox(height: 8),
                                      _buildActionButtons(auth),
                                      const SizedBox(height: 16),
                                      _buildRegisterLink(),
                                      const SizedBox(height: 12),
                                      const Center(
                                        child: AppVersionText(
                                          style: TextStyle(
                                            color: Color(0xFF52647C),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return withAuthTheme(context, screen);
  }

  Widget _loginField({bool password = false}) => TextField(
    controller: password ? _passwordController : _emailController,
    keyboardType: password
        ? TextInputType.visiblePassword
        : TextInputType.emailAddress,
    textInputAction: password ? TextInputAction.done : TextInputAction.next,
    obscureText: password && !_isPasswordVisible,
    autocorrect: false,
    enableSuggestions: !password,
    autofillHints: password
        ? const [AutofillHints.password]
        : const [AutofillHints.email],
    decoration: InputDecoration(
      labelText: password ? 'Kata sandi' : 'Email',
      prefixIcon: Icon(
        password ? Icons.lock_outline : Icons.mail_outline,
        size: 19,
      ),
      prefixIconColor: const Color(0xFF52647C),
      labelStyle: const TextStyle(color: Color(0xFF52647C)),
      filled: true,
      fillColor: const Color(0xFFF5F7FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFDBE2EA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppPalette.primary, width: 2),
      ),
      suffixIcon: password
          ? IconButton(
              tooltip: _isPasswordVisible
                  ? 'Sembunyikan kata sandi'
                  : 'Tampilkan kata sandi',
              onPressed: () =>
                  setState(() => _isPasswordVisible = !_isPasswordVisible),
              icon: Icon(
                _isPasswordVisible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            )
          : null,
    ),
  );

  Widget _buildOptionsRow() => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 24,
            width: 24,
            child: Checkbox(
              value: _rememberMe,
              activeColor: AppPalette.primary,
              onChanged: (v) => setState(() => _rememberMe = v!),
            ),
          ),
          const SizedBox(width: 8),
          const Text('Ingat saya', style: TextStyle(fontSize: 12)),
        ],
      ),
      TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ForgotPasswordScreen(
              initialEmail: _emailController.text.trim(),
            ),
          ),
        ),
        child: const Text(
          'Lupa kata sandi?',
          style: TextStyle(
            color: AppPalette.primary,
            fontSize: 12,
            fontWeight: AppFont.w700,
          ),
        ),
      ),
    ],
  );

  Widget _buildActionButtons(AuthProvider auth) => Column(
    children: [
      ElevatedButton(
        onPressed: auth.isLoading ? null : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.primary,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          elevation: 0,
        ),
        child: auth.isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: AppCircularLoader(color: Colors.white, strokeWidth: 2),
              )
            : const Text(
                'Masuk',
                style: TextStyle(color: Colors.white, fontWeight: AppFont.w700),
              ),
      ),
      if (kImpersonationEnabled) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: auth.isLoading ? null : _handleImpersonate,
          icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
          label: const Text('Impersonate User (Internal)'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            foregroundColor: AppPalette.primary,
            side: BorderSide(color: AppPalette.primary.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
          ),
        ),
      ],
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text('Atau', style: TextStyle(color: Colors.grey, fontSize: 12)),
      ),
      OutlinedButton(
        onPressed: auth.isLoading ? null : _handleGoogleLogin,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFE5EAF0)),
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppAssetImage('assets/images/google_logo.webp', height: 20),
            const SizedBox(width: 10),
            const Text(
              'Masuk dengan Google',
              style: TextStyle(color: Colors.black, fontWeight: AppFont.w400),
            ),
          ],
        ),
      ),
      if (_supportsAppleSignIn) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: auth.isLoading ? null : _handleAppleLogin,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.black,
            side: BorderSide.none,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
            elevation: 0,
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.apple, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Text(
                'Masuk dengan Apple',
                style: TextStyle(color: Colors.white, fontWeight: AppFont.w600),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _buildRegisterLink() => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const Text(
        "Belum punya akun? ",
        style: TextStyle(fontSize: 12, color: Colors.black87),
      ),
      GestureDetector(
        onTap: () {
          final registration = context.read<RegisterProvider>();
          if (registration.isSocialLogin) registration.reset();
          Navigator.pushNamed(context, '/register');
        },
        child: const Text(
          "Daftar sekarang",
          style: TextStyle(
            fontSize: 12,
            color: AppPalette.primary,
            fontWeight: AppFont.w700,
          ),
        ),
      ),
    ],
  );
}
