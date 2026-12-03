import '../services/local_cache_service.dart';

/// Helper utility that strictly filters profiles for guest, public, and member views
/// so ONLY fully approved, active, and valid profiles are displayed.
class ProfileApprovalFilterHelper {
  ProfileApprovalFilterHelper._();

  /// Evaluates whether a profile raw data map is approved and eligible for display.
  static bool isApprovedPublicProfile(Map<String, dynamic> p) {
    // 1. Exclude Admin & Super Admin accounts
    final String role = (p['role'] ?? '').toString().toLowerCase();
    if (role == 'admin' || role == 'super_admin' || p['is_admin'] == true) {
      return false;
    }

    // 2. Strict Approval Status Check
    final String regStatus = (p['registration_status'] ?? '').toString().toLowerCase();
    final String accStatus = (p['account_status'] ?? '').toString().toLowerCase();
    final String verStatus = (p['verification_status'] ?? '').toString().toLowerCase();
    final String appStatus = (p['approval_status'] ?? '').toString().toLowerCase();
    final String genStatus = (p['status'] ?? '').toString().toLowerCase();

    final bool isApprovedFlag = p['is_approved'] == true ||
        p['is_approved']?.toString().toLowerCase() == 'true' ||
        p['isApproved'] == true ||
        p['isApproved']?.toString().toLowerCase() == 'true';

    final bool isApprovedStatus =
        regStatus == 'approved' || regStatus == 'active' || regStatus == 'live' ||
        accStatus == 'approved' || accStatus == 'active' || accStatus == 'live' ||
        verStatus == 'approved' || verStatus == 'verified' ||
        appStatus == 'approved' || appStatus == 'verified' ||
        genStatus == 'approved' || genStatus == 'active' || genStatus == 'live';

    if (!isApprovedFlag && !isApprovedStatus) return false;

    // 3. Exclude Deleted, Banned, Blocked, or Hidden Profiles
    final String profileId = (p['id'] ?? p['uid'] ?? '').toString();
    final bool isDeleted = p['is_deleted'] == true ||
        p['is_deleted']?.toString().toLowerCase() == 'true' ||
        genStatus == 'deleted' || accStatus == 'deleted' ||
        (profileId.isNotEmpty && LocalCacheService.instance.isProfileDeleted(profileId));

    final bool isBlocked = p['is_blocked'] == true || p['is_blocked']?.toString().toLowerCase() == 'true';
    final bool isBanned = p['is_banned'] == true || p['is_banned']?.toString().toLowerCase() == 'true';
    final bool isHidden = p['is_profile_hidden'] == true || p['is_hidden'] == true;

    if (isDeleted || isBlocked || isBanned || isHidden) return false;

    // 4. Mandatory Profile Data Validation (Name & Age)
    final String name = (p['name'] ?? p['full_name'] ?? p['fullName'] ?? '').toString().trim();
    if (name.isEmpty || name == 'Unknown' || name == 'Unknown User' || name == '—' || name == '-') {
      return false;
    }

    final int age = p['age'] is int ? p['age'] as int : int.tryParse(p['age']?.toString() ?? '') ?? 0;
    if (age < 18) return false;

    return true;
  }
}
