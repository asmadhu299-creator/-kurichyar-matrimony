import 'package:cloud_firestore/cloud_firestore.dart';

/// Email normalization, status evaluation, and multi-collection lookup helpers.
class ProfileEmailLookupHelper {
  static const List<String> profileCollections = [
    'kurichiyar_profiles',
    'users',
    'profiles',
    'approved_emails',
    'email_lookup',
    'approvals',
  ];

  static String normalizeEmail(String? email) =>
      (email ?? '').toLowerCase().trim();

  static bool isApprovedMap(Map<String, dynamic> data) {
    if (isDeletedMap(data)) return false;

    // Check if user is explicitly blocked or banned
    final bool isBlockedOrBanned = data['is_blocked'] == true ||
        data['isBlocked'] == true ||
        data['is_banned'] == true ||
        data['isBanned'] == true;
    if (isBlockedOrBanned) return false;

    // Check screen mode fields set by Admin App (Main, Pending, Guest, Blocked)
    final rawScreenMode = (data['screenMode'] ??
            data['screen_mode'] ??
            data['current_screen'] ??
            data['app_screen_override'] ??
            data['mode'] ??
            data['user_mode'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();

    if (rawScreenMode == 'main' ||
        rawScreenMode == 'main_screen' ||
        rawScreenMode == 'approved' ||
        rawScreenMode == 'home') {
      return true;
    }

    if (rawScreenMode == 'pending' ||
        rawScreenMode == 'guest' ||
        rawScreenMode == 'blocked') {
      if (rawScreenMode == 'blocked') return false;
      if (rawScreenMode == 'guest') return false;
    }

    final rawApproval = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['account_status'] ??
            data['accountStatus'] ??
            data['status'] ??
            data['registration_status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();

    if (rawApproval == 'pending' ||
        rawApproval == 'adminreview' ||
        rawApproval == 'agentreview' ||
        rawApproval == 'under_verification' ||
        rawApproval == 'submitted' ||
        rawApproval == 'incomplete' ||
        rawApproval == 'rejected') {
      return false;
    }

    final bool flag = data['isApproved'] == true ||
        data['isApproved']?.toString().toLowerCase() == 'true' ||
        data['isApproved'] == 1 ||
        data['is_approved'] == true ||
        data['is_approved']?.toString().toLowerCase() == 'true' ||
        data['is_approved'] == 1 ||
        data['admin_approved'] == true ||
        data['approved'] == true ||
        data['verified'] == true;

    if (flag) return true;

    return rawApproval == 'approved' ||
        rawApproval == 'verified' ||
        rawApproval == 'live' ||
        rawApproval == 'active' ||
        rawApproval == 'main';
  }

  static bool isDeletedMap(Map<String, dynamic> data) {
    final raw = (data['approval_status'] ??
            data['account_status'] ??
            data['status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    return data['is_deleted'] == true ||
        data['isDeleted'] == true ||
        raw == 'deleted' ||
        raw == 'deleted_by_admin';
  }

  static Future<Set<String>> findMatchingDocIdsByEmail(
    FirebaseFirestore db,
    String? rawEmail, {
    List<String> collections = profileCollections,
  }) async {
    final cleanEmail = normalizeEmail(rawEmail);
    final rawTrimmed = (rawEmail ?? '').trim();
    final ids = <String>{};
    if (cleanEmail.isEmpty) return ids;

    final queries = <String>{cleanEmail, if (rawTrimmed.isNotEmpty) rawTrimmed};
    try {
      final idx = await db.collection('email_lookup').doc(cleanEmail).get();
      final mappedUid = idx.data()?['uid']?.toString().trim() ?? '';
      if (mappedUid.isNotEmpty) ids.add(mappedUid);
    } catch (_) {}

    for (final col in collections) {
      for (final candidate in queries) {
        try {
          final snap = await db
              .collection(col)
              .where('email', isEqualTo: candidate)
              .get();
          for (final doc in snap.docs) {
            ids.add(doc.id);
          }
        } catch (_) {}
      }
    }
    return ids;
  }
}
