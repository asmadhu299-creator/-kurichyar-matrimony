import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../localization/app_lang.dart';
import 'notification_channel_catalog.dart';

export 'notification_channel_catalog.dart' show notificationChannelName;
export 'notification_channel_names_en.dart' show notificationChannelNamesEn;
export 'notification_channel_names_hi.dart' show notificationChannelNamesHi;
export 'notification_channel_names_ml.dart' show notificationChannelNamesMl;

/// Names are selected only from the active application language.
List<AndroidNotificationChannel> get kAppNotificationChannels =>
    buildNotificationChannels(activeAppLang());

const List<String> kLegacyNotificationChannelIds = [
  'high_importance_channel', 'high_importance_channel_v2',
  'high_importance_channel_v3', 'high_importance_channel_v4',
  'high_importance_channel_v6', 'high_importance_channel_v7',
  'high_importance_channel_v8', 'kurichiyar_chat_channel',
  'kurichiyar_chat_channel_v2', 'kurichiyar_matches_channel',
  'kurichiyar_matches_channel_v2', 'kurichiyar_payments_channel',
  'kurichiyar_payments_channel_v2', 'kurichiyar_security_channel',
  'kurichiyar_security_channel_v2', 'clan_high_importance_channel',
  'clan_high_importance_channel_v2', 'app_updates', 'app_updates_v2',
  'general_announcements', 'general_announcements_v2', 'match_alert_channel',
  'matrimony_alerts_channel', 'kym_custom_sound_channel',
  'kym_admin_alerts_channel', 'kurichiyar_announcements_channel',
];
