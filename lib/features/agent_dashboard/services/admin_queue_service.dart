import '../../../core/backend/canonical_admin_queue_repository.dart';
import '../../../core/models/models.dart';

/// Admin/Agent queue service delegating cleanly to [CanonicalAdminQueueRepository].
class AdminQueueService {
  static bool isUserAdmin(UserProfile? user) =>
      CanonicalAdminQueueRepository.isUserAdmin(user);

  static Future<List<UserProfile>> fetchForUser({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
    bool assumeAdmin = false,
  }) =>
      CanonicalAdminQueueRepository.fetchQueue(
        user: user,
        forwardedOnly: forwardedOnly,
        includeAll: includeAll,
        assumeAdmin: assumeAdmin,
      );

  static Stream<List<UserProfile>> watchForUser({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
    bool assumeAdmin = false,
  }) =>
      CanonicalAdminQueueRepository.watchQueue(
        user: user,
        forwardedOnly: forwardedOnly,
        includeAll: includeAll,
        assumeAdmin: assumeAdmin,
      );
}
