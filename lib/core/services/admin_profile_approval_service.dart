import 'package:cloud_firestore/cloud_firestore.dart';
import '../backend/canonical_approval_repository.dart';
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
}
