import 'package:cloud_firestore/cloud_firestore.dart';
import '../backend/canonical_identity.dart';

/// Thin compatibility facade delegating email/UID & approval rules to [CanonicalIdentity].
class ProfileEmailLookupHelper {
  static const List<String> profileCollections = CanonicalIdentity.allCollections;

  static String normalizeEmail(String? email) =>
      CanonicalIdentity.normalizeEmail(email);

  static bool isApprovedMap(Map<String, dynamic> data) =>
      CanonicalIdentity.isApprovedMap(data);

  static bool isDeletedMap(Map<String, dynamic> data) =>
      CanonicalIdentity.isDeletedMap(data);

  static Future<Set<String>> findMatchingDocIdsByEmail(
    FirebaseFirestore db,
    String? rawEmail, {
    List<String> collections = profileCollections,
  }) =>
      CanonicalIdentity.findMatchingDocIdsByEmail(
        db,
        rawEmail,
        collections: collections,
      );
}
