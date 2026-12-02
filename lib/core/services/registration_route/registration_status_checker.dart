import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'registration_admin_agent_lookup.dart';
import 'registration_profile_lookup.dart';
import 'registration_route_models.dart';

Future<UserRegistrationResult> resolveRegistrationDetails([
  User? userOverride,
]) async {
  const unregistered = UserRegistrationResult(
    isRegistered: false,
    category: RegisteredCategory.none,
    status: 'unregistered',
  );
  try {
    final prefs = await SharedPreferences.getInstance();
    final user = userOverride ?? FirebaseAuth.instance.currentUser;
    final uid = user?.uid ??
        prefs.getString('pending_user_id') ??
        prefs.getString('auth_user_id') ??
        prefs.getString('user_id');
    final email = user?.email ?? prefs.getString('auth_user_email');
    final phone = user?.phoneNumber ?? prefs.getString('pending_user_phone');
    if ((uid == null || uid.isEmpty) &&
        (email == null || email.isEmpty) &&
        (phone == null || phone.isEmpty)) {
      return unregistered;
    }

    final adminOrAgent = await lookupAdminOrAgentRegistration(
      uid: uid,
      email: email,
      phone: phone,
    );
    if (adminOrAgent != null) return adminOrAgent;

    final matrimonial = await lookupMatrimonialProfile(
      uid: uid,
      email: email,
      phone: phone,
    );
    if (matrimonial != null) return matrimonial;

    final localSubmitted = prefs.getBool('registration_submitted') ?? false;
    final cachedStatus = prefs.getString('approval_status')?.toLowerCase();
    if (localSubmitted || cachedStatus == 'pending') {
      return const UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
      );
    }
    if (cachedStatus == 'approved' || cachedStatus == 'rejected') {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: cachedStatus!,
      );
    }
  } catch (e) {
    debugPrint('[RegistrationRouteHelper] Lookup error: $e');
  }
  return unregistered;
}
