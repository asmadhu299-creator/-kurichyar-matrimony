import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import 'local_cache_service.dart';

class CommunityService {
  static final CommunityService instance = CommunityService._();
  CommunityService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot>? _announcementSubscription;
  StreamSubscription<QuerySnapshot>? _historySubscription;

  /// തത്സമയ അപ്‌ഡേറ്റുകൾക്കായി ഡാറ്റ ലോഡ് ചെയ്യുന്നു (Spark Plan Optimization)
  void subscribeToUpdates() {
    _subscribeToAnnouncements();
    _subscribeToHistory();
  }

  void _subscribeToAnnouncements() {
    // 1. Try loading cached announcements first (0 reads)
    try {
      final cached = LocalCacheService.instance.getCachedAnnouncements();
      if (cached != null && cached.isNotEmpty) {
        final list = cached.map((m) => Announcement.fromMap(m)).toList();
        MockData().updateAnnouncements(list);
        debugPrint('[CommunityService] Preloaded ${list.length} announcements from local cache');
      }
    } catch (_) {}

    // 2. Fetch fresh announcements with limit 10
    fetchAnnouncements();
  }

  void _subscribeToHistory() {
    // Spark Plan Optimization: Single one-time fetch with limit(10) and serverAndCache
    fetchHistory();
  }

  Future<void> fetchAnnouncements() async {
    try {
      final snapshot = await _firestore
          .collection('announcements')
          .orderBy('created_at', descending: true)
          .limit(10)
          .get(const GetOptions(source: Source.serverAndCache));

      final rawList = <Map<String, dynamic>>[];
      final list = snapshot.docs.map((doc) {
        final data = doc.data();
        final map = {
          'id': doc.id,
          ...data,
          'created_at': (data['created_at'] is Timestamp)
              ? (data['created_at'] as Timestamp).toDate().toIso8601String()
              : data['created_at']?.toString(),
        };
        rawList.add(map);
        return Announcement.fromMap(map);
      }).toList();

      if (rawList.isNotEmpty) {
        LocalCacheService.instance.cacheAnnouncements(rawList);
      }

      MockData().updateAnnouncements(list);
    } catch (e) {
      debugPrint('Error fetching announcements: $e');
      // No fallback
    }
  }

  Future<void> fetchHistory() async {
    try {
      final snapshot = await _firestore
          .collection('community_history')
          .orderBy('date', descending: true)
          .limit(10)
          .get(const GetOptions(source: Source.serverAndCache));

      final list = snapshot.docs.map((doc) {
        final data = doc.data();
        return CommunityHistory.fromMap({
          'id': doc.id,
          ...data,
          'date': (data['date'] is Timestamp)
              ? (data['date'] as Timestamp).toDate().toIso8601String()
              : data['date']?.toString(),
        });
      }).toList();

      MockData().updateHistory(list);
    } catch (e) {
      debugPrint('Error fetching history: $e');
      // No fallback
    }
  }





  void dispose() {
    _announcementSubscription?.cancel();
    _historySubscription?.cancel();
  }
}
