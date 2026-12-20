import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../backend/canonical_identity.dart';
import '../models/models.dart';

/// Enforces strict email-derived UID identity matching and scoped local approval checks
/// so unapproved users cannot bypass into Main Screen and cached profiles never leak across users.
class SessionIdentityGuard {
  static const String _ownerUidKey = 'approved_owner_uid';
  static const String _ownerEmailKey = 'approved_owner_email';
  static const String _ownerConsentPrefix = 'waiting_consent_accepted_owner_';
  static const String _waitingConsentBaseKey =
      'waiting_platform_consent_dismissed';

  static String cleanEmail(String? email) =>
      CanonicalIdentity.normalizeEmail(email);

  static bool isRealUserEmail(String? email) =>
      CanonicalIdentity.isRealEmail(email);

  /// Validates that [profile] belongs to the given [uid] / real [email].
  static bool profileMatchesIdentity(
    UserProfile profile, {
    String? uid,
    String? email,
  }) {
    final targetEmail = cleanEmail(email);
    final targetUid = (uid ?? '').trim();
    final profEmail = cleanEmail(profile.email);
    final profId = profile.id.trim();

    if (isRealUserEmail(targetEmail)) {
      if (isRealUserEmail(profEmail) && profEmail != targetEmail) {
        return false;
      }
      if (profEmail == targetEmail || profId == targetEmail) return true;
      return targetUid.isNotEmpty && profId == targetUid && !isRealUserEmail(profEmail);
    }

    if (targetUid.isNotEmpty) {
      return profId == targetUid;
    }
    return false;
  }

  /// Validates that raw Firestore/Hive [map] belongs to the active [uid] / [email].
  static bool profileMapMatchesIdentity(
    Map<String, dynamic> map, {
    String? uid,
    String? email,
  }) =>
      CanonicalIdentity.matchesMap(map, uid: uid, email: email);

  static bool profileMatchesFirebaseUser(UserProfile profile, User? user) {
    if (user == null) return false;
    return profileMatchesIdentity(profile, uid: user.uid, email: user.email);
  }

  /// Records verified server approval scoped to the active UID/email owner.
  static Future<void> recordApprovedOwner(
    SharedPreferences prefs, {
    String? uid,
    String? email,
    bool consentAccepted = false,
  }) async {
    final normalized = cleanEmail(email);
    final rawUid = (uid ?? '').trim();
    final canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: normalized,
      fallbackUid: rawUid,
    );
    if (canonicalUid.isNotEmpty) {
      await prefs.setString(_ownerUidKey, canonicalUid);
      await prefs.setString('auth_user_id', canonicalUid);
      await prefs.setString('pending_user_id', canonicalUid);
      if (consentAccepted) {
        await prefs.setBool('$_ownerConsentPrefix$canonicalUid', true);
      } else {
        await prefs.remove('$_ownerConsentPrefix$canonicalUid');
      }
    }
    if (rawUid.isNotEmpty &&
        rawUid != canonicalUid &&
        !isRealUserEmail(rawUid)) {
      await prefs.setString('firebase_auth_uid', rawUid);
    }
    if (isRealUserEmail(normalized)) await prefs.setString(_ownerEmailKey, normalized);
    await prefs.setString('approval_status', 'approved');
    await prefs.setBool('is_approved', true);
    await prefs.setBool('isApproved', true);
    await prefs.setBool('is_registered', true);
    await prefs.setBool('registration_submitted', false);
    await prefs.setBool('is_pending', false);
  }

  /// Clears local approval flags while keeping email/UID identity intact for WaitingScreen.
  static Future<void> clearLocalApprovalOnly(
    SharedPreferences prefs, {
    String status = 'pending',
  }) async {
    await prefs.remove(_ownerUidKey);
    await prefs.remove(_ownerEmailKey);
    await prefs.setBool('is_approved', false);
    await prefs.setBool('isApproved', false);
    await prefs.setBool('is_verified', false);
    await prefs.setString('approval_status', status);
    await prefs.setBool('is_pending', status == 'pending');
    final consentOwnerKeys = prefs
        .getKeys()
        .where((k) => k.startsWith(_ownerConsentPrefix))
        .toList();
    for (final k in consentOwnerKeys) {
      await prefs.remove(k);
    }
  }

  /// Clears prior approvals and marks the current registration as strictly pending.
  static Future<void> markPendingSubmission(
    SharedPreferences prefs, {
    required String uid,
    String? email,
    String? phone,
  }) async {
    final normalized = cleanEmail(email);
    final rawUid = uid.trim();
    final canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: normalized,
      fallbackUid: rawUid,
    );
    await clearLocalApprovalOnly(prefs, status: 'pending');
    await prefs.remove('ft_is_registered');
    await prefs.setBool('is_registered', false);
    await prefs.setBool('is_pending', true);
    await prefs.setBool('registration_submitted', true);
    await prefs.setString('pending_user_id', canonicalUid);
    await prefs.setString('auth_user_id', canonicalUid);
    if (rawUid.isNotEmpty &&
        rawUid != canonicalUid &&
        !isRealUserEmail(rawUid)) {
      await prefs.setString('firebase_auth_uid', rawUid);
    }
    if (phone != null && phone.trim().isNotEmpty) {
      await prefs.setString('pending_user_phone', phone.trim());
    }
    if (normalized.isNotEmpty) {
      await prefs.setString('pending_user_email', normalized);
      await prefs.setString('auth_user_email', normalized);
    }
  }

  /// Removes all stale user session, approval, and locked profile keys from SharedPreferences.
  static Future<void> clearSessionPreferences([
    SharedPreferences? prefsOverride,
  ]) async {
    try {
      final prefs = prefsOverride ?? await SharedPreferences.getInstance();
      const sessionKeys = [
        'pending_user_id',
        'pending_user_email',
        'pending_user_phone',
        'auth_user_id',
        'auth_user_email',
        'firebase_auth_uid',
        'user_id',
        'uid',
        'approval_status',
        'is_approved',
        'isApproved',
        'is_registered',
        'is_pending',
        'is_verified',
        'registration_submitted',
        'registered_category',
        _ownerUidKey,
        _ownerEmailKey,
      ];
      for (final key in sessionKeys) {
        await prefs.remove(key);
      }
      final lockedKeys = prefs
          .getKeys()
          .where(
            (k) =>
                k.startsWith('locked_profile_json_') ||
                k.startsWith(_ownerConsentPrefix),
          )
          .toList();
      for (final k in lockedKeys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }

  /// True when the active email-derived owner has locally accepted the waiting consent card.
  static bool hasLocalWaitingConsentForUser(
    SharedPreferences prefs, {
    String? uid,
    String? email,
  }) {
    final normalizedEmail = cleanEmail(
      email ??
          prefs.getString(_ownerEmailKey) ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email'),
    );
    final ownerKey = CanonicalIdentity.resolveEmailUid(
      email: isRealUserEmail(normalizedEmail) ? normalizedEmail : null,
      fallbackUid: (uid ?? '').trim().isNotEmpty
          ? uid
          : (prefs.getString(_ownerUidKey) ??
              prefs.getString('pending_user_id') ??
              prefs.getString('auth_user_id')),
    );
    if (ownerKey.isEmpty) return false;
    if (prefs.getBool('$_ownerConsentPrefix$ownerKey') == true) return true;
    if (prefs.getBool('${_waitingConsentBaseKey}_$ownerKey') == true) return true;
    final legacyUid =
        (prefs.getString('waiting_platform_consent_uid') ?? '').trim().toLowerCase();
    return legacyUid == ownerKey.toLowerCase() &&
        (prefs.getBool(_waitingConsentBaseKey) ?? false);
  }

  /// True when cached prefs do not belong to a different UID/email.
  static bool matchesCachedOwner(
    SharedPreferences prefs, {
    String? uid,
    String? email,
  }) {
    final targetEmail = cleanEmail(email);
    final targetUid = (uid ?? '').trim();
    final cachedEmail = cleanEmail(
      prefs.getString(_ownerEmailKey) ??
          prefs.getString('auth_user_email') ??
          prefs.getString('pending_user_email'),
    );
    final cachedUid = (prefs.getString(_ownerUidKey) ??
            prefs.getString('auth_user_id') ??
            prefs.getString('pending_user_id') ??
            '')
        .trim();
    final cachedAuthUid = (prefs.getString('firebase_auth_uid') ?? '').trim();

    if (isRealUserEmail(targetEmail) && isRealUserEmail(cachedEmail)) {
      return targetEmail == cachedEmail;
    }
    if (isRealUserEmail(targetEmail) && isRealUserEmail(cachedUid)) {
      return targetEmail == cachedUid;
    }
    if (targetUid.isNotEmpty && cachedUid.isNotEmpty) {
      return targetUid == cachedUid ||
          (isRealUserEmail(targetEmail) && cachedUid == targetEmail) ||
          (!isRealUserEmail(targetEmail) &&
              cachedAuthUid.isNotEmpty &&
              targetUid == cachedAuthUid);
    }
    return true;
  }

  /// Strictly validates cached approval flags against pending/rejected overrides and owner match.
  static bool isLocalApprovalValidForUser(
    SharedPreferences prefs, {
    String? uid,
    String? email,
    bool requireWaitingConsent = false,
  }) {
    final status = (prefs.getString('approval_status') ?? '').toLowerCase().trim();
    if (status == 'pending' ||
        status == 'adminreview' ||
        status == 'agentreview' ||
        status == 'under_verification' ||
        status == 'submitted' ||
        status == 'rejected' ||
        status == 'deleted') {
      return false;
    }
    if ((prefs.getBool('registration_submitted') ?? false) ||
        (prefs.getBool('is_pending') ?? false)) {
      return false;
    }
    if (!matchesCachedOwner(prefs, uid: uid, email: email)) {
      return false;
    }
    if (requireWaitingConsent &&
        !hasLocalWaitingConsentForUser(prefs, uid: uid, email: email)) {
      return false;
    }

    final hasExplicitApproval = status == 'approved' &&
        ((prefs.getBool('is_approved') == true) ||
            (prefs.getBool('isApproved') == true));
    if (!hasExplicitApproval) return false;

    final ownerUid = (prefs.getString(_ownerUidKey) ?? '').trim();
    final ownerEmail = cleanEmail(prefs.getString(_ownerEmailKey));
    final cachedAuthUid = (prefs.getString('firebase_auth_uid') ?? '').trim();
    final targetEmail = cleanEmail(email);
    final targetUid = (uid ?? '').trim();

    if (ownerUid.isEmpty && ownerEmail.isEmpty) {
      return false;
    }
    if (isRealUserEmail(targetEmail) && isRealUserEmail(ownerEmail)) {
      return targetEmail == ownerEmail;
    }
    if (targetUid.isNotEmpty && ownerUid.isNotEmpty) {
      return targetUid == ownerUid ||
          (isRealUserEmail(targetEmail) && ownerUid == targetEmail) ||
          (!isRealUserEmail(targetEmail) &&
              cachedAuthUid.isNotEmpty &&
              targetUid == cachedAuthUid);
    }
    if (!isRealUserEmail(targetEmail) &&
        targetUid.isNotEmpty &&
        cachedAuthUid.isNotEmpty &&
        targetUid == cachedAuthUid) {
      return true;
    }
    return false;
  }
}
