import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../settings/guest_settings_screen.dart';
import '../widgets/guest_auth_bottom_sheet.dart';

class GuestNavigationActions {
  static Future<bool> checkIsMaintenance() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('maintenance_mode')
          .get();
      final active = doc.exists &&
          (doc.data()?['config_value'] == 'true' ||
              doc.data()?['value'] == true);
      if (!active) return false;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return true;
      if (user.email?.toLowerCase() == 'kurichar8@gmail.com') return false;
      final adminDoc = await FirebaseFirestore.instance
          .collection('admin_users')
          .doc(user.uid)
          .get();
      return !adminDoc.exists;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showRegistrationSheet(
    BuildContext context, {
    required bool isPendingApproval,
  }) async {
    final status = await RegistrationRouteHelper.getUserVerificationStatus();
    if (!context.mounted) return;
    if (status == 'pending' || status == 'rejected' || isPendingApproval) {
      Navigator.pushNamed(context, '/waiting');
      return;
    }
    if (status == 'approved') {
      await MainScreenAccessGuard.navigateIfAllowed(context);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          const GuestAuthBottomSheet(isSignUpMode: true, isMalayalam: true),
    );
  }

  static Future<void> openGuestSettings(BuildContext context) async {
    final isLocked = await BiometricAuthService.instance.isAppLockEnabled();
    if (isLocked) {
      final ok = await BiometricAuthService.instance.authenticate(
        localizedReason: 'തുടരാൻ ഫോൺ ലോക്ക് അല്ലെങ്കിൽ വിരലടയാളം ഉപയോഗിക്കുക',
      );
      if (!ok) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ആധികാരികത ഉറപ്പാക്കൽ പരാജയപ്പെട്ടു (Authentication failed).'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }
    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const GuestSettingsScreen()),
      );
    }
  }
}
