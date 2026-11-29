import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../utils/mock_data.dart';
import 'profile_email_lookup_helper.dart';

/// Tracks unread support messages (admin replies not yet read by the user).
class SupportUnreadService {
  SupportUnreadService._();
  static final SupportUnreadService instance = SupportUnreadService._();

  final ValueNotifier<int> unreadCount = ValueNotifier(0);
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _subs = [];
  final Map<String, Set<String>> _bucketIds = {};
  String? _userId;
  String? _email;
  bool _initialized = false;

  /// Call once from Dashboard or global auth listener after user is known.
  void init(String userId, [String? email]) {
    final cleanUid = userId.trim();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      email ?? MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email,
    );
    if (_initialized && _userId == cleanUid && _email == cleanEmail) return;
    _userId = cleanUid;
    _email = cleanEmail;
    _initialized = true;
    _subscribeRealtime();
  }

  void markAllRead() {
    unreadCount.value = 0;
  }

  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _bucketIds.clear();
    _userId = null;
    _email = null;
    _initialized = false;
    unreadCount.value = 0;
  }

  void _recompute() {
    final unique = <String>{};
    for (final set in _bucketIds.values) {
      unique.addAll(set);
    }
    unreadCount.value = unique.length;
  }

  void _attachQuery(String key, Query<Map<String, dynamic>> query) {
    _subs.add(
      query.snapshots().listen((snapshot) {
        _bucketIds[key] = snapshot.docs.map((d) => d.id).toSet();
        _recompute();
      }, onError: (e) {
        debugPrint('SupportUnreadService realtime error ($key): $e');
      }),
    );
  }

  void _subscribeRealtime() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _bucketIds.clear();
    if (Firebase.apps.isEmpty) return;

    final col = FirebaseFirestore.instance.collection('support_messages');
    final uid = _userId ?? '';
    final email = _email ?? '';

    if (uid.isNotEmpty) {
      _attachQuery(
        'uid',
        col
            .where('user_id', isEqualTo: uid)
            .where('is_from_admin', isEqualTo: true)
            .where('read_by_user', isEqualTo: false),
      );
    }
    if (email.isNotEmpty) {
      _attachQuery(
        'email',
        col
            .where('email', isEqualTo: email)
            .where('is_from_admin', isEqualTo: true)
            .where('read_by_user', isEqualTo: false),
      );
    }
  }
}
