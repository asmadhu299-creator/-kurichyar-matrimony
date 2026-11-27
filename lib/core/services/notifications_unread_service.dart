import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

class NotificationsUnreadService {
  NotificationsUnreadService._();
  static final NotificationsUnreadService instance =
      NotificationsUnreadService._();

  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  StreamSubscription<QuerySnapshot>? _subscription;
  String? _currentUserId;

  Future<void> init(String userId) async {
    _currentUserId = userId;
    _setupRealtime();
  }

  void _setupRealtime() {
    if (_currentUserId == null || _currentUserId!.isEmpty) return;
    if (Firebase.apps.isEmpty) return;

    _subscription?.cancel();
    
    // ഫയർസ്റ്റോർ വഴി നോട്ടിഫിക്കേഷനുകൾ ലൈവ് ആയി ട്രാക്ക് ചെയ്യുന്നു
    _subscription = FirebaseFirestore.instance
        .collection('notifications')
        .where('user_id', isEqualTo: _currentUserId)
        .where('is_read', isEqualTo: false)
        .snapshots()
        .listen(
      (snapshot) {
        unreadCount.value = snapshot.docs.length;
      },
      onError: (e) {
        debugPrint('Error listening to unread notifications count: $e');
      },
    );
  }

  void dispose() {
    _subscription?.cancel();
    unreadCount.dispose();
  }
}
