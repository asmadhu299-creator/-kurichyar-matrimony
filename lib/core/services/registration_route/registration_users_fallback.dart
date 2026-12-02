import 'package:cloud_firestore/cloud_firestore.dart';
import 'registration_route_models.dart';

Future<UserRegistrationResult?> lookupUsersCollectionFallback(
  FirebaseFirestore db,
  String uid,
) async {
  try {
    final doc = await db
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.serverAndCache));
    if (!doc.exists || doc.data() == null) return null;
    final data = doc.data()!;
    final raw = (data['status'] ??
            data['approval_status'] ??
            data['approvalStatus'] ??
            data['registration_status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    final role = (data['role'] ?? '').toString().toLowerCase().trim();
    final isApproved = (raw == 'approved' ||
            raw == 'live' ||
            data['is_approved'] == true ||
            data['photo_approved'] == true) &&
        raw != 'pending';
    final status = raw == 'rejected'
        ? 'rejected'
        : (isApproved ? 'approved' : (raw.isNotEmpty ? 'pending' : 'unregistered'));
    if (status == 'unregistered') return null;
    final cat = role == 'agent'
        ? RegisteredCategory.agent
        : ((role == 'admin' || role == 'super_admin' || data['isAdmin'] == true)
            ? RegisteredCategory.admin
            : RegisteredCategory.matrimonial);
    return UserRegistrationResult(
      isRegistered: true,
      category: cat,
      status: status,
      data: data,
      effectiveUid: uid,
    );
  } catch (_) {
    return null;
  }
}
