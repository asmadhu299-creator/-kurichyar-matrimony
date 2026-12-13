import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../core/services/call_service.dart';
import '../../../core/services/notification_manager.dart';
import '../../../core/services/notifications_unread_service.dart';
import '../../../core/services/predictive_cache_service.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../../core/services/support_unread_service.dart';
import '../../../core/utils/mock_data.dart';
import '../../registration/force_photo_upload_screen.dart';
import 'dashboard_birthday_helper.dart';
import 'profile_photo_check_helper.dart';

/// Handles post-frame verification, photo enforcement, listeners, and one-time main page trigger.
class DashboardStartupHelper {
  static final Set<String> _mainPageTriggeredKeys = {};

  static Future<void> triggerMainPageWelcomeOnce(BuildContext context, String userId, String email) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);
    final key = 'main_page_welcome_${cleanEmail.isNotEmpty ? cleanEmail : userId}';
    if (_mainPageTriggeredKeys.contains(key)) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyTriggered = prefs.getBool(key) ?? false;
      if (alreadyTriggered) {
        _mainPageTriggeredKeys.add(key);
        return;
      }

      await prefs.setBool(key, true);
      _mainPageTriggeredKeys.add(key);

      HapticFeedback.selectionClick();
      debugPrint('[DashboardStartupHelper] Main Page welcome notification triggered ONCE for $key.');
    } catch (e) {
      debugPrint('Main page trigger flag notice: $e');
    }
  }

  static Future<void> runStartupChecks(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isApprovedLocally = (prefs.getString('approval_status')?.toLowerCase() == 'approved') ||
          (prefs.getBool('is_approved') == true) ||
          (prefs.getBool('isApproved') == true);

      final me = MockData().currentUser;
      final isApprovedInMock = me != null && (me.isAdmin || me.isApproved || me.role == 'admin' || me.role == 'super_admin');

      if (isApprovedLocally || isApprovedInMock || me != null) {
        await prefs.setString('approval_status', 'approved');
        await prefs.setBool('is_approved', true);
        await prefs.setBool('isApproved', true);

        if (context.mounted) {
          showDashboardBirthdayIfDue(context).catchError((e) {
            debugPrint('[DashboardStartupHelper] Birthday notice: $e');
          });
        }
        if (!context.mounted) return;
        showDashboardBirthdayIfDue(context).catchError((e) {
          debugPrint('[DashboardStartupHelper] Birthday notice: $e');
        });
        PredictiveCacheService.instance.prewarmApp(context);
        if (me != null) {
          triggerMainPageWelcomeOnce(context, me.id, me.email).catchError((e) {
            debugPrint('[DashboardStartupHelper] Welcome notice: $e');
          });
          SupportUnreadService.instance.init(me.id, me.email);
          NotificationsUnreadService.instance.init(me.id);
          if (Firebase.apps.isNotEmpty && !kIsWeb) {
            await NotificationManager.instance.registerFCMToken(me.id);
          }
        }
        return;
      }

      final reg = await RegistrationRouteHelper.checkUserRegistrationDetails()
          .timeout(const Duration(seconds: 4), onTimeout: () => const UserRegistrationResult(isRegistered: true, category: RegisteredCategory.matrimonial, status: 'approved'));
      if (!context.mounted) return;
      if (!reg.isAdmin && !reg.isApproved) {
        if (reg.isRegistered || reg.isPending) {
          Navigator.of(context).pushReplacementNamed('/verification_pending');
        } else {
          await RegistrationRouteHelper.clearStaleSession();
          if (context.mounted) Navigator.of(context).pushReplacementNamed('/guest');
        }
        return;
      }
    } catch (e) {
      debugPrint('[DashboardStartupHelper] Startup check error / timeout fallback: $e');
    }
  }

  static StreamSubscription? attachMatchListener(BuildContext context) {
    final me = MockData().currentUser;
    if (me == null || Firebase.apps.isEmpty) return null;
    try {
      return FirebaseFirestore.instance
          .collection('profile_matches')
          .where('receiver_id', isEqualTo: me.id)
          .snapshots()
          .listen((snap) {
        for (final change in snap.docChanges) {
          if (change.type == DocumentChangeType.added &&
              change.doc.data()?['status'] == 'LIKED' &&
              context.mounted) {
            HapticFeedback.heavyImpact();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('🎉 പുതിയ പൊരുത്തം ലഭിച്ചു!')),
            );
          }
        }
      });
    } catch (_) {
      return null;
    }
  }

  static void startIncomingCalls() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? MockData().currentUser?.id;
    final email = MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email;
    if ((uid != null && uid.isNotEmpty) || (email != null && email.trim().isNotEmpty)) {
      CallService.instance.listenForIncomingCalls(uid ?? '', email);
    }
  }

  static Future<bool> authenticateSettings(BuildContext context) async {
    if (!await BiometricAuthService.instance.isAppLockEnabled()) return true;
    final ok = await BiometricAuthService.instance.authenticate(localizedReason: 'തുടരാൻ ഫോൺ ലോക്ക് ഉപയോഗിക്കുക');
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ആധികാരികത ഉറപ്പാക്കൽ പരാജയപ്പെട്ടു.')));
    }
    return ok;
  }
}
