import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import '../utils/photo_helper.dart';
import '../widgets/watermarked_image.dart';
import '../services/local_cache_service.dart';
import 'canonical_identity.dart';

/// Canonical backend repository for Admin approval, rejection, email_lookup sync, and photo cleanup.
class CanonicalApprovalRepository {
  CanonicalApprovalRepository._();

  static Future<void> syncEmailLookup({
    required FirebaseFirestore db,
    required String uid,
    required String? email,
    required Map<String, dynamic> fields,
    String? authUid,
  }) async {
    final cleanEmail = CanonicalIdentity.normalizeEmail(email);
    final canonicalUid =
        CanonicalIdentity.isRealEmail(cleanEmail) ? cleanEmail : uid.trim();
    final rawAuthUid = (authUid ?? uid).trim();
    if (cleanEmail.isEmpty || canonicalUid.isEmpty) return;
    try {
      await db.collection('email_lookup').doc(cleanEmail).set(
        {
          'uid': canonicalUid,
          'email': cleanEmail,
          'email_uid': cleanEmail,
          if (rawAuthUid.isNotEmpty && rawAuthUid != cleanEmail)
            'auth_uid': rawAuthUid,
          ...fields,
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  static Future<bool> approveProfile({
    required UserProfile profile,
    String? overrideEmail,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final cleanEmail =
          CanonicalIdentity.normalizeEmail(overrideEmail ?? profile.email);
      final targetIds = await _resolveTargetIds(db, profile, cleanEmail);
      final existingDocs = await _readDocs(db, targetIds);
      final httpsPhoto = _resolveHttpsPhoto(profile, existingDocs);
      final canonicalEmailUid = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: profile.id,
        rawData: profile.rawProfileData,
      );

      final payload = <String, dynamic>{
        'approval_status': 'APPROVED',
        'account_status': 'APPROVED',
        'registration_status': 'APPROVED',
        'status': 'APPROVED',
        'verification_status': 'approved',
        'is_approved': true,
        'isApproved': true,
        'admin_approved': true,
        'approved': true,
        'is_verified': true,
        'verified': true,
        'is_active': true,
        'is_deleted': false,
        'is_rejected': false,
        'is_blocked': false,
        'isBlocked': false,
        'is_banned': false,
        'isBanned': false,
        'screenMode': FieldValue.delete(),
        'screen_mode': FieldValue.delete(),
        'current_screen': FieldValue.delete(),
        'app_screen_override': FieldValue.delete(),
        'mode': FieldValue.delete(),
        'user_mode': FieldValue.delete(),
        if (CanonicalIdentity.isRealEmail(canonicalEmailUid)) ...{
          'id': canonicalEmailUid,
          'uid': canonicalEmailUid,
          'user_id': canonicalEmailUid,
          'email_uid': canonicalEmailUid,
        } else if (canonicalEmailUid.isNotEmpty) ...{
          'email_uid': canonicalEmailUid,
        },
        if (cleanEmail.isNotEmpty) 'email': cleanEmail,
        if (httpsPhoto.isNotEmpty) ...{
          'photo_url': httpsPhoto,
          'photoUrl': httpsPhoto,
          'imageUrl': httpsPhoto,
          'image_url': httpsPhoto,
          'profile_photo_url': httpsPhoto,
          'profilePhotoUrl': httpsPhoto,
          'profile_photo': httpsPhoto,
          'profilePhoto': httpsPhoto,
          'photo_review_status': 'approved',
          'photo_moderation_status': 'approved',
          'photo_status': 'approved',
        },
        'approved_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

      await _writeAcrossCollections(db, targetIds, payload);
      for (final id in targetIds) {
        MockData().adminApproveProfile(id);
        await LocalCacheService.instance.unmarkProfileDeleted(id);
      }
      final rawAuthUid =
          (profile.rawProfileData?['auth_uid'] ?? '').toString().trim();
      await syncEmailLookup(
        db: db,
        uid: canonicalEmailUid.isNotEmpty ? canonicalEmailUid : profile.id,
        authUid: rawAuthUid.isNotEmpty ? rawAuthUid : profile.id,
        email: cleanEmail,
        fields: {
          'approval_status': 'APPROVED',
          'is_approved': true,
          'is_verified': true
        },
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_guest_profiles');
      WatermarkedImage.clearWebImageCache();
      return true;
    } catch (e) {
      debugPrint('[CanonicalApprovalRepository] approve error: $e');
      return false;
    }
  }

  static Future<bool> rejectProfile({
    required UserProfile profile,
    String? docId,
    required String reason,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final cleanEmail = CanonicalIdentity.normalizeEmail(profile.email);
      final canonicalEmailUid = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: docId ?? profile.id,
        rawData: profile.rawProfileData,
      );
      final targetIds = await _resolveTargetIds(
        db,
        profile,
        cleanEmail,
        extraDocId: docId,
      );
      final payload = <String, dynamic>{
        'status': 'rejected',
        'isApproved': false,
        'is_approved': false,
        'admin_approved': false,
        'approved': false,
        'approval_status': 'rejected',
        'account_status': 'rejected',
        'registration_status': 'rejected',
        'rejection_reason': reason,
        if (CanonicalIdentity.isRealEmail(canonicalEmailUid)) ...{
          'id': canonicalEmailUid,
          'uid': canonicalEmailUid,
          'user_id': canonicalEmailUid,
          'email_uid': canonicalEmailUid,
          'email': canonicalEmailUid,
        } else if (canonicalEmailUid.isNotEmpty) ...{
          'email_uid': canonicalEmailUid,
        },
        'updated_at': FieldValue.serverTimestamp(),
      };
      await _writeAcrossCollections(db, targetIds, payload);
      for (final id in targetIds) {
        MockData().adminRejectProfile(id, reason: reason);
      }
      final rawAuthUid = (profile.rawProfileData?['auth_uid'] ?? docId ?? '')
          .toString()
          .trim();
      await syncEmailLookup(
        db: db,
        uid: canonicalEmailUid.isNotEmpty
            ? canonicalEmailUid
            : (docId ?? profile.id),
        authUid: rawAuthUid.isNotEmpty ? rawAuthUid : profile.id,
        email: cleanEmail,
        fields: {'approval_status': 'rejected', 'is_approved': false},
      );
      return true;
    } catch (e) {
      debugPrint('[CanonicalApprovalRepository] reject error: $e');
      return false;
    }
  }

  static Future<bool> deleteProfilePhoto({
    required UserProfile profile,
    String? overrideEmail,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final cleanEmail =
          CanonicalIdentity.normalizeEmail(overrideEmail ?? profile.email);
      final targetIds = await _resolveTargetIds(db, profile, cleanEmail);
      final clearPayload = <String, dynamic>{
        'photo_url': FieldValue.delete(),
        'photoUrl': '',
        'imageUrl': '',
        'image_url': '',
        'profile_photo_url': '',
        'profilePhotoUrl': '',
        'profile_photo': '',
        'profilePhoto': '',
        'additional_photos': [],
        'additionalPhotos': [],
        'photo_review_status': 'removed',
        'photo_moderation_status': 'removed',
        'photo_status': 'removed',
        'updated_at': FieldValue.serverTimestamp(),
      };
      await _writeAcrossCollections(db, targetIds, clearPayload);
      for (final id in targetIds) {
        MockData().deleteProfilePhoto(id, cleanEmail);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_guest_profiles');
      WatermarkedImage.clearWebImageCache();
      return true;
    } catch (e) {
      debugPrint('[CanonicalApprovalRepository] deletePhoto error: $e');
      return false;
    }
  }

  static Future<Set<String>> _resolveTargetIds(
    FirebaseFirestore db,
    UserProfile profile,
    String cleanEmail, {
    String? extraDocId,
  }) async {
    final raw = profile.rawProfileData ?? const <String, dynamic>{};
    final ids = <String>{
      if ((extraDocId ?? '').trim().isNotEmpty) extraDocId!.trim(),
      if (profile.id.trim().isNotEmpty) profile.id.trim(),
      if (cleanEmail.isNotEmpty) cleanEmail,
      for (final key in const ['auth_uid', 'uid', 'email_uid'])
        if ((raw[key] ?? '').toString().trim().isNotEmpty)
          raw[key].toString().trim(),
      ...await CanonicalIdentity.findMatchingDocIdsByEmail(db, cleanEmail),
    };
    return ids;
  }

  static Future<List<Map<String, dynamic>>> _readDocs(
    FirebaseFirestore db,
    Set<String> targetIds,
  ) async {
    final docs = <Map<String, dynamic>>[];
    for (final id in targetIds) {
      for (final col in CanonicalIdentity.allCollections) {
        try {
          final snap = await db.collection(col).doc(id).get();
          if (snap.exists && snap.data() != null) docs.add(snap.data()!);
        } catch (_) {}
      }
    }
    return docs;
  }

  static Future<void> _writeAcrossCollections(
    FirebaseFirestore db,
    Set<String> targetIds,
    Map<String, dynamic> payload,
  ) async {
    final writeCount =
        targetIds.length * CanonicalIdentity.allCollections.length;
    if (writeCount == 0) {
      throw StateError('Approval sync has no target documents to update.');
    }
    if (writeCount > 500) {
      throw StateError(
        'Approval sync requires $writeCount writes; Firestore batches support at most 500. No approval documents were changed.',
      );
    }

    final batch = db.batch();
    for (final id in targetIds) {
      for (final col in CanonicalIdentity.allCollections) {
        batch.set(
          db.collection(col).doc(id),
          payload,
          SetOptions(merge: true),
        );
      }
    }
    await batch.commit();
  }

  static String _resolveHttpsPhoto(
    UserProfile profile,
    List<Map<String, dynamic>> docs,
  ) {
    final direct =
        getSafePhotoUrl(profile, rawProfileData: profile.rawProfileData);
    if (direct.startsWith('https://')) return direct;
    for (final doc in docs) {
      final candidate = getSafePhotoUrl(doc);
      if (candidate.startsWith('https://')) return candidate;
    }
    return '';
  }
}
