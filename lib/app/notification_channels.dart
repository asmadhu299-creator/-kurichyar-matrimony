import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/bootstrap/notification_channels_data.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> setupLocalNotifications() async {
  const settings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    ),
  );
  try {
    await flutterLocalNotificationsPlugin.initialize(settings: settings);
  } catch (e) {
    debugPrint('Local Notifications init error: $e');
  }
  try {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      for (final oldId in kLegacyNotificationChannelIds) {
        await android.deleteNotificationChannel(channelId: oldId);
      }
      for (final channel in kAppNotificationChannels) {
        await android.createNotificationChannel(channel);
      }
    }
  } catch (e) {
    debugPrint('Notification channels setup error: $e');
  }
}
