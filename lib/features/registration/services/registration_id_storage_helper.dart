/// Formats Firebase Storage object paths for registration identity documents
/// so uploads match `storage.rules` (`/user_identity_documents/{userId}/{allPaths=**}`).
class RegistrationIdStorageHelper {
  /// Returns the normalized Storage path for a user's identity document photo.
  static String buildStoragePath({
    required String ownerUid,
    required String fileName,
  }) {
    final cleanUid = ownerUid.trim();
    final cleanFile = fileName.trim();
    if (cleanUid.isEmpty) {
      return 'user_identity_documents/$cleanFile';
    }
    return 'user_identity_documents/$cleanUid/$cleanFile';
  }
}
