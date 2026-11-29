import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Centralized Email OTP Dispatcher using HTTP Nodemailer API + Firestore Backup + Debug Fallback
class EmailOtpDispatcher {
  static const List<String> _apiEndpoints = [
    'https://kurichiyarmatrimony.com/api/send-otp',
    'https://kurichiyar-matrimony.vercel.app/api/send-otp',
  ];

  /// Dispatches 5-digit + 1 letter OR 6-digit OTP to target email.
  static Future<bool> dispatchOtp({
    required BuildContext? context,
    required String email,
    required String otp,
    String subject = 'Your OTP Code for Kurichiyar Matrimony',
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanOtp = otp.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    bool sentSuccessfully = false;
    String lastError = '';

    // 1. Try Vercel Serverless Function HTTP Nodemailer API
    for (final endpoint in _apiEndpoints) {
      try {
        final res = await http.post(
          Uri.parse(endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': cleanEmail, 'otp': cleanOtp}),
        ).timeout(const Duration(seconds: 8));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['success'] == true) {
            sentSuccessfully = true;
            debugPrint('✅ [EmailOtpDispatcher] Successfully sent OTP via $endpoint to $cleanEmail');
            break;
          } else {
            lastError = data['error']?.toString() ?? 'API error';
          }
        } else {
          lastError = 'HTTP ${res.statusCode}: ${res.body}';
        }
      } catch (e) {
        lastError = e.toString();
        debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint failed: $e');
      }
    }

    // 2. Backup: Queue in Firestore 'mail' collection for Firebase Trigger Email extension
    try {
      await FirebaseFirestore.instance.collection('mail').add({
        'to': [cleanEmail],
        'message': {
          'subject': subject,
          'text': 'നിങ്ങളുടെ ഒ.ടി.പി കോഡ്: $cleanOtp',
          'html': '<p>നിങ്ങളുടെ ഒ.ടി.പി കോഡ്: <b>$cleanOtp</b></p>',
        },
      });
      sentSuccessfully = true;
    } catch (e) {
      if (lastError.isEmpty) lastError = 'Firestore mail error: $e';
    }

    // 3. Store OTP record in Firestore 'email_otps' collection
    try {
      await FirebaseFirestore.instance.collection('email_otps').doc(cleanEmail).set({
        'otp': cleanOtp,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': DateTime.now().add(const Duration(minutes: 15)).millisecondsSinceEpoch,
      });
    } catch (_) {}

    // 4. Debug Mode Fallback & UI Feedback
    if (kDebugMode) {
      debugPrint('🔑 [EmailOtpDispatcher DEBUG] Target: $cleanEmail | OTP: $cleanOtp | Sent: $sentSuccessfully | Error: $lastError');
    }

    if (context != null && context.mounted) {
      if (sentSuccessfully || kDebugMode) {
        final msg = kDebugMode
            ? 'ഒടിപി $cleanEmail ലേക്ക് അയച്ചു. (Debug Test Code: $cleanOtp)'
            : 'ഒടിപി കോഡ് $cleanEmail ലേക്ക് അയച്ചു.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ഇമെയിൽ ഒടിപി അയക്കുന്നതിൽ തടസ്സം: $lastError'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }

    return sentSuccessfully || kDebugMode;
  }
}
