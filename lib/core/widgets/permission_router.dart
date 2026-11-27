import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/registration_route_helper.dart';

class PermissionRouter {
  static Future<void> requestEssentialPermissions() async {
    // Sequentially request permissions as per QA audit checklist requirements
    try {
      if (!kIsWeb) {
        // 1. Storage/Photos
        final storageStatus = await Permission.storage.request();
        debugPrint('Storage Permission: $storageStatus');

        // 2. Notifications
        final notifStatus = await Permission.notification.request();
        debugPrint('Notification Permission: $notifStatus');

        // 3. Location (for localized ad rendering in AdMob and local matching)
        final locStatus = await Permission.location.request();
        debugPrint('Location Permission: $locStatus');
      }
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
    }
  }

  /// Evaluates initial app routing based on strict 4-step flow:
  /// a) Is user authenticated? (If not -> '/login')
  /// b) Does profile exist in DB? (If not -> '/register')
  /// c) Agent/Family Tree -> Direct module dashboard (bypasses pending)
  /// d) Matrimonial: Is profile approved? (If not -> '/verification_pending')
  /// e) If approved -> '/home'
  static Future<String> getInitialRoute() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fbUid = Firebase.apps.isNotEmpty
          ? FirebaseAuth.instance.currentUser?.uid
          : null;
      final cachedUid = prefs.getString('auth_user_id') ?? prefs.getString('pending_user_id');
      final uid = fbUid ?? cachedUid;

      // a) Is user authenticated?
      if (uid == null || uid.isEmpty) {
        return '/login';
      }

      // b) Does profile exist / is registered?
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails();
      if (!regResult.isRegistered) {
        return '/register';
      }

      // c) Agent & Family Tree bypass pending screen
      if (regResult.category == RegisteredCategory.agent) {
        return regResult.status == 'rejected' ? '/verification_pending' : '/agent_dashboard';
      }
      if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
        return regResult.status == 'rejected' ? '/verification_pending' : '/family_tree';
      }

      // d) Matrimonial profile approval status
      if (regResult.status == 'pending' || regResult.status == 'rejected') {
        return '/verification_pending';
      }

      // e) If approved -> Main Home Screen
      return '/home';
    } catch (e) {
      debugPrint('Error evaluating initial route in PermissionRouter: $e');
      return '/';
    }
  }
}

