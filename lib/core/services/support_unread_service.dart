import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Tracks unread support messages (admin replies not yet read by the user).
/// Exposes [unreadCount] as a [ValueNotifier] so widgets can reactively rebuild.
class SupportUnreadService {
  SupportUnreadService._();
  static final SupportUnreadService instance = SupportUnreadService._();

  final ValueNotifier<int> unreadCount = ValueNotifier(0);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  String? _userId;
  bool _initialized = false;

  /// Call once from [DashboardShell.initState] after the user is known.
  void init(String userId) {
    if (_initialized && _userId == userId) return;
    _userId = userId;
    _initialized = true;

    _subscribeRealtime();
  }

  /// Call when the user opens the support chat screen — reset badge to 0.
  void markAllRead() {
    unreadCount.value = 0;
  }

  /// Dispose when the user logs out.
  void dispose() {
    _sub?.cancel();
    _sub = null;
    _userId = null;
    _initialized = false;
    unreadCount.value = 0;
  }

  void _subscribeRealtime() {
    final userId = _userId;
    if (userId == null || Firebase.apps.isEmpty) return;

    _sub?.cancel();
    try {
      _sub = FirebaseFirestore.instance
          .collection('support_messages')
          .where('user_id', isEqualTo: userId)
          .where('is_from_admin', isEqualTo: true)
          .where('read_by_user', isEqualTo: false)
          .snapshots()
          .listen((snapshot) {
        unreadCount.value = snapshot.docs.length;
      }, onError: (e) {
        debugPrint('SupportUnreadService realtime error: $e');
      });
    } catch (e) {
      debugPrint('SupportUnreadService subscribe error: $e');
    }
  }
}
