import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../registration/registration_wizard.dart';
import '../../settings/guest_settings_screen.dart';
import 'guest_auth_bottom_sheet.dart';

/// Session, maintenance, and auth-sheet helper for GuestScreen.
class GuestSessionHelper {
  static Future<bool> isMaintenanceActive() async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final db = FirebaseFirestore.instance;
      final doc = await db.collection('app_config').doc('maintenance_mode').get();
      final val = doc.data()?['config_value'] ?? doc.data()?['value'];
      if (!doc.exists || (val != 'true' && val != true)) return false;

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return true;
      if (AdminConfig.isSuperAdmin(phone: user.phoneNumber, email: user.email)) {
        return false;
      }
      final adminDoc = await db.collection('admin_users').doc(user.uid).get();
      return !adminDoc.exists;
    } catch (_) {
      return false;
    }
  }

  static Future<void> checkPendingStatus(
    BuildContext context,
    void Function(bool isPending) onPendingChanged,
  ) async {
    if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    try {
      final reg = await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (!context.mounted) return;
      if (reg.isAdmin) {
        Navigator.pushReplacementNamed(context, '/home');
        return;
      }
      if (reg.status == 'pending' || reg.status == 'rejected') {
        onPendingChanged(true);
      } else if (reg.status == 'approved' &&
          !reg.isKinshipOnly &&
          reg.category != RegisteredCategory.familyTree) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (_) {}
  }

  static Future<void> openRegistration(
    BuildContext context, {
    required bool isPendingApproval,
  }) async {
    await RegistrationRouteHelper.openMatrimonyRegistration(context);
  }

  static Future<void> openSettings(BuildContext context) async {
    final locked = await BiometricAuthService.instance.isAppLockEnabled();
    if (locked) {
      final ok = await BiometricAuthService.instance.authenticate(
        localizedReason: 'തുടരാൻ ഫോൺ ലോക്ക് ഉപയോഗിക്കുക',
      );
      if (!ok || !context.mounted) return;
    }
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GuestSettingsScreen()),
    );
  }
}
