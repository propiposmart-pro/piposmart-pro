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

part 'forgot_password_part.dart';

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

  /// Indikator 4 langkah pemulihan akun di header.

  /// Ikon kunci di atas judul untuk memperjelas konteks halaman.
}
