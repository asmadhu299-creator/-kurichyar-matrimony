import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../backend/canonical_identity.dart';
import '../network_error_classifier.dart';
import '../session_identity_guard.dart';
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
    final canUseCached = user == null ||
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: user.uid,
          email: user.email,
        );
    final cachedUid = canUseCached
        ? (prefs.getString('pending_user_id') ??
            prefs.getString('auth_user_id') ??
            prefs.getString('user_id'))
        : null;
    final authUid = user?.uid ??
        (canUseCached ? prefs.getString('firebase_auth_uid') : null);
    final email = CanonicalIdentity.normalizeEmail(
      user?.email ??
          (canUseCached
              ? (prefs.getString('auth_user_email') ??
                  prefs.getString('pending_user_email'))
              : null),
    );
    final phone = user?.phoneNumber ??
        (canUseCached ? prefs.getString('pending_user_phone') : null);
    final uid = CanonicalIdentity.resolveEmailUid(
      email: email,
      fallbackUid: cachedUid ?? authUid,
    );
    final lookupUid =
        (authUid != null && authUid.isNotEmpty) ? authUid : uid;
    if (uid.isEmpty && email.isEmpty && (phone == null || phone.isEmpty)) {
      return unregistered;
    }

    final adminOrAgent = await lookupAdminOrAgentRegistration(
      uid: lookupUid,
      email: email,
      phone: phone,
      authEmail: user?.email,
      authPhone: user?.phoneNumber,
    );
    if (adminOrAgent != null) return adminOrAgent;

    final matrimonial = await lookupMatrimonialProfile(
      uid: lookupUid,
      email: email,
      phone: phone,
    );
    if (matrimonial != null) return matrimonial;

    if (!canUseCached) return unregistered;

    final canonicalEff = uid.isNotEmpty ? uid : (email.isNotEmpty ? email : null);
    final localSubmitted = prefs.getBool('registration_submitted') ?? false;
    final cachedStatus = prefs.getString('approval_status')?.toLowerCase().trim() ?? '';
    if (cachedStatus == 'rejected') {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'rejected',
        effectiveUid: canonicalEff,
      );
    }
    if (localSubmitted || cachedStatus == 'pending') {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: canonicalEff,
      );
    }
    if (SessionIdentityGuard.isLocalApprovalValidForUser(
      prefs,
      uid: uid,
      email: email,
      requireWaitingConsent: true,
    )) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
        effectiveUid: canonicalEff,
      );
    }
    if ((user != null && !user.isAnonymous) ||
        NetworkErrorClassifier.hasAnyCachedSession(prefs)) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: canonicalEff,
      );
    }
  } catch (e) {
    debugPrint('[RegistrationRouteHelper] Lookup error: $e');
  }
  return unregistered;
}
