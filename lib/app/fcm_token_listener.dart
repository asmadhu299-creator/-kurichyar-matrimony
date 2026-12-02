import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

void attachFcmAuthListener() {
  if (kIsWeb) return;
  try {
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user == null) return;
      try {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(user.uid)
              .set({
            'fcm_token': token,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } catch (e) {
        debugPrint('FCM token auto-registration failed: $e');
      }
    }, onError: (e) {
      debugPrint('[fcm_token_listener] authStateChanges error: $e');
    });
  } catch (e) {
    debugPrint('Auth state listener init warning: $e');
  }
}
