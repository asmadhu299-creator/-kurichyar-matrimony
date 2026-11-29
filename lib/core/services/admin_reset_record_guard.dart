import '../config/admin_config.dart';

/// Guards Admin and SuperAdmin records so test wipes never break admin login.
class AdminResetRecordGuard {
  static const Set<String> _protectedUserCollections = {
    'users',
    'kurichiyar_profiles',
    'profiles',
    'users_core',
    'agents',
  };

  static bool shouldPreserveDoc(
    String collectionName,
    String docId,
    Map<String, dynamic> data, {
    String? currentUid,
    bool preserveCurrentAdminDoc = true,
  }) {
    if (!preserveCurrentAdminDoc) return false;
    if (!_protectedUserCollections.contains(collectionName)) return false;
    if (currentUid != null && docId == currentUid) return true;

    final role = (data['role'] ?? '').toString().trim().toLowerCase();
    if (role == 'admin' || role == 'super_admin' || role == 'administrator') {
      return true;
    }
    if (data['isAdmin'] == true || data['is_admin'] == true) {
      return true;
    }

    final email = data['email']?.toString();
    final phone = (data['phone'] ??
            data['phone_number'] ??
            data['guardian_phone'] ??
            data['public_display_number'])
        ?.toString();
    return AdminConfig.isSuperAdmin(phone: phone, email: email);
  }
}
