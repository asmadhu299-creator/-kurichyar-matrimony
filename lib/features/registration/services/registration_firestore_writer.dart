import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/backend/canonical_profile_writer.dart';

typedef RegistrationWriteResult = ProfileWriteResult;

/// Registration submission writer backed by [CanonicalProfileWriter].
class RegistrationFirestoreWriter {
  static Future<RegistrationWriteResult> writePendingProfile({
    required FirebaseFirestore db,
    required Map<String, dynamic> profileData,
    required String primaryEmailUid,
    required String authUid,
    String? ftUid,
    Map<String, dynamic>? ftData,
  }) =>
      CanonicalProfileWriter.submitPendingProfile(
        db: db,
        profileData: profileData,
        primaryEmailUid: primaryEmailUid,
        authUid: authUid,
        ftUid: ftUid,
        ftData: ftData,
      );
}
