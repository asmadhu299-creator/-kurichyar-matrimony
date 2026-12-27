import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Supported Community tab post categories.
const List<String> kCommunityCategories = [
  'community_events',
  'obituary',
  'cultural_ceremony',
  'general_meeting',
  'other',
];

/// Firestore model for `community_posts` (NO private phone stored here!).
class CommunityPost {
  final String id;
  final String category;
  final String title;
  final String body;
  final String photoUrl;
  final List<String> photoUrls;
  final String eventDate;
  final String venue;
  final String tharavad;
  final DateTime? startAt;
  final DateTime? endAt;
  final String status; // pending | approved | rejected
  final bool isPinned;
  final bool isActive;

  const CommunityPost({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    this.photoUrl = '',
    this.photoUrls = const [],
    this.eventDate = '',
    this.venue = '',
    this.tharavad = '',
    this.startAt,
    this.endAt,
    this.status = 'approved',
    this.isPinned = false,
    this.isActive = true,
  });

  List<String> get allPhotos => photoUrls.isNotEmpty
      ? photoUrls
      : (photoUrl.isNotEmpty ? [photoUrl] : const []);

  static CollectionReference<Map<String, dynamic>>? get collectionRef =>
      Firebase.apps.isNotEmpty
          ? FirebaseFirestore.instance.collection('community_posts')
          : null;

  static CollectionReference<Map<String, dynamic>>? get privateRef =>
      Firebase.apps.isNotEmpty
          ? FirebaseFirestore.instance.collection('community_post_private')
          : null;

  bool isVisiblePublicly(DateTime now) =>
      status == 'approved' &&
      isActive &&
      (endAt == null || endAt!.isAfter(now));

  static Stream<List<CommunityPost>> watchAll({bool activeOnly = true}) {
    final ref = collectionRef;
    if (ref == null) return Stream.value(const []);
    final Query<Map<String, dynamic>> query = activeOnly
        ? ref
            .where('status', isEqualTo: 'approved')
            .where('is_active', isEqualTo: true)
        : ref;
    return query.snapshots().map((snap) {
      final now = DateTime.now();
      final list = snap.docs
          .map((d) => CommunityPost.fromMap(d.id, d.data()))
          .where((p) => !activeOnly || p.isVisiblePublicly(now))
          .toList();
      list.sort((a, b) {
        final pinCmp = (b.isPinned ? 1 : 0).compareTo(a.isPinned ? 1 : 0);
        if (pinCmp != 0) return pinCmp;
        final dateCmp = (b.startAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.startAt ?? DateTime.fromMillisecondsSinceEpoch(0));
        if (dateCmp != 0) return dateCmp;
        return b.id.compareTo(a.id);
      });
      return list;
    });
  }

  static DateTime? _parseTs(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return DateTime.tryParse(raw?.toString() ?? '');
  }

  factory CommunityPost.fromMap(String id, Map<String, dynamic> map) {
    final rawList = map['photo_urls'];
    final urls = rawList is List
        ? rawList
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : const <String>[];
    return CommunityPost(
      id: id,
      category: (map['category'] ?? 'community_events').toString().trim(),
      title: (map['title'] ?? '').toString().trim(),
      body: (map['body'] ?? '').toString().trim(),
      photoUrl: (map['photo_url'] ?? '').toString().trim(),
      photoUrls: urls,
      eventDate: (map['event_date'] ?? '').toString().trim(),
      venue: (map['venue'] ?? '').toString().trim(),
      tharavad: (map['tharavad'] ?? '').toString().trim(),
      startAt: _parseTs(map['start_at']),
      endAt: _parseTs(map['end_at']),
      status: (map['status'] ?? 'approved').toString().trim().toLowerCase(),
      isPinned: map['is_pinned'] == true,
      isActive: map['is_active'] != false,
    );
  }
}
