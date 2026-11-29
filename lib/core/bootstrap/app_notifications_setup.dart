import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../firebase_options.dart';
import '../services/notification_manager.dart';
import 'notification_channels_data.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await setupLocalNotifications();

  final type = message.data['type']?.toString().toUpperCase() ?? '';
  if (type == 'CALL' ||
      type == 'INCOMING_CALL' ||
      type == 'AUDIO_CALL' ||
      type == 'VIDEO_CALL') {
    final callId = message.data['call_id']?.toString() ??
        'call_${DateTime.now().millisecondsSinceEpoch}';
    final isVideo = type == 'VIDEO_CALL' ||
        message.data['call_type']?.toString().toLowerCase() == 'video';
    await FlutterCallkitIncoming.showCallkitIncoming(
      CallKitParams(
        id: callId,
        nameCaller: message.data['caller_name']?.toString() ?? 'കുറിച്ച്യർ മാട്രിമോണി',
        appName: 'Kurichiyar Matrimony',
        type: isVideo ? 1 : 0,
        duration: 35000,
        textAccept: 'സ്വീകരിക്കുക',
        textDecline: 'കട്ട് ചെയ്യുക',
        extra: <String, dynamic>{'call_id': callId},
      ),
    );
    return;
  }

  // If FCM already included a system `notification` block, Android displays it
  // via the v2 channel; only show local notification for data-only pushes.
  if (message.notification != null) return;

  final title = message.data['title']?.toString() ?? 'പുതിയ അറിയിപ്പ്';
  final body = message.data['body']?.toString() ?? '';
  final soundName =
      message.data['sound_name']?.toString() ?? message.data['sound']?.toString();

  await NotificationManager.showNotification(
    title: title,
    body: body,
    type: message.data['type']?.toString(),
    payload: message.data['sender_id']?.toString() ??
        message.data['match_id']?.toString() ??
        message.data['userId']?.toString(),
    soundName: soundName,
  );
}

Future<void> setupLocalNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosSettings = DarwinInitializationSettings(
    requestSoundPermission: true,
    requestBadgePermission: true,
    requestAlertPermission: true,
  );
  try {
    await flutterLocalNotificationsPlugin.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );
    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      for (final legacyId in kLegacyNotificationChannelIds) {
        await androidPlugin.deleteNotificationChannel(channelId: legacyId);
      }
      for (final channel in kAppNotificationChannels) {
        await androidPlugin.createNotificationChannel(channel);
      }
    }
  } catch (e) {
    debugPrint('Local Notifications init error: $e');
  }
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
    }
  } catch (e) {
    debugPrint('setupFCM error: $e');
  }
}
