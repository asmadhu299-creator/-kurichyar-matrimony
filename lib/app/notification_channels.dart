import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

const List<AndroidNotificationChannel> _appChannels = [
  AndroidNotificationChannel(
    'high_importance_channel',
    'പ്രധാന അറിയിപ്പുകൾ (High Importance)',
    description: 'പുതിയ ഉപയോക്താക്കൾ, അപ്രൂവലുകൾ എന്നിവയ്ക്കുള്ള ചാനൽ',
    importance: Importance.max,
  ),
  AndroidNotificationChannel(
    'high_importance_channel_v8',
    'High Importance Notifications',
    description: 'This channel is used for important notifications.',
    importance: Importance.max,
  ),
  AndroidNotificationChannel(
    'kym_custom_sound_channel',
    'User Custom Sound Channel',
    description: 'Important match and message notifications.',
    importance: Importance.max,
  ),
  AndroidNotificationChannel(
    'kym_admin_alerts_channel',
    'Admin Critical Alerts',
    description: 'Realtime loud alerts for new user registrations',
    importance: Importance.max,
  ),
  AndroidNotificationChannel(
    'clan_high_importance_channel',
    'Tharavadu Clan Notifications',
    description: 'Notifications for clan status updates and chat messages',
    importance: Importance.max,
    enableLights: true,
  ),
  AndroidNotificationChannel(
    'app_updates',
    'App Updates (ആപ്പ് അപ്ഡേറ്റുകൾ)',
    description: 'Notifications for new app updates and releases',
    importance: Importance.high,
  ),
  AndroidNotificationChannel(
    'general_announcements',
    'General Announcements (പൊതു അറിയിപ്പുകൾ)',
    description: 'Community news, general announcements, and system alerts',
    importance: Importance.high,
  ),
];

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
      for (final oldId in const [
        'high_importance_channel_v3',
        'high_importance_channel_v4',
        'high_importance_channel_v6',
        'high_importance_channel_v7',
      ]) {
        await android.deleteNotificationChannel(channelId: oldId);
      }
      for (final channel in _appChannels) {
        await android.createNotificationChannel(channel);
      }
    }
  } catch (e) {
    debugPrint('Notification channels setup error: $e');
  }
}
