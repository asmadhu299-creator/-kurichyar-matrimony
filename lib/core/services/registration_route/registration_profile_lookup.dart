import 'package:cloud_firestore/cloud_firestore.dart';
import 'registration_route_models.dart';
import 'registration_users_fallback.dart';

Future<UserRegistrationResult?> lookupMatrimonialProfile({
  String? uid,
  String? email,
  String? phone,
}) async {
  final db = FirebaseFirestore.instance;
  if (uid != null && uid.isNotEmpty) {
    try {
      final doc = await db
          .collection('kurichiyar_profiles')
          .doc(uid)
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists && doc.data() != null) {
        return _matrimonialResult(doc.data()!, uid);
      }
    } catch (_) {}
  }
  if (email != null && email.isNotEmpty) {
    final res = await _queryMatrimonialField(db, 'email', email);
    if (res != null) return res;
  }
  if (phone != null && phone.isNotEmpty) {
    final res = await _queryMatrimonialField(db, 'phone', phone);
    if (res != null) return res;
  }
  if (uid != null && uid.isNotEmpty) {
    return lookupUsersCollectionFallback(db, uid);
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

UserRegistrationResult _matrimonialResult(Map<String, dynamic> data, String id) {
  final raw = (data['approval_status'] ??
          data['approvalStatus'] ??
          data['status'] ??
          'pending')
      .toString()
      .toLowerCase()
      .trim();
  final status = (raw == 'approved' || raw == 'live')
      ? 'approved'
      : (raw == 'rejected' ? 'rejected' : 'pending');
  return UserRegistrationResult(
    isRegistered: true,
    category: RegisteredCategory.matrimonial,
    status: status,
    data: data,
    effectiveUid: id,
  );
}
