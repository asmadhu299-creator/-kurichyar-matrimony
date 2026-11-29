import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/services/canonical_email_routing_helper.dart';
import '../../../core/services/registration_route_helper.dart';

/// Resolves post-login admin/matrimonial status and routes safely without Agent/FamilyTree redirects.
class LoginRoutingHelper {
  static Future<bool> _checkIsAdmin(User user, String input) async {
    bool isAdmin = AdminConfig.isSuperAdmin(phone: input, email: user.email) ||
        AdminConfig.isSuperAdmin(phone: user.phoneNumber) ||
        user.email?.toLowerCase() == 'kuricha8@gmail.com';
    final db = FirebaseFirestore.instance;
    if (!isAdmin) {
      try {
        final doc = await db.collection('users').doc(user.uid).get();
        final d = doc.data();
        if (d != null && (d['role'] == 'admin' || d['role'] == 'super_admin' || d['isAdmin'] == true)) isAdmin = true;
      } catch (_) {}
    }
    if (!isAdmin) {
      try {
        final pDoc = await db.collection('kurichiyar_profiles').doc(user.uid).get();
        final p = pDoc.data();
        final role = p?['role']?.toString().toLowerCase().trim();
        final phone = (p?['guardian_phone'] ?? p?['public_display_number'])?.toString();
        if (role == 'admin' || role == 'super_admin' || AdminConfig.isSuperAdmin(phone: phone)) isAdmin = true;
      } catch (_) {}
    }
    if (!isAdmin) {
      try {
        if ((await db.collection('admin_users').doc(user.uid).get()).exists) isAdmin = true;
      } catch (_) {}
    }
    if (isAdmin) unawaited(AdminConfig.ensureAdminRecord(user.uid, phone: input, email: user.email));
    return isAdmin;
  }

  static Future<void> handleSuccess(BuildContext context, User user, String input) async {
    final isAdmin = await _checkIsAdmin(user, input);
    if (!context.mounted) return;
    if (isAdmin) {
      await RegistrationRouteHelper.persistWebSession(
        uid: user.uid, email: user.email, status: 'approved', isSubmitted: false,
      );
      if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
      return;
    }

    final emailToUse = user.email ?? (input.contains('@') ? input : '');
    final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
      context: context,
      rawEmail: emailToUse,
      firebaseUser: user,
    );

    if (dest == CanonicalRouteDestination.unregistered && context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/register', (_) => false);
    }
  }
}
