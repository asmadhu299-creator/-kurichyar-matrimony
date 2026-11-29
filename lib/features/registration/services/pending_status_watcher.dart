import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';

/// Watches live approval/deletion across UID and normalized email records.
class PendingStatusWatcher {
  final List<StreamSubscription> _subs = [];
  Timer? _pollTimer;

  Future<void> start({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
  }) async {
    dispose();
    if (Firebase.apps.isEmpty) return;
    final db = FirebaseFirestore.instance;
    final prefs = await SharedPreferences.getInstance();
    final email = ProfileEmailLookupHelper.normalizeEmail(
      FirebaseAuth.instance.currentUser?.email ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email'),
    );

    void handleDocMap(Map<String, dynamic> data) {
      onData(data);
      if (ProfileEmailLookupHelper.isDeletedMap(data)) {
        onDeleted();
      } else if (ProfileEmailLookupHelper.isApprovedMap(data)) {
        onApproved();
      }
    }

    for (final col in ProfileEmailLookupHelper.profileCollections) {
      if (uid != null && uid.isNotEmpty) {
        _subs.add(db.collection(col).doc(uid).snapshots().listen((snap) {
          if (snap.exists && snap.data() != null) handleDocMap(snap.data()!);
        }, onError: (_) {}));
      }
      if (email.isNotEmpty) {
        _subs.add(db.collection(col).where('email', isEqualTo: email).snapshots().listen((snap) {
          for (final doc in snap.docs) { handleDocMap(doc.data()); }
        }, onError: (_) {}));
      }
    }
    if (email.isNotEmpty) {
      _subs.add(db.collection('email_lookup').doc(email).snapshots().listen((snap) {
        if (snap.exists && snap.data() != null) handleDocMap(snap.data()!);
      }, onError: (_) {}));
    }

    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) async {
      await checkServerNow(
        uid: uid, onData: onData, onApproved: onApproved, onDeleted: onDeleted,
      );
    });
  }

  Future<bool> checkServerNow({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
  }) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final result = await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (result.data != null) onData(result.data!);
      if (result.isApproved) {
        onApproved();
        return true;
      }
      if (result.isDeleted || !result.isRegistered) {
        if (uid != null) await LocalCacheService.instance.purgeProfileFromCache(uid);
        onDeleted();
      }
    } catch (e) {
      debugPrint('[PendingStatusWatcher] check error: $e');
    }
    return false;
  }

  void dispose() {
    for (final sub in _subs) { sub.cancel(); }
    _subs.clear();
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}
