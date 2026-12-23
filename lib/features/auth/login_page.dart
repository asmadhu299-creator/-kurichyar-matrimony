import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../family_tree/family_tree_auth_service.dart';
import '../registration/registration_type_selection_screen.dart';
import 'services/login_auth_actions.dart';
import 'services/login_otp_helper.dart';
import 'services/login_routing_helper.dart';
import 'widgets/login_email_otp_form.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailOtpCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _isLoading = false, _sendingOtp = false, _otpSent = false;

  @override
  void dispose() {
    _emailOtpCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _runBusy(Future<void> Function() task) async {
    setState(() => _isLoading = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    await _runBusy(() async {
      final cred = await LoginAuthActions.performGoogleAuth(context);
      final user = cred?.user;
      final email = user?.email?.toLowerCase().trim() ?? '';
      if (user != null && email.isNotEmpty && mounted) {
        await LoginRoutingHelper.handleSuccess(
          context,
          user,
          email,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(AppStrings.of(context, 'login')),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.mark_email_read_outlined, size: 68, color: Color(0xFF000080)),
                const SizedBox(height: 12),
                Text(
                  AppStrings.of(context, 'welcomeBack'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF000080)),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.of(context, 'loginMethodSub'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 20),
                GoogleSignInButton(
                  label: AppStrings.of(context, 'continueWithGoogle'),
                  onPressed: _isLoading ? null : _handleGoogleSignIn,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Divider(color: Color(0xFFCBD5E1))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        AppStrings.of(context, 'orLabel'),
                        style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Expanded(child: Divider(color: Color(0xFFCBD5E1))),
                  ],
                ),
                const SizedBox(height: 20),
                LoginEmailOtpForm(
                  emailController: _emailOtpCtrl,
                  otpController: _otpCtrl,
                  isSendingOtp: _sendingOtp,
                  isOtpSent: _otpSent,
                  isLoading: _isLoading,
                  onSendOtp: () async {
                    if (_emailOtpCtrl.text.trim().isEmpty || !_emailOtpCtrl.text.contains('@')) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppStrings.of(context, 'enterValidEmail')),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }
                    setState(() => _sendingOtp = true);
                    final ok = await LoginOtpHelper.sendEmailOtp(
                      context: context,
                      email: _emailOtpCtrl.text.trim(),
                    );
                    setState(() {
                      _sendingOtp = false;
                      if (ok) _otpSent = true;
                    });
                  },
                  onVerifyOtp: (pin) => _runBusy(() async {
                    final user = await LoginOtpHelper.verifyEmailOtp(
                      context: context,
                      email: _emailOtpCtrl.text.trim(),
                      inputOtp: pin,
                    );
                    if (user != null && context.mounted) {
                      await LoginRoutingHelper.handleSuccess(
                        context,
                        user,
                        _emailOtpCtrl.text.trim(),
                      );
                    }
                  }),
                  onChangeEmail: () => setState(() {
                    _otpSent = false;
                    _otpCtrl.clear();
                  }),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => RegistrationTypeSelectionScreen.show(context),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(AppStrings.of(context, 'register')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
