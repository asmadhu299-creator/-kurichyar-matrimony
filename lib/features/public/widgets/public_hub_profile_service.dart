import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/personalized_feed_service.dart';
import 'public_profile_filter.dart';

class PublicHubPageResult {
  final List<Map<String, dynamic>> items;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;
  const PublicHubPageResult(this.items, this.lastDoc, this.hasMore);
}

Future<PublicHubPageResult> fetchPublicProfilesPage({
  required int pageSize,
  DocumentSnapshot? lastDoc,
}) async {
  final List<Map<String, dynamic>> newItems = [];
  DocumentSnapshot? nextLastDoc = lastDoc;
  bool hasMore = false;

  try {
    Query q = FirebaseFirestore.instance
        .collection('profiles')
        .where('is_approved', isEqualTo: true)
        .limit(pageSize);
    if (nextLastDoc != null) q = q.startAfterDocument(nextLastDoc);
    final snap = await q.get(const GetOptions(source: Source.serverAndCache));
    if (snap.docs.isNotEmpty) {
      nextLastDoc = snap.docs.last;
      _collectApproved(snap.docs, newItems);
    }
  } catch (e) {
    debugPrint('Firestore profiles page notice: $e');
  }

  if (newItems.isEmpty) {
    try {
      Query kp = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .where('status', isEqualTo: 'approved')
          .limit(pageSize);
      if (nextLastDoc != null) kp = kp.startAfterDocument(nextLastDoc);
      final snap = await kp.get();
      if (snap.docs.isNotEmpty) {
        nextLastDoc = snap.docs.last;
        _collectApproved(snap.docs, newItems);
      }
      hasMore = snap.docs.length >= pageSize;
    } catch (e) {
      debugPrint('kurichiyar_profiles page notice: $e');
    }
  } else {
    hasMore = newItems.length >= pageSize;
  }

  final sorted = PersonalizedFeedService.instance.sortFeed(newItems);
  return PublicHubPageResult(sorted, nextLastDoc, hasMore);
}

void _collectApproved(
  List<QueryDocumentSnapshot> docs,
  List<Map<String, dynamic>> target,
) {
  for (final doc in docs) {
    try {
      final data = Map<String, dynamic>.from(doc.data() as Map);
      data['id'] = data['id'] ?? doc.id;
      if (isApprovedPublicProfile(data)) target.add(data);
    } catch (_) {}
  }
}
