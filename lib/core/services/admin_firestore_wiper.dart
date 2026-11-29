import 'package:cloud_firestore/cloud_firestore.dart';

/// Batch-deletes Firestore documents from a test collection with skip pagination.
class AdminFirestoreWiper {
  static Future<int> deleteCollectionDocs(
    CollectionReference<Map<String, dynamic>> ref, {
    bool Function(String id, Map<String, dynamic> data)? shouldSkipDoc,
  }) async {
    int deleted = 0;
    DocumentSnapshot<Map<String, dynamic>>? cursor;

    while (true) {
      Query<Map<String, dynamic>> query = ref.limit(100);
      if (cursor != null) {
        query = query.startAfterDocument(cursor);
      }

      final snap = await query.get();
      if (snap.docs.isEmpty) break;
      cursor = snap.docs.last;

      final batch = ref.firestore.batch();
      int ops = 0;
      for (final doc in snap.docs) {
        if (shouldSkipDoc != null && shouldSkipDoc(doc.id, doc.data())) {
          continue;
        }
        batch.delete(doc.reference);
        ops++;
      }

      if (ops > 0) {
        await batch.commit();
        deleted += ops;
      }
      if (snap.docs.length < 100) break;
    }
    return deleted;
  }
}
