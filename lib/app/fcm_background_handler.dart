import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import '../core/services/fcm_handler_service.dart';
import '../core/services/notification_manager.dart';
import '../firebase_options.dart';
import 'notification_channels.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint(
    'FCM_DEBUG: Received BACKGROUND message: ${message.notification?.title}',
  );
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await setupLocalNotifications();
  final rawType = message.data['type']?.toString();
  final lowerType = (rawType ?? '').trim().toLowerCase();
  final isDirectRouteType = lowerType == 'admin_pending_review' ||
      lowerType == 'community_obituary' ||
      lowerType == 'community_announcement' ||
      lowerType == 'community_post' ||
      lowerType == 'obituary' ||
      lowerType == 'admin_community_pending';
  await NotificationManager.showNotification(
    title: message.notification?.title ?? message.data['title'] ?? 'Notification',
    body: message.notification?.body ?? message.data['body'] ?? '',
    type: rawType,
    payload: isDirectRouteType
        ? lowerType
        : (message.data['sender_id']?.toString() ??
            message.data['match_id']?.toString() ??
            message.data['userId']?.toString()),
    soundName: message.data['sound_name']?.toString() ??
        message.data['sound']?.toString(),
  );
}

Future<void> setupFCM() async {
  try {
    await FcmHandlerService.instance.initialize();
  } catch (e) {
    debugPrint('[fcm_background_handler] setupFCM error: $e');
  }
}
