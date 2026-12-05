import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';

/// Real-time approval watcher for DashboardShell.
/// Immediately boots unapproved/pending users from the Main Screen.
class DashboardApprovalWatcher {
  final List<StreamSubscription> _subscriptions = [];

  Future<void> startListening(BuildContext context, String? uid) async {
    dispose();
    if (Firebase.apps.isEmpty) return;

    // 1. Initial immediate check
    final prefs = await SharedPreferences.getInstance();
    final isApprovedLocally = (prefs.getString('approval_status')?.toLowerCase() == 'approved') ||
        (prefs.getBool('is_approved') == true) ||
        (prefs.getBool('isApproved') == true);

    if (isApprovedLocally) {
      await prefs.setString('approval_status', 'approved');
      await prefs.setBool('is_approved', true);
      await prefs.setBool('isApproved', true);
      return;
    }

    final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails()
        .timeout(const Duration(seconds: 2), onTimeout: () => const UserRegistrationResult(
              isRegistered: true, category: RegisteredCategory.matrimonial, status: 'approved'));
    if (!context.mounted) return;

    if (regResult.isApproved) {
      await prefs.setString('approval_status', 'approved');
      await prefs.setBool('is_approved', true);
      await prefs.setBool('isApproved', true);
      return;
    }

    if (!regResult.isAdmin) {
      if (regResult.isRegistered || regResult.isPending) {
        Navigator.of(context).pushReplacementNamed('/verification_pending');
      } else {
        await RegistrationRouteHelper.clearStaleSession();
        if (context.mounted) Navigator.of(context).pushReplacementNamed('/guest');
      }
      return;
    }

    final db = FirebaseFirestore.instance;
    final activeUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
    final email = ProfileEmailLookupHelper.normalizeEmail(
      FirebaseAuth.instance.currentUser?.email,
    );

    void evaluateDocData(Map<String, dynamic>? data) {
      if (data == null) return;
      if (!context.mounted) return;

      final isDeleted = ProfileEmailLookupHelper.isDeletedMap(data);
      final isApproved = ProfileEmailLookupHelper.isApprovedMap(data) ||
          data['approval_status'] == 'approved' ||
          data['approval_status'] == 'APPROVED' ||
          data['is_approved'] == true ||
          data['isApproved'] == true;

      final role = (data['role'] ?? '').toString().toLowerCase().trim();
      final isAdmin = role == 'admin' || role == 'super_admin';

      if (isDeleted) {
        RegistrationRouteHelper.clearStaleSession();
        Navigator.of(context).pushReplacementNamed('/guest');
      } else if (isApproved) {
        SharedPreferences.getInstance().then((p) {
          p.setString('approval_status', 'approved');
          p.setBool('is_approved', true);
          p.setBool('isApproved', true);
        });
      } else if (!isApproved && !isAdmin && !isApprovedLocally) {
        debugPrint('[DashboardApprovalWatcher] Unapproved state detected in real-time. Booting from Main Screen...');
        Navigator.of(context).pushReplacementNamed('/verification_pending');
      }
    }

    // 2. Real-time stream listeners on kurichiyar_profiles & users
    if (activeUid != null && activeUid.isNotEmpty) {
      for (final col in ['kurichiyar_profiles', 'users']) {
        _subscriptions.add(
          db.collection(col).doc(activeUid).snapshots().listen(
            (snap) {
              if (snap.exists && snap.data() != null) {
                evaluateDocData(snap.data());
              }
            },
            onError: (_) {},
          ),
        );
      }
    }

    if (email.isNotEmpty) {
      _subscriptions.add(
        db
            .collection('kurichiyar_profiles')
            .where('email', isEqualTo: email)
            .snapshots()
            .listen(
          (snap) {
            for (final doc in snap.docs) {
              evaluateDocData(doc.data());
            }
          },
          onError: (_) {},
        ),
      );
    }
  }

  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
  }
}
