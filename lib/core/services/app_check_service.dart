import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// 🛡️ Firebase App Check Security Service
///
/// Secures Firestore, Cloud Storage, and backend endpoints by verifying that
/// requests originate exclusively from the genuine, unmodified Kurichiyar Matrimony app.
///
/// Protections enabled:
/// - Android: Google Play Integrity API (or Debug Provider during local dev/testing)
/// - iOS: Apple App Attest / DeviceCheck
/// - Web: reCAPTCHA v3
class AppCheckService {
  static final AppCheckService _instance = AppCheckService._internal();
  factory AppCheckService() => _instance;
  AppCheckService._internal();

  static bool _isActivated = false;
  static bool get isActivated => _isActivated;

  /// Initializes and activates Firebase App Check.
  ///
  /// Safe to call anywhere; gracefully skips if Firebase is uninitialized or in test mode.
  static Future<void> initialize() async {
    if (_isActivated) return;

    try {
      if (Firebase.apps.isEmpty) {
        debugPrint('[AppCheckService] Firebase not initialized. App Check activation skipped.');
        return;
      }

      String? recaptchaKey;
      try {
        if (dotenv.isInitialized) {
          recaptchaKey = dotenv.env['RECAPTCHA_V3_SITE_KEY'] ??
              dotenv.env['FIREBASE_WEB_RECAPTCHA_KEY'];
        }
      } catch (_) {}

      // On Web, do not activate with an invalid placeholder key, as it causes
      // reCAPTCHA v3 verification failures and blocks/times out all Firestore requests.
      if (kIsWeb) {
        final hasValidWebKey = recaptchaKey != null &&
            recaptchaKey.trim().isNotEmpty &&
            !recaptchaKey.contains('placeholder') &&
            recaptchaKey.trim() != '6LeIxAcTAAAAAJcZVRqyHh71UMIEGNQ_MXjiZKhI';
        if (!hasValidWebKey) {
          debugPrint(
            '[AppCheckService] ℹ️ Valid RECAPTCHA_V3_SITE_KEY not found in .env. Skipping Web App Check activation in local/debug environment.',
          );
          return;
        }
      }

      final webKey = recaptchaKey?.trim();

      await FirebaseAppCheck.instance.activate(
        // Web: reCAPTCHA v3 or Enterprise
        webProvider: webKey != null ? ReCaptchaV3Provider(webKey) : null,

        // Android: Play Integrity in release builds, Debug provider in debug mode
        androidProvider: kReleaseMode
            ? AndroidProvider.playIntegrity
            : AndroidProvider.debug,

        // Apple (iOS / macOS): App Attest in release builds, Debug in debug
        appleProvider: kReleaseMode
            ? AppleProvider.appAttest
            : AppleProvider.debug,
      );

      // Automatically refresh tokens in background
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);

      _isActivated = true;
      debugPrint('[AppCheckService] 🛡️ Firebase App Check successfully activated (Release: $kReleaseMode)!');
    } catch (e) {
      debugPrint('[AppCheckService] App Check activation notice: $e');
    }
  }

  /// Retrieves the current App Check verification token, if active.
  static Future<String?> getToken({bool forceRefresh = false}) async {
    try {
      if (!_isActivated) return null;
      return await FirebaseAppCheck.instance.getToken(forceRefresh);
    } catch (e) {
      debugPrint('[AppCheckService] Failed to retrieve token: $e');
      return null;
    }
  }
}
