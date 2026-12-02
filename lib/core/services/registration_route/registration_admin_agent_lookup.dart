import 'package:cloud_firestore/cloud_firestore.dart';
import '../../config/admin_config.dart';
import 'registration_route_models.dart';

Future<UserRegistrationResult?> lookupAdminOrAgentRegistration({
  String? uid,
  String? email,
  String? phone,
}) async {
  final isSuperAdmin = AdminConfig.isSuperAdmin(phone: phone, email: email) ||
      email?.toLowerCase() == 'kuricha8@gmail.com';
  if (isSuperAdmin) {
    return UserRegistrationResult(
      isRegistered: true,
      category: RegisteredCategory.admin,
      status: 'approved',
      effectiveUid: uid,
    );
  }
  if (uid != null && uid.isNotEmpty) {
    try {
      final adminDoc = await FirebaseFirestore.instance
          .collection('admin_users')
          .doc(uid)
          .get(const GetOptions(source: Source.serverAndCache));
      if (adminDoc.exists) {
        return UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.admin,
          status: 'approved',
          data: adminDoc.data(),
          effectiveUid: uid,
        );
      }
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(uid)
          .get(const GetOptions(source: Source.serverAndCache));
      if (agentDoc.exists && agentDoc.data() != null) {
        return _agentResult(agentDoc.data()!, uid);
      }
    } catch (_) {}
  }
  if (email != null && email.isNotEmpty) {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('agents')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        return _agentResult(snap.docs.first.data(), snap.docs.first.id);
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
  final status =
      raw == 'approved' ? 'approved' : (raw == 'rejected' ? 'rejected' : 'pending');
  return UserRegistrationResult(
    isRegistered: true,
    category: RegisteredCategory.agent,
    status: status,
    data: data,
    effectiveUid: uid,
  );
}
