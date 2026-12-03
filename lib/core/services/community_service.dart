import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import 'local_cache_service.dart';

/// Real-time service for streaming community announcements and history via `snapshots()`.
/// Ensures proper stream subscription cleanup on `dispose()`.
class CommunityService {
  static final CommunityService instance = CommunityService._();
  CommunityService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _announcementSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _historySubscription;

  /// Subscribes to real-time updates for announcements and community history.
  void subscribeToUpdates() {
    _subscribeToAnnouncementsStream();
    _subscribeToHistoryStream();
  }

  void _subscribeToAnnouncementsStream() {
    try {
      final cached = LocalCacheService.instance.getCachedAnnouncements();
      if (cached != null && cached.isNotEmpty) {
        final list = cached.map((m) => Announcement.fromMap(m)).toList();
        MockData().updateAnnouncements(list);
      }
    } catch (_) {}

    _announcementSubscription?.cancel();
    _announcementSubscription = _firestore
        .collection('announcements')
        .orderBy('created_at', descending: true)
        .limit(10)
        .snapshots()
        .listen((snapshot) {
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
    }, onError: (e) {
      debugPrint('[CommunityService] Announcements stream error: $e');
    });
  }

  void _subscribeToHistoryStream() {
    _historySubscription?.cancel();
    _historySubscription = _firestore
        .collection('community_history')
        .orderBy('date', descending: true)
        .limit(10)
        .snapshots()
        .listen((snapshot) {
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
    }, onError: (e) {
      debugPrint('[CommunityService] History stream error: $e');
    });
  }

  Future<void> fetchAnnouncements() async => _subscribeToAnnouncementsStream();
  Future<void> fetchHistory() async => _subscribeToHistoryStream();

  /// Cleanly cancels all real-time Firestore stream subscriptions.
  void dispose() {
    _announcementSubscription?.cancel();
    _announcementSubscription = null;
    _historySubscription?.cancel();
    _historySubscription = null;
  }
}
