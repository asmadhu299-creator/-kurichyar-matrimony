import 'package:cloud_firestore/cloud_firestore.dart';
import '../backend/canonical_approval_repository.dart';
import '../backend/canonical_identity.dart';
import '../models/models.dart';

/// Backend facade for Admin profile approval, rejection, photo removal, and email lookup sync.
class AdminProfileApprovalService {
  static Future<void> syncEmailLookup({
    required FirebaseFirestore db,
    required String uid,
    required String? email,
    required Map<String, dynamic> fields,
    String? authUid,
  }) =>
      CanonicalApprovalRepository.syncEmailLookup(
        db: db,
        uid: uid,
        email: email,
        fields: fields,
        authUid: authUid,
      );

  static Future<bool> approveProfile({
    required UserProfile profile,
    String? overrideEmail,
  }) =>
      CanonicalApprovalRepository.approveProfile(
        profile: profile,
        overrideEmail: overrideEmail,
      );

  static Future<bool> rejectProfile({
    required UserProfile profile,
    String? docId,
    required String reason,
  }) =>
      CanonicalApprovalRepository.rejectProfile(
        profile: profile,
        docId: docId,
        reason: reason,
      );

  static Future<bool> deleteProfilePhoto({
    required UserProfile profile,
    String? overrideEmail,
  }) =>
      CanonicalApprovalRepository.deleteProfilePhoto(
        profile: profile,
        overrideEmail: overrideEmail,
      );

  static Future<bool> setLiveScreen({
    required String emailUid,
    required String targetMode,
    UserProfile? profile,
  }) async {
    final cleanOwner = CanonicalIdentity.resolveEmailUid(
      email: emailUid,
      fallbackUid: emailUid,
    );
    if (cleanOwner.isEmpty) return false;

    final db = FirebaseFirestore.instance;
    Map<String, dynamic> updatePayload = {};

    switch (targetMode.toLowerCase().trim()) {
      case 'main':
        updatePayload = {
          'live_screen': 'main',
          'approval_status': 'approved',
          'is_approved': true,
          'isApproved': true,
          'admin_approved': true,
          'approved': true,
          'is_blocked': false,
          'isBlocked': false,
          'is_banned': false,
          'isBanned': false,
          'is_rejected': false,
          'is_deleted': false,
          'updated_at': FieldValue.serverTimestamp(),
        };
        if (profile != null) {
          try {
            await approveProfile(profile: profile, overrideEmail: cleanOwner);
          } catch (_) {}
        }
        break;

      case 'pending':
        updatePayload = {
          'live_screen': 'pending',
          'approval_status': 'pending',
          'is_approved': false,
          'isApproved': false,
          'admin_approved': false,
          'approved': false,
          'is_blocked': false,
          'isBlocked': false,
          'is_banned': false,
          'isBanned': false,
          'updated_at': FieldValue.serverTimestamp(),
        };
        break;

      case 'guest':
        updatePayload = {
          'live_screen': 'guest',
          'is_blocked': false,
          'isBlocked': false,
          'updated_at': FieldValue.serverTimestamp(),
        };
        break;

      case 'blocked':
        updatePayload = {
          'live_screen': 'blocked',
          'is_blocked': true,
          'isBlocked': true,
          'is_approved': false,
          'isApproved': false,
          'approval_status': 'blocked',
          'updated_at': FieldValue.serverTimestamp(),
        };
        break;

      default:
        return false;
    }

    final collections = ['kurichiyar_profiles', 'users', 'profiles'];
    for (final col in collections) {
      try {
        await db.collection(col).doc(cleanOwner).set(
          updatePayload,
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return true;
  }

  static Future<bool> updateCuratedMatchUids({
    required String emailUid,
    required List<String> curatedMatchUids,
  }) async {
    final cleanOwner = CanonicalIdentity.resolveEmailUid(
      email: emailUid,
      fallbackUid: emailUid,
    );
    if (cleanOwner.isEmpty) return false;

    final normalizedList = curatedMatchUids
        .map((s) => CanonicalIdentity.normalizeEmail(s).isNotEmpty
            ? CanonicalIdentity.normalizeEmail(s)
            : s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    final db = FirebaseFirestore.instance;
    final collections = ['kurichiyar_profiles', 'users', 'profiles'];
    for (final col in collections) {
      try {
        await db.collection(col).doc(cleanOwner).set(
          {
            'curated_match_uids': normalizedList,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return true;
  }

  static Future<bool> updatePhotoAllowedUids({
    required String emailUid,
    required List<String> photoAllowedUids,
  }) async {
    final cleanOwner = CanonicalIdentity.resolveEmailUid(
      email: emailUid,
      fallbackUid: emailUid,
    );
    if (cleanOwner.isEmpty) return false;

    final normalizedList = photoAllowedUids
        .map((s) => CanonicalIdentity.normalizeEmail(s).isNotEmpty
            ? CanonicalIdentity.normalizeEmail(s)
            : s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    final db = FirebaseFirestore.instance;
    final collections = ['kurichiyar_profiles', 'users', 'profiles'];
    for (final col in collections) {
      try {
        await db.collection(col).doc(cleanOwner).set(
          {
            'photo_allowed_uids': normalizedList,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return true;
  }

  static Future<bool> setVisibilityMode({
    required String emailUid,
    required String mode,
  }) async {
    final cleanOwner = CanonicalIdentity.resolveEmailUid(
      email: emailUid,
      fallbackUid: emailUid,
    );
    if (cleanOwner.isEmpty) return false;

    final db = FirebaseFirestore.instance;
    final collections = ['kurichiyar_profiles', 'users', 'profiles'];
    for (final col in collections) {
      try {
        await db.collection(col).doc(cleanOwner).set(
          {
            'visibility_mode': mode,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return true;
  }

  static Future<bool> updateAllowedViewerUids({
    required String emailUid,
    required List<String> allowedViewerUids,
  }) async {
    final cleanOwner = CanonicalIdentity.resolveEmailUid(
      email: emailUid,
      fallbackUid: emailUid,
    );
    if (cleanOwner.isEmpty) return false;

    final normalizedList = allowedViewerUids
        .map((s) => CanonicalIdentity.normalizeEmail(s).isNotEmpty
            ? CanonicalIdentity.normalizeEmail(s)
            : s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    final db = FirebaseFirestore.instance;
    final collections = ['kurichiyar_profiles', 'users', 'profiles'];
    for (final col in collections) {
      try {
        await db.collection(col).doc(cleanOwner).set(
          {
            'allowed_viewer_uids': normalizedList,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return true;
  }
}
