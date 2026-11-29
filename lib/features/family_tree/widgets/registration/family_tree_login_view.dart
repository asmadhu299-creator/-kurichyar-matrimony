import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'package:kurichiyar_matrimony/features/family_tree/family_tree_auth_service.dart';
import '../login/family_tree_login_header.dart';
import '../login/family_tree_login_mode_toggle.dart';
import '../login/family_tree_email_otp_form.dart';
import '../login/family_tree_email_password_form.dart';
import '../login/family_tree_login_switch_register.dart';
import '../../controllers/family_tree_login_controller.dart';

/// Family Tree Login View supporting Email OTP & Password login
class FamilyTreeLoginView extends StatefulWidget {
  final VoidCallback onSwitchToRegister;
  const FamilyTreeLoginView({super.key, required this.onSwitchToRegister});

  @override
  State<FamilyTreeLoginView> createState() => _FamilyTreeLoginViewState();
}

class _FamilyTreeLoginViewState extends State<FamilyTreeLoginView> {
  final _formKey = GlobalKey<FormState>();
  late final FamilyTreeLoginController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = FamilyTreeLoginController(
      context: context,
      onSwitchToRegister: widget.onSwitchToRegister,
      rebuild: () => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FamilyTreeLoginHeader(),
            const SizedBox(height: 16),
            FamilyTreeLoginModeToggle(
              selectedTab: _ctrl.selectedTab,
              onTabChanged: (i) => setState(() {
                _ctrl.selectedTab = i;
                _ctrl.isOtpSent = false;
              }),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: RegistrationTheme.cardRadius,
                border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
                boxShadow: RegistrationTheme.floatingCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_ctrl.selectedTab == 0)
                    FamilyTreeEmailOtpForm(
                      emailController: _ctrl.emailController,
                      otpController: _ctrl.otpController,
                      isSendingOtp: _ctrl.isSendingOtp,
                      isOtpSent: _ctrl.isOtpSent,
                      isLoading: _ctrl.isLoading,
                      onSendOtp: _ctrl.sendEmailOtp,
                      onVerifyOtp: _ctrl.verifyEmailOtp,
                      onChangeEmail: () =>
                          setState(() => _ctrl.isOtpSent = false),
                    )
                  else
                    FamilyTreeEmailPasswordForm(
                      emailController: _ctrl.emailController,
                      passwordController: _ctrl.passwordController,
                      obscurePassword: _ctrl.obscurePassword,
                      isLoading: _ctrl.isLoading,
                      onToggleObscure: () => setState(
                          () => _ctrl.obscurePassword = !_ctrl.obscurePassword),
                      onLogin: () => _ctrl.loginWithPassword(_formKey),
                    ),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('അല്ലെങ്കിൽ (OR)',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600)),
                    ),
                    Expanded(child: Divider(color: Colors.grey.shade300)),
                  ]),
                  const SizedBox(height: 14),
                  GoogleSignInButton(
                    label: 'Google വഴി പ്രവേശിക്കുക',
                    onPressed: () =>
                        FamilyTreeAuthService.handleContinueWithGoogle(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FamilyTreeLoginSwitchRegister(
                onSwitchToRegister: widget.onSwitchToRegister),
          ],
        ),
      ),
    );
  }
}
