import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../backend/canonical_identity.dart';

class ConsentService {
  static const String _consentKey = 'legal_consent_metadata';

  /// Captures all required consent metadata and stores it locally.
  static Future<void> captureConsent() async {
    try {
      final ipAddress = await _getPublicIp();
      final deviceInfo = await _getDeviceInfo();
      final packageInfo = await PackageInfo.fromPlatform();

      final metadata = {
        'agreement_accepted': true,
        'accepted_at': DateTime.now().toIso8601String(),
        'ip_address': ipAddress,
        'device_info': deviceInfo,
        'app_version': packageInfo.version,
      };

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_consentKey, jsonEncode(metadata));
      await prefs.setBool('hasAgreedTerms', true);
      debugPrint('Consent metadata securely captured.');

      // Check if user is authenticated via Firebase and upload immediately
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        final canonicalUid = _resolveCanonicalUid(currentUser, prefs);
        await uploadConsent(canonicalUid, metadata, authUid: currentUser.uid);
      }
    } catch (e) {
      debugPrint('Failed to capture consent metadata: $e');

      final prefs = await SharedPreferences.getInstance();
      final fallbackMetadata = {
        'agreement_accepted': true,
        'accepted_at': DateTime.now().toIso8601String(),
        'ip_address': 'unknown',
        'device_info': 'unknown',
        'app_version': 'unknown',
      };
      await prefs.setString(_consentKey, jsonEncode(fallbackMetadata));
      await prefs.setBool('hasAgreedTerms', true);

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        final canonicalUid = _resolveCanonicalUid(currentUser, prefs);
        await uploadConsent(
          canonicalUid,
          fallbackMetadata,
          authUid: currentUser.uid,
        );
      }
    }
  }

  static String _resolveCanonicalUid(User user, SharedPreferences prefs) {
    final email = CanonicalIdentity.resolveEmailUid(
      email: user.email ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email') ??
          prefs.getString('user_email') ??
          prefs.getString('email'),
      fallbackUid: user.uid,
    );
    return email.isNotEmpty ? email : user.uid;
  }

  /// Uploads consent log to Firestore user_consent_logs collection.
  static Future<void> uploadConsent(
    String uid,
    Map<String, dynamic> metadata, {
    String? authUid,
  }) async {
    final cleanUid = uid.trim();
    final cleanAuthUid = (authUid ?? '').trim();
    final canonicalEmail = CanonicalIdentity.isRealEmail(cleanUid)
        ? cleanUid
        : '';
    final payload = <String, dynamic>{
      'user_id': cleanUid,
      if (canonicalEmail.isNotEmpty) 'email_uid': canonicalEmail,
      if (cleanAuthUid.isNotEmpty && cleanAuthUid != cleanUid)
        'auth_uid': cleanAuthUid,
      'agreement_accepted': metadata['agreement_accepted'] ?? true,
      'accepted_at':
          metadata['accepted_at'] ?? DateTime.now().toIso8601String(),
      'ip_address': metadata['ip_address'] ?? 'unknown',
      'device_info': metadata['device_info'] ?? 'unknown',
      'app_version': metadata['app_version'] ?? 'unknown',
      'timestamp': FieldValue.serverTimestamp(),
    };
    try {
      await FirebaseFirestore.instance
          .collection('user_consent_logs')
          .doc(cleanUid)
          .set(payload, SetOptions(merge: true));

      debugPrint(
        'Consent successfully uploaded to Firestore user_consent_logs for user $cleanUid',
      );
    } catch (e) {
      if (cleanAuthUid.isNotEmpty && cleanAuthUid != cleanUid) {
        try {
          await FirebaseFirestore.instance
              .collection('user_consent_logs')
              .doc(cleanAuthUid)
              .set({
            ...payload,
            'user_id': cleanAuthUid,
          }, SetOptions(merge: true));
          return;
        } catch (_) {}
      }
      debugPrint('Failed to upload consent to user_consent_logs: $e');
    }
  }

  /// Retrieves the captured consent metadata.
  static Future<Map<String, dynamic>?> getConsentMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_consentKey);
    if (jsonStr != null) {
      try {
        return jsonDecode(jsonStr) as Map<String, dynamic>;
      } catch (e) {
        debugPrint('Failed to decode consent metadata: $e');
      }
    }
    return null;
  }

  static Future<String> _getPublicIp() async {
    try {
      final response = await http
          .get(Uri.parse('https://api.ipify.org?format=json'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['ip'] ?? 'unknown';
      }
    } catch (e) {
      debugPrint('IP Fetch failed: $e');
    }
    return 'unknown';
  }

  static Future<String> _getDeviceInfo() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (kIsWeb) {
        final webInfo = await deviceInfo.webBrowserInfo;
        return 'Web: ${webInfo.browserName.name} ${webInfo.appVersion}';
      } else {
        if (defaultTargetPlatform == TargetPlatform.android) {
          final androidInfo = await deviceInfo.androidInfo;
          return 'Android: ${androidInfo.brand} ${androidInfo.model} (OS ${androidInfo.version.release})';
        } else if (defaultTargetPlatform == TargetPlatform.iOS) {
          final iosInfo = await deviceInfo.iosInfo;
          return 'iOS: ${iosInfo.name} ${iosInfo.systemName} ${iosInfo.systemVersion}';
        }
      }
    } catch (e) {
      debugPrint('Device info fetch failed: $e');
    }
    return 'unknown';
  }
}
