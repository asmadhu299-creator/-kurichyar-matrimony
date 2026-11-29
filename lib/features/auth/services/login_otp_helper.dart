import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/email_otp_dispatcher.dart';

/// Helper service for Email OTP generation & verification on LoginPage.
class LoginOtpHelper {
  static final _firestore = FirebaseFirestore.instance;

  /// Normalizes an Indian phone string to standard E.164 +91 format, or returns null if invalid.
  static String? normalizeIndianPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return null;
  }

  /// Generates 6-digit OTP and saves to Firestore `email_otps` collection
  static Future<bool> sendEmailOtp({
    required BuildContext context,
    required String email,
  }) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@')) return false;

    final otp = (100000 + Random().nextInt(900000)).toString();

    return await EmailOtpDispatcher.dispatchOtp(
      context: context,
      email: clean,
      otp: otp,
      subject: 'Kurichiyar Matrimony Login OTP',
    );
  }

  /// Verifies 6-digit OTP against Firestore `email_otps`
  static Future<User?> verifyEmailOtp({
    required BuildContext context,
    required String email,
    required String inputOtp,
  }) async {
    final clean = email.trim().toLowerCase();
    final pin = inputOtp.trim();
    if (pin.length != 6) return null;

    try {
      final doc = await _firestore.collection('email_otps').doc(clean).get();
      if (!doc.exists || doc.data() == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ഒടിപി ലഭ്യമല്ല. ദയവായി വീണ്ടും അയക്കുക.'), backgroundColor: Colors.red),
          );
        }
        return null;
      }

      final data = doc.data()!;
      final validOtp = data['otp']?.toString() ?? '';
      final expiresAt = data['expiresAt'] as int? ?? 0;

      if (validOtp != pin) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('തെറ്റായ ഒടിപി കോഡ്. ദയവായി പരിശോധിക്കുക.'), backgroundColor: Colors.red),
          );
        }
        return null;
      }

      if (DateTime.now().millisecondsSinceEpoch > expiresAt) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ഒടിപി കാലാവധി കഴിഞ്ഞു. പുതിയത് ആവശ്യപ്പെടുക.'), backgroundColor: Colors.red),
          );
        }
        return null;
      }

      final current = FirebaseAuth.instance.currentUser;
      if (current != null) return current;

      try {
        final cred = await FirebaseAuth.instance.signInAnonymously();
        return cred.user;
      } catch (_) {
        return null;
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ഒടിപി പരിശോധന പരാജയപ്പെട്ടു: $e'), backgroundColor: Colors.red),
        );
      }
      return null;
    }
  }
}
