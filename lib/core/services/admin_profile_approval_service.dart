import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import '../utils/photo_helper.dart';
import '../widgets/watermarked_image.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';

/// Handles Admin approval across normalized email and UID records in Firestore.
class AdminProfileApprovalService {
  static String _resolveHttpsPhoto(UserProfile profile, List<Map<String, dynamic>> docs) {
    final direct = getSafePhotoUrl(profile, rawProfileData: profile.rawProfileData);
    if (direct.startsWith('https://')) return direct;
    for (final doc in docs) {
      final candidate = getSafePhotoUrl(doc);
      if (candidate.startsWith('https://')) return candidate;
    }
    return '';
  }

  static Future<void> syncEmailLookup({
    required FirebaseFirestore db,
    required String uid,
    required String? email,
    required Map<String, dynamic> fields,
  }) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);
    if (cleanEmail.isEmpty || uid.isEmpty) return;
    try {
      await db.collection('email_lookup').doc(cleanEmail).set(
        {'uid': uid, 'email': cleanEmail, ...fields},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  static Future<bool> approveProfile({required UserProfile profile, String? overrideEmail}) async {
    try {
      final db = FirebaseFirestore.instance;
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(overrideEmail ?? profile.email);
      final targetIds = <String>{
        if (profile.id.trim().isNotEmpty) profile.id.trim(),
        ...await ProfileEmailLookupHelper.findMatchingDocIdsByEmail(db, cleanEmail),
      };

      final existingDocs = <Map<String, dynamic>>[];
      for (final id in targetIds) {
        for (final col in ProfileEmailLookupHelper.profileCollections) {
          try {
            final snap = await db.collection(col).doc(id).get();
            if (snap.exists && snap.data() != null) existingDocs.add(snap.data()!);
          } catch (_) {}
        }
      }

      final httpsPhoto = _resolveHttpsPhoto(profile, existingDocs);
      final payload = <String, dynamic>{
        'approval_status': 'APPROVED', 'account_status': 'APPROVED',
        'registration_status': 'APPROVED', 'status': 'APPROVED',
        'verification_status': 'approved',
        'is_approved': true, 'isApproved': true, 'is_verified': true,
        'verified': true, 'admin_approved': true, 'approved': true,
        'is_active': true, 'is_deleted': false,
        if (cleanEmail.isNotEmpty) 'email': cleanEmail,
        if (httpsPhoto.isNotEmpty) ...{
          'photo_url': httpsPhoto, 'photoUrl': httpsPhoto,
          'imageUrl': httpsPhoto, 'image_url': httpsPhoto,
          'profile_photo_url': httpsPhoto, 'profilePhotoUrl': httpsPhoto,
          'profile_photo': httpsPhoto, 'profilePhoto': httpsPhoto,
          'photo_review_status': 'approved',
          'photo_moderation_status': 'approved',
          'photo_status': 'approved',
        },
        'approved_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

      for (final id in targetIds) {
        for (final col in ProfileEmailLookupHelper.profileCollections) {
          try { await db.collection(col).doc(id).set(payload, SetOptions(merge: true)); }
          catch (e) { debugPrint('[AdminApprove] $col/$id notice: $e'); }
        }
        MockData().adminApproveProfile(id);
        await LocalCacheService.instance.unmarkProfileDeleted(id);
      }
      await syncEmailLookup(
        db: db, uid: profile.id.trim(), email: cleanEmail,
        fields: {'approval_status': 'APPROVED', 'is_approved': true, 'is_verified': true},
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_guest_profiles');
      WatermarkedImage.clearWebImageCache();
      return true;
    } catch (e) {
      debugPrint('[AdminApprove] error: $e');
      return false;
    }
  }

  static Future<bool> deleteProfilePhoto({required UserProfile profile, String? overrideEmail}) async {
    try {
      final db = FirebaseFirestore.instance;
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(overrideEmail ?? profile.email);
      final targetIds = <String>{
        if (profile.id.trim().isNotEmpty) profile.id.trim(),
        ...await ProfileEmailLookupHelper.findMatchingDocIdsByEmail(db, cleanEmail),
      };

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

      for (final id in targetIds) {
        for (final col in ProfileEmailLookupHelper.profileCollections) {
          try {
            await db.collection(col).doc(id).set(clearPayload, SetOptions(merge: true));
          } catch (e) {
            debugPrint('[AdminDeletePhoto] $col/$id notice: $e');
          }
        }
        MockData().deleteProfilePhoto(id, cleanEmail);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_guest_profiles');
      WatermarkedImage.clearWebImageCache();
      return true;
    } catch (e) {
      debugPrint('[AdminDeletePhoto] error: $e');
      return false;
    }
  }
}
