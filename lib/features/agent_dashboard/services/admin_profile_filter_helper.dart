import '../../../core/backend/canonical_admin_queue_repository.dart';
import '../../../core/models/models.dart';

/// Delegates Admin & Agent review queue filtering and sorting cleanly.
class AdminProfileFilterHelper {
  static bool matchesFilter(
    UserProfile p, {
    required bool isAdmin,
    String? agentCode,
    required bool forwardedOnly,
    bool includeAll = false,
  }) =>
      CanonicalAdminQueueRepository.matchesFilter(
        p,
        isAdmin: isAdmin,
        agentCode: agentCode,
        forwardedOnly: forwardedOnly,
        includeAll: includeAll,
      );

  static void sortProfiles(List<UserProfile> list) =>
      CanonicalAdminQueueRepository.sortProfiles(list);
}
