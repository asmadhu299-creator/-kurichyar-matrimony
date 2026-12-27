import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'cloud_functions_service.dart';

/// Centralized Email OTP Dispatcher using Cloud Functions Nodemailer API + Firestore Backup + Debug Fallback
class EmailOtpDispatcher {
  static List<String> get _apiEndpoints => [
    '${CloudFunctionsService.instance.baseUrl}/sendEmailOtp',
  ];

  static bool _looksLikeHtml(String body, {String? contentType}) {
    final ct = (contentType ?? '').toLowerCase();
    if (ct.contains('text/html') || ct.contains('application/xhtml')) {
      return true;
    }
    final lower = body.trimLeft().toLowerCase();
    return lower.startsWith('<!doctype') ||
        lower.startsWith('<html') ||
        lower.contains('<html') ||
        lower.contains('<head>') ||
        lower.contains('<title>') ||
        lower.contains('<body>');
  }

  /// Converts HTTP error responses (especially HTML 404/5xx pages) into clean Malayalam messages.
  @visibleForTesting
  static String formatHttpError(
    int statusCode,
    String body, {
    String? contentType,
  }) {
    final isHtml = _looksLikeHtml(body, contentType: contentType);
    if (!isHtml && body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final apiMsg = (decoded['error'] ?? decoded['message'])?.toString().trim();
          if (apiMsg != null && apiMsg.isNotEmpty && !_looksLikeHtml(apiMsg)) {
            final clean = apiMsg.replaceAll(RegExp(r'<[^>]*>'), '').trim();
            if (clean.isNotEmpty) {
              return clean.length > 140 ? '${clean.substring(0, 140)}...' : clean;
            }
          }
        }
      } catch (_) {}
    }

    if (statusCode == 404) {
      return 'ഒടിപി സേവനം തൽക്കാലം ലഭ്യമല്ല (404). ദയവായി അൽപ്പസമയത്തിന് ശേഷം വീണ്ടും ശ്രമിക്കുക.';
    }
    if (statusCode == 401 || statusCode == 403) {
      return 'അനുമതി ലഭിച്ചില്ല ($statusCode). ദയവായി വീണ്ടും ശ്രമിക്കുക.';
    }
    if (statusCode == 429) {
      return 'കൂടുതൽ തവണ ശ്രമിച്ചു (429). ദയവായി കുറച്ച് കഴിഞ്ഞ് വീണ്ടും ശ്രമിക്കുക.';
    }
    if (statusCode >= 500) {
      return 'സെർവർ തകരാർ ($statusCode). ദയവായി അൽപ്പസമയത്തിന് ശേഷം വീണ്ടും ശ്രമിക്കുക.';
    }
    if (isHtml) {
      return 'സെർവർ പ്രതികരണം ശരിയല്ല (HTTP $statusCode). ദയവായി വീണ്ടും ശ്രമിക്കുക.';
    }

    final stripped = body.replaceAll(RegExp(r'<[^>]*>'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (stripped.isEmpty) {
      return 'സെർവർ പിശക് (HTTP $statusCode). ദയവായി വീണ്ടും ശ്രമിക്കുക.';
    }
    return stripped.length > 120 ? '${stripped.substring(0, 120)}...' : stripped;
  }

  /// Ensures user-facing error text never displays raw HTML tags.
  @visibleForTesting
  static String sanitizeErrorMessage(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'ഇന്റർനെറ്റ് കണക്ഷൻ പരിശോധിക്കുക';
    }
    if (_looksLikeHtml(trimmed)) {
      final statusMatch = RegExp(r'\b(4\d{2}|5\d{2})\b').firstMatch(trimmed);
      final code = statusMatch != null ? int.tryParse(statusMatch.group(1)!) : null;
      if (code != null) {
        return formatHttpError(code, trimmed);
      }
      return 'സെർവർ പ്രതികരണം ശരിയല്ല. ദയവായി അൽപ്പസമയത്തിന് ശേഷം വീണ്ടും ശ്രമിക്കുക.';
    }
    return trimmed;
  }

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
    String lastError = '';

    // 1. Try Cloud Function HTTP Nodemailer API
    for (final endpoint in _apiEndpoints) {
      try {
        final res = await http.post(
          Uri.parse(endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': cleanEmail, 'otp': cleanOtp}),
        ).timeout(const Duration(seconds: 15));

        final contentType = res.headers['content-type'];
        if (res.statusCode == 200) {
          if (_looksLikeHtml(res.body, contentType: contentType)) {
            lastError = formatHttpError(res.statusCode, res.body, contentType: contentType);
            debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint returned HTML instead of JSON');
            continue;
          }
          final data = jsonDecode(res.body);
          if (data is Map && data['success'] == true) {
            sentSuccessfully = true;
            debugPrint('✅ [EmailOtpDispatcher] Successfully sent OTP via $endpoint to $cleanEmail');
            break;
          } else {
            lastError = sanitizeErrorMessage(
              (data is Map ? data['error']?.toString() : null) ?? 'API error',
            );
            debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint returned error: $lastError');
          }
        } else {
          lastError = formatHttpError(res.statusCode, res.body, contentType: contentType);
          debugPrint('⚠️ [EmailOtpDispatcher] Endpoint $endpoint failed with status ${res.statusCode}');
        }
      } catch (e) {
        if (e is TimeoutException) {
          lastError = 'കണക്ഷൻ സമയം കഴിഞ്ഞു (Timeout)';
        } else {
          lastError = sanitizeErrorMessage(e.toString());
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
        final errorDetail = sanitizeErrorMessage(lastError);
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

