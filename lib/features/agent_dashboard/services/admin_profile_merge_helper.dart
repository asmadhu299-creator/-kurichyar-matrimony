import '../../../core/models/models.dart';
import '../../../core/models/profile/user_profile_parse_helpers.dart';
import '../../../core/services/fcm_token_sync_helper.dart';
import '../../../core/services/profile_email_lookup_helper.dart';

/// Merges old and new Firestore profile records by normalized email / UID without dropping valid members.
class AdminProfileMergeHelper {
  static bool shouldSkipAdminDoc(Map<String, dynamic> row) {
    final role = (row['role'] ?? '').toString().toLowerCase().trim();
    if (ProfileEmailLookupHelper.isDeletedMap(row) ||
        UserProfileParseHelpers.parseBool(row['is_admin']) ||
        UserProfileParseHelpers.parseBool(row['isAdmin']) ||
        role == 'admin' ||
        role == 'super_admin') {
      return true;
    }
    final bestName = UserProfileParseHelpers.extractBestName(row);
    final email = UserProfileParseHelpers.extractNormalizedEmail(row);
    final phone = (row['phone'] ?? row['mobile'] ?? row['guardian_phone'] ?? '').toString().trim();
    if (row['is_draft'] == true && bestName == 'അംഗം' && phone.isEmpty && email.isEmpty) return true;
    return bestName == 'അംഗം' && email.isEmpty && phone.isEmpty;
  }

  static bool _isMeaningful(dynamic v) {
    if (v == null) return false;
    if (v is String) {
      final t = v.trim();
      return t.isNotEmpty && t.toLowerCase() != 'null' && t.toLowerCase() != 'unknown';
    }
    if (v is Iterable || v is Map) return (v as dynamic).isNotEmpty as bool;
    return true;
  }

  static Map<String, dynamic> mergeTwoMaps(Map<String, dynamic> base, Map<String, dynamic> incoming) {
    final merged = Map<String, dynamic>.from(base);
    incoming.forEach((key, value) {
      if (!_isMeaningful(value)) return;
      final existing = merged[key];
      if (!_isMeaningful(existing) || (key == 'id' && existing.toString().trim().isEmpty)) {
        merged[key] = value;
      } else if ((key == 'is_approved' || key == 'isApproved' || key == 'admin_approved') && value == true) {
        merged[key] = true;
      } else if ((key == 'approval_status' || key == 'account_status' || key == 'status') &&
          value.toString().toUpperCase().trim() == 'APPROVED') {
        merged[key] = value;
      }
    });
    return merged;
  }

  static List<UserProfile> mergeAndParseDocs(
    List<Map<String, dynamic>> rawDocs, {
    Map<String, String> uidToEmail = const {},
  }) {
    final byKey = <String, Map<String, dynamic>>{};
    for (final raw in rawDocs) {
      final row = Map<String, dynamic>.from(raw);
      if (shouldSkipAdminDoc(row)) continue;
      final docId = (row['id'] ?? '').toString().trim();
      var cleanEmail = UserProfileParseHelpers.extractNormalizedEmail(row);
      if (cleanEmail.isEmpty && docId.isNotEmpty) {
        cleanEmail = uidToEmail[docId] ?? '';
        if (cleanEmail.isNotEmpty) row['email'] = cleanEmail;
      }
      final dedupKey = cleanEmail.isNotEmpty ? 'email:$cleanEmail' : 'id:$docId';
      byKey[dedupKey] = byKey.containsKey(dedupKey) ? mergeTwoMaps(byKey[dedupKey]!, row) : row;
    }
    return [
      for (final row in byKey.values)
        if (!FcmTokenSyncHelper.isFcmOnlyStub(row)) parseSafely(row),
    ];
  }

  static UserProfile parseSafely(Map<String, dynamic> row) {
    try {
      return UserProfile.fromMap(row);
    } catch (_) {
      final cleanEmail = UserProfileParseHelpers.extractNormalizedEmail(row);
      final id = (row['id'] ?? row['uid'] ?? '').toString().trim();
      return UserProfile(
        id: id.isNotEmpty ? id : cleanEmail,
        email: cleanEmail,
        name: UserProfileParseHelpers.extractBestName(row),
        age: int.tryParse((row['age'] ?? '').toString()) ?? 21,
        photoUrl: (row['photo_url'] ?? row['photoUrl'] ?? '').toString(),
        rawProfileData: row,
        gender: (row['gender'] ?? '').toString().toLowerCase() == 'female' ? Gender.female : Gender.male,
        maritalStatus: MaritalStatus.first,
        accountStatusDetails: UserAccountStatus(
          accountStatus: UserProfileParseHelpers.parseAccountStatusSafe(row),
          approvalStatus: row['approval_status']?.toString(),
          rawIsApproved: UserProfileParseHelpers.parseBool(row['is_approved'] ?? row['isApproved']),
        ),
      );
    }
  }
}
