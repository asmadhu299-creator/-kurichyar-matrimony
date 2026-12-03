import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/services/fcm_handler_service.dart';

/// Attaches an auth state change listener to sync FCM tokens whenever a user signs in.
void attachFcmAuthListener() {
  if (kIsWeb) return;
  try {
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user == null) return;
      try {
        await FcmHandlerService.instance.initialize();
        await FcmHandlerService.instance.syncTokenForCurrentUser(user.uid);
      } catch (e) {
        debugPrint('[fcm_token_listener] Token registration failed: $e');
      }
    }, onError: (e) {
      debugPrint('[fcm_token_listener] authStateChanges error: $e');
    });
  } catch (e) {
    debugPrint('[fcm_token_listener] Listener init warning: $e');
  }
}
