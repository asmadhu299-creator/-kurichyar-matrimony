import 'package:cloud_firestore/cloud_firestore.dart';
import '../../backend/canonical_identity.dart';
import 'registration_route_models.dart';

Future<UserRegistrationResult?> lookupUsersCollectionFallback(
  FirebaseFirestore db,
  String uid, {
  String? emailHint,
}) async {
  try {
    final doc = await db
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.serverAndCache));
    if (!doc.exists || doc.data() == null) return null;
    final data = doc.data()!;
    final raw = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['account_status'] ??
            data['registration_status'] ??
            data['status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    final role = (data['role'] ?? '').toString().toLowerCase().trim();
    final isKinship = CanonicalIdentity.isKinshipOnlyMap(data);
    final isApproved = !isKinship && CanonicalIdentity.isApprovedMap(data);
    final status = (raw == 'rejected' || data['is_rejected'] == true)
        ? 'rejected'
        : (isApproved
            ? 'approved'
            : ((raw.isNotEmpty || data['is_submitted'] == true)
                ? 'pending'
                : 'unregistered'));
    if (status == 'unregistered') return null;
    final cat = role == 'agent'
        ? RegisteredCategory.agent
        : ((role == 'admin' || role == 'super_admin' || data['isAdmin'] == true)
            ? RegisteredCategory.admin
            : RegisteredCategory.matrimonial);
    final canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: emailHint,
      fallbackUid: uid,
      rawData: data,
    );
    return UserRegistrationResult(
      isRegistered: true,
      category: cat,
      status: status,
      data: data,
      effectiveUid: canonicalUid.isNotEmpty ? canonicalUid : uid,
    );
  } catch (_) {
    return null;
  }
}
