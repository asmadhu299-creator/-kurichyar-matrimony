import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/services/biometric_auth_service.dart';
import '../../../core/services/call_service.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/notification_manager.dart';
import '../../../core/services/notifications_unread_service.dart';
import '../../../core/services/predictive_cache_service.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../../core/services/session_identity_guard.dart';
import '../../../core/services/support_unread_service.dart';
import '../../../core/utils/mock_data.dart';
import 'dashboard_birthday_helper.dart';

/// Handles post-frame verification, photo enforcement, listeners, and one-time main page trigger.
class DashboardStartupHelper {
  static final Set<String> _mainPageTriggeredKeys = {};

  static Future<void> triggerMainPageWelcomeOnce(
      BuildContext context, String userId, String email) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);
    final key =
        'main_page_welcome_${cleanEmail.isNotEmpty ? cleanEmail : userId}';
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
      debugPrint(
          '[DashboardStartupHelper] Main Page welcome notification triggered ONCE for $key.');
    } catch (e) {
      debugPrint('Main page trigger flag notice: $e');
    }
  }

  static Future<void> runStartupChecks(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fbUser =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      final me = MockData().currentUser;

      // Evict stale in-memory MockData user if it does not match active Firebase identity
      if (me != null &&
          fbUser != null &&
          !SessionIdentityGuard.profileMatchesFirebaseUser(me, fbUser)) {
        MockData().clearCurrentUserMemory();
      }

      // Always verify authoritative approval + waiting consent before allowing Main Screen
      final decision = await MainScreenAccessGuard.verifyAccess(
        userOverride: fbUser,
      );
      if (!context.mounted) return;

      if (!decision.isAllowed) {
        if (decision.status == MainScreenAccessStatus.deletedOrGuest) {
          MockData().clearCurrentUserMemory();
          await RegistrationRouteHelper.clearStaleSession();
        }
        if (context.mounted) {
          await MainScreenAccessGuard.redirectForDecision(
            context,
            decision.status,
          );
        }
        return;
      }

      final resolvedEmail = ProfileEmailLookupHelper.normalizeEmail(
        fbUser?.email ?? decision.verifiedProfile?['email']?.toString(),
      );
      final resolvedCanonicalUid = CanonicalIdentity.resolveEmailUid(
        email: resolvedEmail,
        fallbackUid: decision.effectiveUid.isNotEmpty
            ? decision.effectiveUid
            : fbUser?.uid,
        rawData: decision.verifiedProfile,
      );
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: resolvedCanonicalUid.isNotEmpty
            ? resolvedCanonicalUid
            : fbUser?.uid,
        email: resolvedEmail,
        consentAccepted: true,
      );

      final verifiedMe = MockData().currentUser;
      if (verifiedMe == null ||
          (fbUser != null &&
              !SessionIdentityGuard.profileMatchesFirebaseUser(
                  verifiedMe, fbUser))) {
        await MockData().refreshCurrentUserProfile();
      }

      if (context.mounted) {
        showDashboardBirthdayIfDue(context).catchError((e) {
          debugPrint('[DashboardStartupHelper] Birthday notice: $e');
        });
      }
      if (!context.mounted) return;
      PredictiveCacheService.instance.prewarmApp(context);
      final activeMe = MockData().currentUser;
      if (activeMe != null) {
        triggerMainPageWelcomeOnce(context, activeMe.id, activeMe.email)
            .catchError((e) {
          debugPrint('[DashboardStartupHelper] Welcome notice: $e');
        });
        SupportUnreadService.instance.init(activeMe.id, activeMe.email);
        NotificationsUnreadService.instance.init(activeMe.id);
        if (Firebase.apps.isNotEmpty && !kIsWeb) {
          await NotificationManager.instance.registerFCMToken(activeMe.id);
        }
      }
    } catch (e) {
      debugPrint(
          '[DashboardStartupHelper] Startup check error / timeout fallback: $e');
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
    if (Firebase.apps.isEmpty) return;
    final uid =
        FirebaseAuth.instance.currentUser?.uid ?? MockData().currentUser?.id;
    final email = MockData().currentUser?.email ??
        FirebaseAuth.instance.currentUser?.email;
    if ((uid != null && uid.isNotEmpty) ||
        (email != null && email.trim().isNotEmpty)) {
      CallService.instance.listenForIncomingCalls(uid ?? '', email);
    }
  }

  static Future<bool> authenticateSettings(BuildContext context) async {
    if (!await BiometricAuthService.instance.isAppLockEnabled()) return true;
    final ok = await BiometricAuthService.instance
        .authenticate(localizedReason: 'തുടരാൻ ഫോൺ ലോക്ക് ഉപയോഗിക്കുക');
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ആധികാരികത ഉറപ്പാക്കൽ പരാജയപ്പെട്ടു.')));
    }
    return ok;
  }
}
