import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/main_screen_access_guard.dart';
import '../services/registration_route_helper.dart';

class PermissionRouter {
  static Future<void> requestEssentialPermissions() async {
    try {
      if (!kIsWeb) {
        await Permission.storage.request();
        await Permission.notification.request();
        await Permission.location.request();
      }
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
    }
  }

  /// Evaluates initial route keeping Guest Page (`/guest`) as default entry.
  static Future<String> getInitialRoute() async {
    try {
      final user = Firebase.apps.isNotEmpty
          ? FirebaseAuth.instance.currentUser
          : null;
      if (user == null || user.isAnonymous) {
        return '/guest';
      }

      final regResult =
          await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (!regResult.isRegistered) {
        return '/register';
      }
      if (regResult.isApproved) {
        final decision = await MainScreenAccessGuard.verifyAccess(
          knownProfile: regResult.data,
        );
        if (decision.isAllowed) {
          return '/home';
        }
      }
      return '/waiting';
    } catch (e) {
      debugPrint('Error evaluating initial route in PermissionRouter: $e');
      return '/guest';
    }
  }
}
