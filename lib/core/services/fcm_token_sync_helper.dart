import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'profile_email_lookup_helper.dart';
import '../backend/canonical_identity.dart';

/// Persists FCM tokens safely on existing profile docs and `fcm_tokens` without creating ghost stubs.
class FcmTokenSyncHelper {
  static const List<String> profileCollections = [
    'kurichiyar_profiles',
    'users',
    'profiles'
  ];
  static const Set<String> _stubKeys = {
    'id',
    '_id',
    'uid',
    'user_id',
    'userId',
    'email',
    'email_uid',
    'auth_uid',
    '_col',
    '_docId',
    'fcm_token',
    'fcmToken',
    'fcm_device_token',
    'token',
    'updated_at',
    'updatedAt',
    'created_at',
    'createdAt',
  };

  static bool isFcmOnlyStub(Map<String, dynamic> data) {
    if (data.isEmpty) return true;
    return data.keys.every((k) => _stubKeys.contains(k));
  }

  static Future<void> persistFcmTokenSafely({
    required FirebaseFirestore db,
    required String token,
    required String fallbackUserId,
  }) async {
    final authUser = FirebaseAuth.instance.currentUser;
    if (authUser != null && authUser.isAnonymous) return;

    final fallbackId = fallbackUserId.trim();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      CanonicalIdentity.isRealEmail(authUser?.email)
          ? authUser?.email
          : fallbackId,
    );
    final effectiveUid = CanonicalIdentity.resolveEmailUid(
      email: cleanEmail,
      fallbackUid: fallbackId,
    );
    final targetIds = <String>{
      if (effectiveUid.isNotEmpty) effectiveUid,
      if (cleanEmail.isNotEmpty) cleanEmail,
    };
    if (targetIds.isEmpty) return;

    final tokenPayload = <String, dynamic>{
      'fcm_token': token,
      'fcmToken': token,
      if (cleanEmail.isNotEmpty) 'email': cleanEmail,
      if (effectiveUid.isNotEmpty) 'uid': effectiveUid,
      'updated_at': FieldValue.serverTimestamp(),
    };

    for (final col in [
      'fcm_tokens',
      if (cleanEmail.isNotEmpty) 'email_lookup'
    ]) {
      for (final id in (col == 'email_lookup' ? {cleanEmail} : targetIds)) {
        try {
          await db
              .collection(col)
              .doc(id)
              .set(tokenPayload, SetOptions(merge: true));
        } catch (_) {}
      }
    }

    for (final col in profileCollections) {
      for (final docId in targetIds) {
        try {
          final snap = await db.collection(col).doc(docId).get();
          if (snap.exists) {
            await snap.reference.set(tokenPayload, SetOptions(merge: true));
          }
        } catch (_) {}
      }
      if (cleanEmail.isNotEmpty) {
        try {
          final q = await db
              .collection(col)
              .where('email', isEqualTo: cleanEmail)
              .limit(5)
              .get();
          for (final doc in q.docs) {
            await doc.reference.set(tokenPayload, SetOptions(merge: true));
          }
        } catch (_) {}
      }
    }
  }

  static Future<String?> lookupTokenFromTokensAndLookup(
    FirebaseFirestore db,
    Set<String> targetDocIds,
    String cleanEmail,
  ) async {
    for (final col in ['fcm_tokens', 'email_lookup']) {
      final ids = col == 'email_lookup'
          ? {if (cleanEmail.isNotEmpty) cleanEmail}
          : targetDocIds;
      for (final id in ids) {
        try {
          final doc = await db.collection(col).doc(id).get();
          final d = doc.data();
          final token = (d?['fcm_token'] ?? d?['fcmToken'] ?? d?['token'])
                  ?.toString()
                  .trim() ??
              '';
          if (token.isNotEmpty) return token;
        } catch (_) {}
      }
    }
    return null;
  }
}
