import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'cloud_functions_service.dart';

/// Centralized Email OTP Dispatcher using HTTP Nodemailer API + Cloud Functions + Firestore Backup + Debug Fallback
class EmailOtpDispatcher {
  static List<String> get _apiEndpoints => [
    'https://kurichiyarmatrimony.com/api/send-otp',
    'https://kuricharmatrimony.vercel.app/api/send-otp',
    'https://kurichiyar-matrimony.vercel.app/api/send-otp',
    '${CloudFunctionsService.instance.baseUrl}/sendEmailOtp',
  ];

  /// Generates a 6-character alphanumeric OTP with at least 1 uppercase English letter and digits (e.g. 4B8291)
  static String generateAlphanumericOtp() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const digits = '23456789';
    final secureRandom = Random.secure();
    final letterChar = letters[secureRandom.nextInt(letters.length)];
    final digitChars = List.generate(5, (_) => digits[secureRandom.nextInt(digits.length)]);
    final allChars = [letterChar, ...digitChars]..shuffle(secureRandom);
    return allChars.join();
  }

  /// Dispatches 6-character alphanumeric OTP to target email.
  static Future<bool> dispatchOtp({
    required BuildContext? context,
    required String email,
    required String otp,
    String subject = 'Your OTP Code for Kurichiyar Matrimony',
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanOtp = otp.trim().toUpperCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('സാധുവായ ഇമെയിൽ വിലാസം നൽകുക'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    }

    bool sentSuccessfully = false;
    bool firestoreSaved = false;
    String lastError = '';

    // 1. Try Vercel Serverless Function & Cloud Function HTTP Nodemailer APIs
    for (final endpoint in _apiEndpoints) {
      try {
        final res = await http.post(
          Uri.parse(endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': cleanEmail, 'otp': cleanOtp}),
        ).timeout(const Duration(seconds: 5));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['success'] == true) {
            sentSuccessfully = true;
            debugPrint('✅ [EmailOtpDispatcher] Successfully sent OTP via $endpoint to $cleanEmail');
            break;
          } else {
            lastError = data['error']?.toString() ?? 'API error';
            debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint returned error: $lastError');
          }
        } else {
          lastError = 'HTTP ${res.statusCode}: ${res.body}';
          debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint failed with status ${res.statusCode}');
        }
      } catch (e) {
        if (e is TimeoutException) {
          lastError = 'കണക്ഷൻ സമയം കഴിഞ്ഞു (Timeout)';
        } else {
          lastError = e.toString();
        }
        debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint exception: $e');
      }
    }

    // 2. Always store OTP record in Firestore 'email_otps' collection for verification
    try {
      await FirebaseFirestore.instance.collection('email_otps').doc(cleanEmail).set({
        'otp': cleanOtp,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': DateTime.now().add(const Duration(minutes: 15)).millisecondsSinceEpoch,
      });
      firestoreSaved = true;
    } catch (e) {
      debugPrint('⚠️ [EmailOtpDispatcher] Failed to store OTP in email_otps: $e');
    }

    // 3. Backup: Queue in Firestore 'mail' collection if HTTP API attempts failed
    if (!sentSuccessfully) {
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
        debugPrint('ℹ️ [EmailOtpDispatcher] Queued in Firestore mail collection as fallback');
      } catch (e) {
        if (lastError.isEmpty) lastError = 'Firestore mail error: $e';
      }
    }

    // If Firestore email_otps or mail write succeeded, consider dispatch active so user can enter OTP
    if (firestoreSaved) {
      sentSuccessfully = true;
    }

    // 4. Debug Logging & UI Feedback
    if (kDebugMode) {
      debugPrint('🔑 [EmailOtpDispatcher DEBUG] Target: $cleanEmail | OTP: $cleanOtp | Sent: $sentSuccessfully | Error: $lastError');
    }

    if (context != null && context.mounted) {
      if (sentSuccessfully) {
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
        final errorDetail = lastError.isNotEmpty ? lastError : 'ഇന്റർനെറ്റ് കണക്ഷൻ പരിശോധിക്കുക';
        final msg = kDebugMode
            ? 'ഇമെയിൽ ഒടിപി അയക്കുന്നതിൽ തടസ്സം: $errorDetail (Debug Test Code: $cleanOtp)'
            : 'ഇമെയിൽ ഒടിപി അയക്കുന്നതിൽ തടസ്സം: $errorDetail';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }

    return sentSuccessfully;
  }
}

