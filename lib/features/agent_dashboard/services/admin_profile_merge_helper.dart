import '../../../core/backend/canonical_admin_queue_repository.dart';
import '../../../core/models/models.dart';

/// Delegates Admin queue document deduplication and email-UID normalization cleanly.
class AdminProfileMergeHelper {
  static bool shouldSkipAdminDoc(Map<String, dynamic> row) =>
      CanonicalAdminQueueRepository.shouldSkipDoc(row);

  static List<UserProfile> mergeAndParseDocs(
    List<Map<String, dynamic>> rawDocs, {
    Map<String, String> uidToEmail = const {},
  }) =>
      CanonicalAdminQueueRepository.mergeAndParseDocs(
        rawDocs,
        uidToEmail: uidToEmail,
      );

  static UserProfile parseSafely(Map<String, dynamic> row) =>
      CanonicalAdminQueueRepository.parseSafely(row);
}
