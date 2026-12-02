import '../../../core/services/local_cache_service.dart';

bool isApprovedPublicProfile(Map<String, dynamic> p) {
  final role = (p['role'] ?? '').toString().toLowerCase();
  if (role == 'admin' || role == 'super_admin' || p['is_admin'] == true) {
    return false;
  }
  const ok = {'approved', 'active', 'live', 'verified'};
  final isApproved = p['is_approved'] == true ||
      p['is_approved']?.toString().toLowerCase() == 'true' ||
      p['isApproved'] == true ||
      p['isApproved']?.toString().toLowerCase() == 'true' ||
      ok.contains((p['registration_status'] ?? '').toString().toLowerCase()) ||
      ok.contains((p['account_status'] ?? '').toString().toLowerCase()) ||
      ok.contains((p['verification_status'] ?? '').toString().toLowerCase()) ||
      ok.contains((p['approval_status'] ?? '').toString().toLowerCase()) ||
      ok.contains((p['status'] ?? '').toString().toLowerCase());
  final isDeleted = p['is_deleted'] == true ||
      p['is_deleted']?.toString().toLowerCase() == 'true' ||
      (p['status'] ?? '').toString().toUpperCase() == 'DELETED' ||
      (p['account_status'] ?? '').toString().toUpperCase() == 'DELETED' ||
      LocalCacheService.instance.isProfileDeleted(p['id']?.toString() ?? '');
  final isBlocked =
      p['is_blocked'] == true || p['is_blocked']?.toString().toLowerCase() == 'true';
  final isBanned =
      p['is_banned'] == true || p['is_banned']?.toString().toLowerCase() == 'true';
  final isHidden = p['is_profile_hidden'] == true || p['is_hidden'] == true;
  return isApproved && !isDeleted && !isBlocked && !isBanned && !isHidden;
}
