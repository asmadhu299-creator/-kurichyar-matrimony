import '../../../core/models/models.dart';

/// Filters and sorts merged member profiles cleanly for Admin and Agent queues.
class AdminProfileFilterHelper {
  static bool matchesFilter(
    UserProfile p, {
    required bool isAdmin,
    String? agentCode,
    required bool forwardedOnly,
    bool includeAll = false,
  }) {
    if (includeAll) {
      if (isAdmin) return true;
      return (agentCode ?? '').trim().isEmpty || p.agentCode == agentCode;
    }
    if (forwardedOnly) {
      final isForwardedOrApproved = p.accountStatus == AccountStatus.adminReview ||
          p.accountStatus == AccountStatus.approved ||
          p.isApproved;
      return isAdmin ? isForwardedOrApproved : (isForwardedOrApproved && p.agentCode == agentCode);
    }
    if (isAdmin) {
      return !p.isApproved &&
          p.accountStatus != AccountStatus.rejected &&
          p.accountStatus != AccountStatus.banned;
    }
    return p.accountStatus == AccountStatus.agentReview && p.agentCode == agentCode;
  }

  static void sortProfiles(List<UserProfile> list) {
    list.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final cmp = bDate.compareTo(aDate);
      if (cmp != 0) return cmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }
}
