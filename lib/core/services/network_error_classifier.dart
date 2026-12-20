import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../backend/canonical_identity.dart';

/// Shared helper to classify transient DNS/network/Firestore outages without
/// platform-specific `dart:io` imports, and to safely resolve cached session IDs.
class NetworkErrorClassifier {
  NetworkErrorClassifier._();

  static bool isTransientNetworkError(Object? error) {
    if (error == null) return false;
    if (error is TimeoutException) return true;
    if (error is FirebaseException) {
      final code = error.code.toLowerCase().trim();
      if (code == 'unavailable' ||
          code == 'deadline-exceeded' ||
          code == 'aborted' ||
          code == 'network-request-failed' ||
          code == 'unknown') {
        return true;
      }
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('unknownhostexception') ||
        msg.contains('unable to resolve host') ||
        msg.contains('failed host lookup') ||
        msg.contains('socketexception') ||
        msg.contains('client is offline') ||
        msg.contains('firestore.googleapis.com') ||
        msg.contains('deadline-exceeded') ||
        msg.contains('network error') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('timed out') ||
        msg.contains('unavailable');
  }

  static bool hasAnyCachedSession(SharedPreferences prefs) {
    const stringKeys = [
      'pending_user_id',
      'auth_user_id',
      'pending_user_email',
      'auth_user_email',
      'user_email',
      'user_id',
      'uid',
      'firebase_auth_uid',
      'approval_status',
    ];
    for (final k in stringKeys) {
      if ((prefs.getString(k) ?? '').trim().isNotEmpty) return true;
    }
    return (prefs.getBool('registration_submitted') ?? false) ||
        (prefs.getBool('is_pending') ?? false) ||
        (prefs.getBool('is_registered') ?? false);
  }

  static String resolveCachedOwnerUid(
    SharedPreferences? prefs, {
    User? fbUser,
    Map<String, dynamic>? rawData,
  }) {
    final resolved = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email ??
          prefs?.getString('pending_user_email') ??
          prefs?.getString('auth_user_email') ??
          prefs?.getString('user_email'),
      fallbackUid: prefs?.getString('pending_user_id') ??
          prefs?.getString('auth_user_id') ??
          prefs?.getString('user_id') ??
          prefs?.getString('uid') ??
          fbUser?.uid,
      rawData: rawData,
    );
    return resolved.trim();
  }
}
