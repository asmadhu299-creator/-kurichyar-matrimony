import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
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
  await NotificationManager.showNotification(
    title: message.notification?.title ?? message.data['title'] ?? 'Notification',
    body: message.notification?.body ?? message.data['body'] ?? '',
  );
}

Future<void> setupFCM() async {
  try {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      await messaging.subscribeToTopic('all_users');
      debugPrint('Subscribed to all_users topic successfully!');
    }
  } catch (e) {
    debugPrint('setupFCM error: $e');
  }
}
