import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../backend/canonical_identity.dart';

class AdminSupportUnreadService {
  AdminSupportUnreadService._();
  static final instance = AdminSupportUnreadService._();
  final ValueNotifier<int> unreadCount = ValueNotifier(0);
  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _threadSub;
  String? _uid;

  void initialize() {
    if (_authSub != null) return;
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_watchUser);
    _watchUser(FirebaseAuth.instance.currentUser);
  }

  void _watchUser(User? user) {
    final emailUid = CanonicalIdentity.resolveEmailUid(email: user?.email);
    if (_uid == emailUid) return;
    _uid = emailUid;
    unawaited(_threadSub?.cancel());
    unreadCount.value = 0;
    if (emailUid.isEmpty) return;
    _threadSub = FirebaseFirestore.instance
        .collection('admin_support_chats').doc(emailUid).snapshots().listen((snapshot) {
      if (_uid != emailUid) return;
      final raw = snapshot.data()?['unread_by_user'];
      final count = raw is num ? raw.toInt() : 0;
      if (unreadCount.value != count) unreadCount.value = count;
    }, onError: (err) {
      debugPrint('[AdminSupportUnreadService] Stream error: $err');
    });
  }
}
