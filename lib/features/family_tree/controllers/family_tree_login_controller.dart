import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';
import '../services/family_tree_email_otp_service.dart';

/// Controller handling state & logic for Family Tree Login
class FamilyTreeLoginController {
  final BuildContext context;
  final VoidCallback onSwitchToRegister;
  final VoidCallback rebuild;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final otpController = TextEditingController();

  int selectedTab = 0;
  bool isLoading = false;
  bool isSendingOtp = false;
  bool isOtpSent = false;
  bool obscurePassword = true;
  String generatedOtp = '';

  FamilyTreeLoginController({
    required this.context,
    required this.onSwitchToRegister,
    required this.rebuild,
  });

  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    otpController.dispose();
  }

  Future<void> sendEmailOtp() async {
    final email = emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      return _snack('സാധുവായ ഇമെയിൽ നൽകുക', error: true);
    }
    isSendingOtp = true;
    rebuild();

    final member = await FamilyTreeEmailOtpService.findRegisteredMember(email);
    if (member == null) {
      isSendingOtp = false;
      rebuild();
      _snack('രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ആദ്യം രജിസ്റ്റർ ചെയ്യൂ!', error: true);
      onSwitchToRegister();
      return;
    }
    if (!context.mounted) return;
    final sentOtp = await FamilyTreeEmailOtpService.sendEmailOtp(email, context: context);
    isSendingOtp = false;
    if (sentOtp != null) {
      generatedOtp = sentOtp;
      isOtpSent = true;
    } else {
      isOtpSent = false;
    }
    rebuild();
  }

  Future<void> verifyEmailOtp() async {
    final entered = otpController.text.trim();
    if (entered != generatedOtp || entered.length < 6) {
      return _snack('തെറ്റായ 6 അക്ക ഒടിപി!', error: true);
    }
    isLoading = true;
    rebuild();
    final member = await FamilyTreeEmailOtpService.findRegisteredMember(
        emailController.text.trim());
    isLoading = false;
    rebuild();
    if (member != null && context.mounted) {
      await FamilyTreeEmailOtpService.saveSessionAndNavigate(context, member);
    }
  }

  Future<void> loginWithPassword(GlobalKey<FormState> formKey) async {
    if (!formKey.currentState!.validate()) return;
    isLoading = true;
    rebuild();
    try {
      final email = emailController.text.trim();
      final cred =
          await FirebaseAuthService.instance.signInWithEmailOrPhoneAndPassword(
        emailOrPhone: email,
        password: passwordController.text,
        onError: (err) => throw err,
      );
      if (cred?.user != null) {
        final m = await FamilyTreeEmailOtpService.findRegisteredMember(email);
        if (!context.mounted) return;
        m != null
            ? await FamilyTreeEmailOtpService.saveSessionAndNavigate(context, m)
            : onSwitchToRegister();
      }
    } catch (e) {
      if (context.mounted) {
        _snack(FirebaseAuthService.getReadableErrorMessage(e), error: true);
      }
    } finally {
      isLoading = false;
      rebuild();
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg),
          backgroundColor: error ? Colors.red : Colors.green),
    );
  }
}
