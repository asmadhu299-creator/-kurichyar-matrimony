import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';

/// Watches live approval/deletion across UID and normalized email records in real-time.
class PendingStatusWatcher {
  final List<StreamSubscription> _subs = [];
  Timer? _pollTimer;
  bool _isDisposed = false;

  Future<void> start({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
  }) async {
    dispose();
    _isDisposed = false;
    if (Firebase.apps.isEmpty) return;
    final db = FirebaseFirestore.instance;
    final prefs = await SharedPreferences.getInstance();

    final rawEmail = FirebaseAuth.instance.currentUser?.email ??
        prefs.getString('pending_user_email') ??
        prefs.getString('auth_user_email') ??
        prefs.getString('user_email') ??
        prefs.getString('email');

    final email = ProfileEmailLookupHelper.normalizeEmail(rawEmail);

    void handleDocMap(Map<String, dynamic> data) {
      if (_isDisposed) return;
      onData(data);
      if (ProfileEmailLookupHelper.isDeletedMap(data)) {
        dispose();
        onDeleted();
      } else if (ProfileEmailLookupHelper.isApprovedMap(data)) {
        dispose();
        onApproved();
      }
    }

    final collections = <String>{
      ...ProfileEmailLookupHelper.profileCollections,
      'email_lookup',
      'family_tree_registrations',
      'approvals',
    };

    for (final col in collections) {
      // 1. Listen by UID
      if (uid != null && uid.isNotEmpty) {
        _subs.add(db.collection(col).doc(uid).snapshots().listen((snap) {
          if (snap.exists && snap.data() != null) handleDocMap(snap.data()!);
        }, onError: (_) {}));
      }

      // 2. Listen by Email as direct document ID
      if (email.isNotEmpty && email != uid) {
        _subs.add(db.collection(col).doc(email).snapshots().listen((snap) {
          if (snap.exists && snap.data() != null) handleDocMap(snap.data()!);
        }, onError: (_) {}));
      }

      // 3. Listen by email query field
      if (email.isNotEmpty) {
        _subs.add(db.collection(col).where('email', isEqualTo: email).snapshots().listen((snap) {
          for (final doc in snap.docs) { handleDocMap(doc.data()); }
        }, onError: (_) {}));
      }
    }

    // Immediate initial check
    checkServerNow(uid: uid, onData: onData, onApproved: onApproved, onDeleted: onDeleted);

    // Fast 3-second polling timer safeguard while on pending screen
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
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
    if (_isDisposed || Firebase.apps.isEmpty) return false;
    try {
      final result = await RegistrationRouteHelper.checkUserRegistrationDetails()
          .timeout(const Duration(seconds: 4));
      if (_isDisposed) return false;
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
    _isDisposed = true;
    for (final sub in _subs) { sub.cancel(); }
    _subs.clear();
    _pollTimer?.cancel();
    _pollTimer = null;
  }
}

