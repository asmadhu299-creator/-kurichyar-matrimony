import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/security/window_security_service.dart';
import '../core/services/app_service.dart';
import '../core/services/community_service.dart';
import '../core/services/fcm_handler_service.dart';
import '../core/services/in_app_update_service.dart';
import '../core/services/notification_manager.dart';
import '../core/services/status_service.dart';
import '../core/services/support_contact_service.dart';
import '../core/services/registration_route_helper.dart';
import '../features/clan_feed/tharavadu_list.dart';

StreamSubscription<User?>? startKurichiyarRuntimeSubscriptions(
  BuildContext context,
  bool Function() isMounted,
) {
  try {
    WindowSecurityService.initializeGlobalSecurity();
    bool sawAuthenticatedUser = FirebaseAuth.instance.currentUser != null;
    final sub = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        if (user != null) {
          sawAuthenticatedUser = true;
          if (!user.isAnonymous) {
            NotificationManager.instance.registerFCMToken(user.uid);
            FcmHandlerService.instance.syncTokenForCurrentUser(user.uid);
          }
        } else if (sawAuthenticatedUser) {
          sawAuthenticatedUser = false;
          RegistrationRouteHelper.clearStaleSession();
        }
      },
      onError: (e) => debugPrint('[KurichiyarMatrimonyApp] Auth error: $e'),
    );
    CommunityService.instance.subscribeToUpdates();
    StatusService.instance.subscribeToStatuses();
    TharavaduService.instance.syncClans(
      maxRetries: 5,
      retryDelay: const Duration(seconds: 4),
    );
    SupportContactService.instance.startListening();
    InAppUpdateService.instance.initRealtimeUpdateListener();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isMounted()) AppService.checkDirectUpdate(context);
    });
    return sub;
  } catch (e) {
    debugPrint('[KurichiyarMatrimonyApp] initState error: $e');
    return null;
  }
}
