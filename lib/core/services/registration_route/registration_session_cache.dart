import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../session_identity_guard.dart';

Future<void> persistRegistrationSession({
  required String uid,
  String? email,
  String? status,
  bool isSubmitted = true,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final normalizedStatus = (status ?? '').toLowerCase().trim();
    if (normalizedStatus == 'approved') {
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: uid,
        email: email,
      );
      return;
    }
    await prefs.setString('auth_user_id', uid);
    await prefs.setString('pending_user_id', uid);
    if (email != null && email.isNotEmpty) {
      final clean = SessionIdentityGuard.cleanEmail(email);
      await prefs.setString('auth_user_email', clean);
      await prefs.setString('pending_user_email', clean);
    }
    if (normalizedStatus.isNotEmpty) {
      await prefs.setString('approval_status', normalizedStatus);
    }
    await prefs.remove('approved_owner_uid');
    await prefs.remove('approved_owner_email');
    await prefs.setBool('is_approved', false);
    await prefs.setBool('isApproved', false);
    await prefs.setBool('registration_submitted', isSubmitted);
  } catch (e) {
    debugPrint('[RegistrationRouteHelper] Error persisting session: $e');
  }
}
