import 'package:cloud_firestore/cloud_firestore.dart';
import '../../backend/canonical_identity.dart';
import 'registration_route_models.dart';
import 'registration_users_fallback.dart';

Future<UserRegistrationResult?> lookupMatrimonialProfile({
  String? uid,
  String? email,
  String? phone,
}) async {
  final db = FirebaseFirestore.instance;
  final canonicalEmail = CanonicalIdentity.normalizeEmail(email);
  final docIds = <String>{
    if (CanonicalIdentity.isRealEmail(canonicalEmail)) canonicalEmail,
    if (uid != null && uid.trim().isNotEmpty) uid.trim(),
  };
  for (final targetId in docIds) {
    try {
      final doc = await db
          .collection('kurichiyar_profiles')
          .doc(targetId)
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists && doc.data() != null) {
        return _matrimonialResult(doc.data()!, targetId, emailHint: canonicalEmail);
      }
    } catch (_) {}
  }
  if (canonicalEmail.isNotEmpty) {
    final res = await _queryMatrimonialField(db, 'email', canonicalEmail);
    if (res != null) return res;
  }
  if (phone != null && phone.isNotEmpty) {
    final res = await _queryMatrimonialField(db, 'phone', phone);
    if (res != null) return res;
  }
  for (final targetId in docIds) {
    final fallback =
        await lookupUsersCollectionFallback(db, targetId, emailHint: canonicalEmail);
    if (fallback != null) return fallback;
  }
  return null;
}

Future<UserRegistrationResult?> _queryMatrimonialField(
  FirebaseFirestore db,
  String field,
  String value,
) async {
  try {
    final snap = await db
        .collection('kurichiyar_profiles')
        .where(field, isEqualTo: value)
        .limit(1)
        .get();
    if (snap.docs.isNotEmpty) {
      return _matrimonialResult(snap.docs.first.data(), snap.docs.first.id);
    }
  } catch (_) {}
  return null;
}

UserRegistrationResult _matrimonialResult(
  Map<String, dynamic> data,
  String id, {
  String? emailHint,
}) {
  final raw = (data['approval_status'] ??
          data['approvalStatus'] ??
          data['status'] ??
          'pending')
      .toString()
      .toLowerCase()
      .trim();
  final bool approved =
      !CanonicalIdentity.isKinshipOnlyMap(data) && CanonicalIdentity.isApprovedMap(data);
  final status = approved
      ? 'approved'
      : ((raw == 'rejected' || data['is_rejected'] == true) ? 'rejected' : 'pending');
  final canonicalUid = CanonicalIdentity.resolveEmailUid(
    email: emailHint,
    fallbackUid: id,
    rawData: data,
  );
  return UserRegistrationResult(
    isRegistered: true,
    category: RegisteredCategory.matrimonial,
    status: status,
    data: data,
    effectiveUid: canonicalUid.isNotEmpty ? canonicalUid : id,
  );
}
