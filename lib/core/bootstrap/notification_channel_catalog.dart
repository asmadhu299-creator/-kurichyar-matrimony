import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../localization/app_lang.dart';
import 'notification_channel_names_en.dart';
import 'notification_channel_names_hi.dart';
import 'notification_channel_names_ml.dart';

const _specs = <({String id, Importance level, bool badge, bool match})>[
  (id: 'kym_ch_match_ready', level: Importance.max, badge: true, match: true),
  (id: 'kym_ch_otp', level: Importance.max, badge: true, match: false),
  (id: 'kym_ch_app_updates', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_admin_messages', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_chat_messages', level: Importance.max, badge: true, match: false),
  (id: 'kym_ch_tharavadu_chat', level: Importance.max, badge: true, match: false),
  (id: 'admin_support_channel', level: Importance.max, badge: true, match: false),
  (id: 'kym_ch_profile_approval', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_payments', level: Importance.high, badge: false, match: false),
  (id: 'kym_ch_tharavadu_feed', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_tharavadu_status', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_security_alerts', level: Importance.max, badge: false, match: false),
  (id: 'kym_ch_interest_express', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_interest_accept', level: Importance.high, badge: true, match: false),
  (id: 'kym_ch_call_requests', level: Importance.max, badge: false, match: false),
  (id: 'kym_ch_admin_connect', level: Importance.high, badge: false, match: false),
  (id: 'kym_ch_photo_requests', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_document_verify', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_family_tree', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_promotions', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_coin_promotions', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_daily_recommendations', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_viewed_profile', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_shortlisted', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_astrology_horoscope', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_event_reminders', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_account_corrections', level: Importance.high, badge: false, match: false),
  (id: 'kym_ch_guest_hub', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_moiety_panthi', level: Importance.defaultImportance, badge: false, match: false),
  (id: 'kym_ch_support_tickets', level: Importance.high, badge: false, match: false),
  (id: 'kym_ch_system_general', level: Importance.high, badge: true, match: false),
];

List<AndroidNotificationChannel> buildNotificationChannels(AppLang lang) {
  final names = switch (lang) {
    AppLang.en => notificationChannelNamesEn,
    AppLang.ml => notificationChannelNamesMl,
    AppLang.hi => notificationChannelNamesHi,
  };
  return [for (final spec in _specs)
    AndroidNotificationChannel(spec.id, names[spec.id]!,
      description: 'App notification channel', importance: spec.level,
      playSound: true,
      sound: spec.match ? const RawResourceAndroidNotificationSound('match_found') : null,
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: true, showBadge: spec.badge)];
}

String notificationChannelName(AppLang lang, String id) => switch (lang) {
  AppLang.en => notificationChannelNamesEn[id]!,
  AppLang.ml => notificationChannelNamesMl[id]!,
  AppLang.hi => notificationChannelNamesHi[id]!,
};
