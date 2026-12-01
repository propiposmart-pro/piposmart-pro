import 'widgets/auth_theme.dart';
import 'package:flutter/services.dart';
import 'package:piposmart_pro/shared/widgets/app_scaffold.dart';
import 'package:piposmart_pro/core/theme/app_font.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:piposmart_pro/providers/register_provider.dart';
import 'package:piposmart_pro/screens/auth/steps/step_outlet.dart';
import 'package:piposmart_pro/screens/auth/steps/step_password.dart';
import 'steps/step_email_verification.dart';
import 'steps/step_phone.dart';
import 'steps/step_account.dart';

class RegisterMasterScreen extends StatefulWidget {
  final Map<String, dynamic>? googleData;
  const RegisterMasterScreen({super.key, this.googleData});

  @override
  State<RegisterMasterScreen> createState() => _RegisterMasterScreenState();
}

class _RegisterMasterScreenState extends State<RegisterMasterScreen> {
  int _currentStep = 0;

  bool get _hasVerifiedGoogleEmail {
    final registration = context.read<RegisterProvider>();
    return registration.isGoogleLogin &&
        registration.googleEmailVerified &&
        (registration.googleRegistrationToken?.isNotEmpty ?? false);
  }

  void _nextPage() => _showStep(
    _currentStep == 0 && _hasVerifiedGoogleEmail ? 2 : _currentStep + 1,
  );

  void _prevPage() => _showStep(
    _currentStep == 2 && _hasVerifiedGoogleEmail ? 0 : _currentStep - 1,
  );

  void _showStep(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _currentStep = step);
  }

  int _maxStep(RegisterProvider regProv) => 4;

  int _mapDisplayStepToCurrentStep(RegisterProvider regProv, int targetStep) {
    return targetStep == 0 ? 0 : targetStep + 1;
  }

  void _jumpToStep(int targetStep) {
    final regProv = context.read<RegisterProvider>();
    final step = _mapDisplayStepToCurrentStep(regProv, targetStep);
    if (step >= _currentStep) return;
    _showStep(step);
  }

  @override
  Widget build(BuildContext context) {
    final screen = AppScaffold(
      backgroundColor: const Color(0xFF90142E),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          // Start at the top when the form changes, even from a long step.
          key: ValueKey(_currentStep),
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Image.asset(
                    'assets/asset_piposmartPro/logos/logo_piposmart_pro_splash.webp',
                    width: 160,
                    semanticLabel: 'Piposmart Pro',
                  ),
                  const SizedBox(height: 12),
                  _buildStepperHeader(),
                  const SizedBox(height: 20),
                  if (_currentStep > 1) _buildDynamicWelcomeText(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: _buildCurrentStep(),
              ),
            ),
          ],
        ),
      ),
    );
    return withAuthTheme(
      context,
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: screen,
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return StepPhone(onNext: _nextPage);
      case 1:
        return StepEmailVerification(onNext: _nextPage, onBack: _prevPage);
      case 2:
        return StepAccount(onNext: _nextPage, onBack: _prevPage);
      case 3:
        return StepOutlet(onNext: _nextPage, onBack: _prevPage);
      case 4:
        return StepPassword(onBack: _prevPage);
      default:
        return const SizedBox();
    }
  }

  Widget _buildStepperHeader() {
    final verifyActive = _currentStep < 2;
    final dataStepActive = _currentStep == 2 || _currentStep == 3;
    final securityActive = _currentStep == 4;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            _stepPill(1, 'Verifikasi', verifyActive, () => _jumpToStep(0)),
            _stepPill(2, 'Data Anda', dataStepActive, () => _jumpToStep(1)),
            _stepPill(3, 'Keamanan', securityActive, () => _jumpToStep(3)),
          ],
        ),
      ),
    );
  }

  Widget _stepPill(int step, String label, bool isActive, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 8,
                backgroundColor: isActive ? registrationRed : Colors.white,
                child: Text(
                  step.toString(),
                  style: TextStyle(
                    fontSize: 11,
                    color: isActive ? Colors.white : registrationRed,
                    fontWeight: AppFont.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFont.w700,
                  color: isActive ? const Color(0xFF2C3E50) : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDynamicWelcomeText() {
    final regProv = context.watch<RegisterProvider>();
    final lastStep = _maxStep(regProv);
    String title = '';
    String subtitle = '';
    switch (_currentStep) {
      case 0:
        title = 'Buat akun Piposmart Pro';
        subtitle = 'Verifikasi alamat email untuk memulai.';
        break;
      case 1:
        if (regProv.isSocialLogin) {
          title = 'Lengkapi Data Diri';
          subtitle = 'Gunakan data asli untuk memudahkan koordinasi.';
          break;
        }
        title = 'Selamat datang di Piposmart Pro!';
        subtitle = 'Terima kasih sudah mendownload aplikasi Piposmart Pro.';
        break;
      case 2:
        if (regProv.isSocialLogin) {
          title = 'Pendaftaran anda hampir selesai';
          subtitle = 'Mari isi data outlet anda dibawah ini';
          break;
        }
        title = 'Lengkapi Data Diri';
        subtitle = 'Gunakan data asli untuk memudahkan koordinasi.';
        break;
      case 3:
        if (lastStep == 3) {
          title = 'Tinggal satu step lagi';
          subtitle = 'Ayo selesaikan pendaftaran anda';
          break;
        }
        title = 'Pendaftaran anda hampir selesai';
        subtitle = 'Mari isi data outlet anda dibawah ini';
        break;
      case 4:
        title = 'Tinggal satu step lagi';
        subtitle = 'Ayo selesaikan pendaftaran anda';
        break;
    }

    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: AppFont.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ],
    );
  }
}
