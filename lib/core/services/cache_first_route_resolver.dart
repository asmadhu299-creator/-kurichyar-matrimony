import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../widgets/auth_wrapper.dart';
import 'network_error_classifier.dart';
import 'main_screen_access_guard.dart';
import 'registration_route_helper.dart';
import 'session_identity_guard.dart';

/// Instant cache-first destination resolver for 0-millisecond app launch.
/// Strictly requires valid owner-scoped approval before allowing DashboardShell.
class CacheFirstRouteResolver {
  CacheFirstRouteResolver._();

  static Future<Widget> resolveInstantDestination({
    Widget? homePage,
    Widget? guestPage,
    Widget? registrationPage,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final hasCached = NetworkErrorClassifier.hasAnyCachedSession(prefs);
    final user =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    if (user == null || (user.isAnonymous && !hasCached)) {
      return guestPage ?? const GuestScreen();
    }

    try {
      if (!SessionIdentityGuard.matchesCachedOwner(
        prefs,
        uid: user.uid,
        email: user.email,
      )) {
        await RegistrationRouteHelper.clearStaleSession();
        return const AuthWrapper(child: DashboardShell());
      }

      final approvalStatus =
          prefs.getString('approval_status')?.toLowerCase().trim() ?? '';
      final isSubmitted = prefs.getBool('registration_submitted') ?? false;
      final isPendingFlag = prefs.getBool('is_pending') ?? false;

      if (approvalStatus == 'rejected') {
        return const AccountRejectedScreen();
      }

      if (approvalStatus == 'pending' ||
          approvalStatus == 'adminreview' ||
          approvalStatus == 'agentreview' ||
          approvalStatus == 'under_verification' ||
          approvalStatus == 'submitted' ||
          isSubmitted ||
          isPendingFlag) {
        return const AuthWrapper(child: DashboardShell());
      }

      final isApproved = SessionIdentityGuard.isLocalApprovalValidForUser(
        prefs,
        uid: user.uid,
        email: user.email,
        requireWaitingConsent: true,
      );
      if (isApproved) {
        final decision = await MainScreenAccessGuard.verifyAccess(
          userOverride: user,
        );
        if (decision.isAllowed) {
          return homePage ?? const DashboardShell();
        }
        if (decision.status == MainScreenAccessStatus.rejected) {
          return const AccountRejectedScreen();
        }
        return const AuthWrapper(child: DashboardShell());
      }

      final isRegistered = prefs.getBool('is_registered') ?? false;
      if (isRegistered) {
        return const AuthWrapper(child: DashboardShell());
      }

      return registrationPage ??
          RegistrationTypeSelectionScreen(
            authenticatedUser: user,
            initialEmail: user.email,
            initialPhone: user.phoneNumber,
            isMandatory: true,
          );
    } catch (_) {
      return const AuthWrapper(child: DashboardShell());
    }
  }
}
