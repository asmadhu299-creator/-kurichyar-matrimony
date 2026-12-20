import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/backend/canonical_profile_writer.dart';

/// Persists Waiting Screen notice acknowledgment scoped to the user's
/// email-derived UID with timestamp. Ticking NEVER grants admin approval.
class WaitingConsentPersistenceService {
  static const String defaultBaseKey = 'waiting_platform_consent_dismissed';

  static Future<String> resolveEmailDerivedUid([
    SharedPreferences? prefsOverride,
    String? explicitEmailUid,
  ]) async {
    final prefs = prefsOverride ?? await SharedPreferences.getInstance();
    final fbUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;

    final emailCandidates = <String?>[
      explicitEmailUid,
      fbUser?.email,
      prefs.getString('pending_user_email'),
      prefs.getString('auth_user_email'),
      prefs.getString('user_email'),
      prefs.getString('email'),
    ];
    for (final raw in emailCandidates) {
      final normalized = CanonicalIdentity.normalizeEmail(raw);
      if (CanonicalIdentity.isRealEmail(normalized)) {
        return normalized;
      }
    }

    final uidCandidates = <String?>[
      explicitEmailUid,
      fbUser?.uid,
      prefs.getString('pending_user_id'),
      prefs.getString('auth_user_id'),
      prefs.getString('user_id'),
      prefs.getString('uid'),
    ];
    for (final raw in uidCandidates) {
      final trimmed = (raw ?? '').trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    return '';
  }

  static String scopedDismissKey(String baseKey, String ownerUid) =>
      ownerUid.isEmpty ? baseKey : '${baseKey}_$ownerUid';

  static String scopedTimestampKey(String baseKey, String ownerUid) =>
      ownerUid.isEmpty ? '${baseKey}_at' : '${baseKey}_at_$ownerUid';

  static Future<({bool accepted, String? timestampIso, String uid})> load({
    String baseKey = defaultBaseKey,
    String? explicitEmailUid,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final ownerUid = await resolveEmailDerivedUid(prefs, explicitEmailUid);
    if (ownerUid.isEmpty) {
      return (
        accepted: prefs.getBool(baseKey) ?? false,
        timestampIso: prefs.getString('${baseKey}_at'),
        uid: '',
      );
    }
    final scoped = prefs.getBool(scopedDismissKey(baseKey, ownerUid)) ?? false;
    final legacyMatchesOwner =
        (prefs.getString('waiting_platform_consent_uid') ?? '') == ownerUid &&
        (prefs.getBool(baseKey) ?? false);
    return (
      accepted: scoped || legacyMatchesOwner,
      timestampIso: prefs.getString(scopedTimestampKey(baseKey, ownerUid)),
      uid: ownerUid,
    );
  }

  /// Syncs remote Firestore acknowledgment into local SharedPreferences so the
  /// card stays hidden across devices and re-logins without extra writes.
  static Future<void> syncLocalFromRemote({
    String baseKey = defaultBaseKey,
    String? explicitEmailUid,
    String? timestampIso,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final ownerUid = await resolveEmailDerivedUid(prefs, explicitEmailUid);
    if (ownerUid.isEmpty) {
      await prefs.setBool(baseKey, true);
      if (timestampIso != null && timestampIso.isNotEmpty) {
        await prefs.setString('${baseKey}_at', timestampIso);
      }
      return;
    }
    await prefs.setBool(scopedDismissKey(baseKey, ownerUid), true);
    await prefs.setString('waiting_platform_consent_uid', ownerUid);
    if (timestampIso != null && timestampIso.isNotEmpty) {
      await prefs.setString(scopedTimestampKey(baseKey, ownerUid), timestampIso);
    }
  }

  /// Saves acknowledgment flag & timestamp locally + in Firestore without touching approval flags.
  static Future<String> saveAcknowledged({
    String baseKey = defaultBaseKey,
    FirebaseFirestore? dbOverride,
    DateTime? now,
    String? explicitEmailUid,
    String? authUidOverride,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final ownerUid = await resolveEmailDerivedUid(prefs, explicitEmailUid);
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final timestampIso = nowUtc.toIso8601String();

    if (ownerUid.isEmpty) {
      await prefs.setBool(baseKey, true);
      await prefs.setString('${baseKey}_at', timestampIso);
    } else {
      await prefs.setBool(scopedDismissKey(baseKey, ownerUid), true);
      await prefs.setString(scopedTimestampKey(baseKey, ownerUid), timestampIso);
      await prefs.setString('waiting_platform_consent_uid', ownerUid);
    }

    final db = dbOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    final authUid = (authUidOverride ??
            (Firebase.apps.isNotEmpty
                ? (FirebaseAuth.instance.currentUser?.uid ?? '')
                : ''))
        .trim();
    if (db == null || (ownerUid.isEmpty && authUid.isEmpty)) {
      return timestampIso;
    }

    final resolvedOwnerUid = ownerUid.isNotEmpty ? ownerUid : authUid;
    await CanonicalProfileWriter.recordWaitingConsent(
      db: db,
      emailUid: resolvedOwnerUid,
      authUid: authUid,
      timestampIso: timestampIso,
      epochMs: nowUtc.millisecondsSinceEpoch,
    );
    return timestampIso;
  }
}
