import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> persistRegistrationSession({
  required String uid,
  String? email,
  String? status,
  bool isSubmitted = true,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_user_id', uid);
    await prefs.setString('pending_user_id', uid);
    if (email != null && email.isNotEmpty) {
      await prefs.setString('auth_user_email', email);
      await prefs.setString('pending_user_email', email);
    }
    if (status != null && status.isNotEmpty) {
      await prefs.setString('approval_status', status.toLowerCase());
    }
    await prefs.setBool('registration_submitted', isSubmitted);
  } catch (e) {
    debugPrint('[RegistrationRouteHelper] Error persisting session: $e');
  }
}
