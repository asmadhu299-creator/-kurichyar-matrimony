import 'package:cloud_firestore/cloud_firestore.dart';

/// Email normalization, status evaluation, and multi-collection lookup helpers.
class ProfileEmailLookupHelper {
  static const List<String> profileCollections = [
    'kurichiyar_profiles',
    'users',
    'profiles',
  ];

  static String normalizeEmail(String? email) =>
      (email ?? '').toLowerCase().trim();

  static bool isApprovedMap(Map<String, dynamic> data) {
    if (isDeletedMap(data)) return false;

    final rawApproval = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['account_status'] ??
            data['accountStatus'] ??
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
        data['approved'] == true;

    if (flag) return true;

    return rawApproval == 'approved' ||
        rawApproval == 'verified' ||
        rawApproval == 'live';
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
