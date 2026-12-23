import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/services/email_otp_dispatcher.dart';

/// Helper service for Email OTP generation & verification on LoginPage.
class LoginOtpHelper {
  static final _firestore = FirebaseFirestore.instance;

  static String? normalizeIndianPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return null;
  }

  static Future<bool> sendEmailOtp({required BuildContext context, required String email}) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@')) return false;
    final otp = (100000 + Random().nextInt(900000)).toString();
    return EmailOtpDispatcher.dispatchOtp(
      context: context, email: clean, otp: otp,
      subject: '${AppStrings.of(context, 'appTitle')} - ${AppStrings.of(context, 'login')}',
    );
  }

  static Future<User?> verifyEmailOtp({
    required BuildContext context, required String email, required String inputOtp,
  }) async {
    final clean = email.trim().toLowerCase();
    final pin = inputOtp.trim();
    if (pin.length != 6) return null;
    try {
      final doc = await _firestore.collection('email_otps').doc(clean).get();
      if (!doc.exists || doc.data() == null) { _showErr(context, 'codeMissing'); return null; }
      final data = doc.data()!;
      if ((data['otp']?.toString() ?? '') != pin) { _showErr(context, 'codeInvalid'); return null; }
      final expiresAt = data['expiresAt'] as int? ?? 0;
      if (DateTime.now().millisecondsSinceEpoch > expiresAt) { _showErr(context, 'codeExpired'); return null; }
      final current = FirebaseAuth.instance.currentUser;
      if (current != null) return current;
      try { return (await FirebaseAuth.instance.signInAnonymously()).user; } catch (_) { return null; }
    } catch (_) {
      _showErr(context, 'codeVerifyFailed');
      return null;
    }
  }

  static void _showErr(BuildContext context, String key) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.of(context, key)), backgroundColor: Colors.red),
    );
  }
}
