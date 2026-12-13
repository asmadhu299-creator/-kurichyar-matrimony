import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'notification_manager.dart';

/// Centralized service for Firebase Cloud Messaging (FCM).
/// Manages token registration, auto-refresh, foreground, background, and terminated tap handlers.
class FcmHandlerService {
  FcmHandlerService._();
  static final FcmHandlerService instance = FcmHandlerService._();

  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _onMessageSubscription;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSubscription;
  bool _isInitialized = false;

  /// Initializes FCM permissions, topics, token registration, refresh listeners, and handlers.
  Future<void> initialize() async {
    if (_isInitialized || kIsWeb) return;
    _isInitialized = true;

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        await messaging.subscribeToTopic('all_users');
        debugPrint('[FcmHandlerService] Subscribed to all_users topic');
      }

      await syncTokenForCurrentUser();
      _listenToTokenRefresh();
      _setupForegroundMessageHandler();
      _setupNotificationTapHandlers();
    } catch (e) {
      debugPrint('[FcmHandlerService] Init error: $e');
    }
  }

  /// Syncs FCM token for the currently authenticated user to Firestore.
  Future<void> syncTokenForCurrentUser([String? uid]) async {
    try {
      final targetUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
      if (targetUid == null || targetUid.isEmpty) return;

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveTokenToFirestore(targetUid, token);
      }
    } catch (e) {
      debugPrint('[FcmHandlerService] Token sync error: $e');
    }
  }

  void _listenToTokenRefresh() {
    _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        await _saveTokenToFirestore(uid, newToken);
      }
    }, onError: (e) {
      debugPrint('[FcmHandlerService] Token refresh notice: $e');
    });
  }

  Future<void> _saveTokenToFirestore(String uid, String token) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      final data = {
        'fcm_token': token,
        'fcmToken': token,
        'updated_at': FieldValue.serverTimestamp(),
      };
      batch.set(FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(uid), data, SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('users').doc(uid), data, SetOptions(merge: true));
      await batch.commit();
      debugPrint('[FcmHandlerService] Persisted fresh FCM token for $uid');
    } catch (e) {
      debugPrint('[FcmHandlerService] Firestore token save notice: $e');
    }
  }

  void _setupForegroundMessageHandler() {
    _onMessageSubscription?.cancel();
    _onMessageSubscription = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('[FcmHandlerService] Foreground push received: ${message.notification?.title}');
      final title = message.notification?.title ?? message.data['title'] ?? 'അറിയിപ്പ്';
      final body = message.notification?.body ?? message.data['body'] ?? '';
      NotificationManager.showNotification(
        title: title,
        body: body,
        type: message.data['type']?.toString(),
        payload: message.data['sender_id']?.toString() ?? message.data['room_id']?.toString(),
      );
    }, onError: (e) {
      debugPrint('[FcmHandlerService] OnMessage notice: $e');
    });
  }

  void _setupNotificationTapHandlers() {
    // 1. App opened from background state via notification tap
    _onMessageOpenedAppSubscription?.cancel();
    _onMessageOpenedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handlePushNavigation(message);
    }, onError: (e) {
      debugPrint('[FcmHandlerService] OnMessageOpenedApp notice: $e');
    });

    // 2. App opened from terminated state via notification tap
    FirebaseMessaging.instance.getInitialMessage().then((initialMessage) {
      if (initialMessage != null) {
        _handlePushNavigation(initialMessage);
      }
    }).catchError((e) {
      debugPrint('[FcmHandlerService] Initial message notice: $e');
    });
  }

  void _handlePushNavigation(RemoteMessage message) {
    debugPrint('[FcmHandlerService] Navigating from push tap payload: ${message.data}');
    NotificationManager.handleNotificationTapPayload(
      message.data['type'] ?? message.data['payload'],
      data: <String, dynamic>{
        if (message.notification?.title != null) 'title': message.notification!.title,
        if (message.notification?.body != null) 'body': message.notification!.body,
        ...message.data,
      },
    );
  }

  /// Cleanly disposes and cancels all FCM stream subscriptions.
  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _onMessageSubscription?.cancel();
    _onMessageSubscription = null;
    _onMessageOpenedAppSubscription?.cancel();
    _onMessageOpenedAppSubscription = null;
    _isInitialized = false;
  }
}
