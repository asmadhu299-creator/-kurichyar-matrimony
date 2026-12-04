import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../../features/registration/widgets/verification_pending_screen.dart';

/// Instant cache-first destination resolver for 0-millisecond app launch.
/// Resolves target route from SharedPreferences & FirebaseAuth without network delays.
class CacheFirstRouteResolver {
  CacheFirstRouteResolver._();

  static Future<Widget> resolveInstantDestination({
    Widget? homePage,
    Widget? guestPage,
    Widget? registrationPage,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return guestPage ?? const GuestScreen();
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final isApproved = (prefs.getString('approval_status')?.toLowerCase() == 'approved') ||
          (prefs.getBool('is_approved') == true) ||
          (prefs.getBool('isApproved') == true);

      if (isApproved) {
        return homePage ?? const DashboardShell();
      }

      final approvalStatus = prefs.getString('approval_status')?.toLowerCase() ?? '';
      final isSubmitted = prefs.getBool('registration_submitted') ?? false;

      if (approvalStatus == 'rejected') {
        return const AccountRejectedScreen();
      }

      if (approvalStatus == 'pending' || isSubmitted) {
        return const VerificationPendingScreen();
      }

      final isRegistered = prefs.getBool('is_registered') ?? false;
      if (!isRegistered) {
        return registrationPage ??
            RegistrationTypeSelectionScreen(
              authenticatedUser: user,
              initialEmail: user.email,
              initialPhone: user.phoneNumber,
              isMandatory: true,
            );
      }
    } catch (_) {}

    return homePage ?? const DashboardShell();
  }
}
