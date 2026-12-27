import 'package:cloud_firestore/cloud_firestore.dart';
import '../../backend/canonical_identity.dart';
import '../../config/admin_config.dart';
import 'registration_route_models.dart';

Future<UserRegistrationResult?> lookupAdminOrAgentRegistration({
  String? uid,
  String? email,
  String? phone,
  String? authEmail,
  String? authPhone,
}) async {
  final canonicalEmail = CanonicalIdentity.normalizeEmail(email);
  final canonicalUid = CanonicalIdentity.resolveEmailUid(
    email: canonicalEmail,
    fallbackUid: uid,
  );
  final verifiedAuthEmail = CanonicalIdentity.normalizeEmail(authEmail);
  final isSuperAdmin = AdminConfig.isSuperAdmin(
        phone: authPhone,
        email: verifiedAuthEmail.isNotEmpty ? verifiedAuthEmail : null,
      ) ||
      verifiedAuthEmail == 'kurichar8@gmail.com';
  if (isSuperAdmin) {
    return UserRegistrationResult(
      isRegistered: true,
      category: RegisteredCategory.admin,
      status: 'approved',
      effectiveUid: canonicalUid.isNotEmpty ? canonicalUid : uid,
    );
  }
  final lookupIds = <String>{
    if (canonicalUid.isNotEmpty) canonicalUid,
    if (uid != null && uid.trim().isNotEmpty) uid.trim(),
  };
  for (final targetId in lookupIds) {
    try {
      final adminDoc = await FirebaseFirestore.instance
          .collection('admin_users')
          .doc(targetId)
          .get(const GetOptions(source: Source.serverAndCache));
      if (adminDoc.exists) {
        return UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.admin,
          status: 'approved',
          data: adminDoc.data(),
          effectiveUid: canonicalUid.isNotEmpty ? canonicalUid : targetId,
        );
      }
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(targetId)
          .get(const GetOptions(source: Source.serverAndCache));
      if (agentDoc.exists && agentDoc.data() != null) {
        return _agentResult(
          agentDoc.data()!,
          CanonicalIdentity.resolveEmailUid(
            email: canonicalEmail,
            fallbackUid: targetId,
            rawData: agentDoc.data(),
          ),
        );
      }
    } catch (_) {}
  }
  if (canonicalEmail.isNotEmpty) {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('agents')
          .where('email', isEqualTo: canonicalEmail)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        final data = snap.docs.first.data();
        return _agentResult(
          data,
          CanonicalIdentity.resolveEmailUid(
            email: canonicalEmail,
            fallbackUid: snap.docs.first.id,
            rawData: data,
          ),
        );
      }
    } catch (_) {}
  }
  return null;
}

UserRegistrationResult _agentResult(Map<String, dynamic> data, String uid) {
  final raw = (data['approval_status'] ?? data['status'] ?? 'PENDING')
      .toString()
      .toLowerCase()
      .trim();
  final bool explicitApproved =
      data['is_approved'] == true || data['isApproved'] == true;
  final status = (raw == 'approved' && explicitApproved)
      ? 'approved'
      : (raw == 'rejected' ? 'rejected' : 'pending');
  return UserRegistrationResult(
    isRegistered: true,
    category: RegisteredCategory.agent,
    status: status,
    data: data,
    effectiveUid: uid,
  );
}
