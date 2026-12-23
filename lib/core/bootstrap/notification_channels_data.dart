import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 31 Dedicated Android notification channels initialized on startup.
/// - 'kym_ch_match_ready' uses custom sound ('match_found').
/// - All other channels use standard system notification sound (sound: null).
const List<AndroidNotificationChannel> kAppNotificationChannels = [
  // 1. Match Ready & Compatibility Match (ONLY CUSTOM SOUND)
  AndroidNotificationChannel(
    'kym_ch_match_ready',
    'Match Ready & Matches (പൊരുത്തങ്ങൾ)',
    description: 'Notifications for new compatibility matches and Match Ready alerts',
    importance: Importance.max,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('match_found'),
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 2. OTP & Verification
  AndroidNotificationChannel(
    'kym_ch_otp',
    'OTP & Verification (ഒടിപി)',
    description: 'Verification OTPs and login security codes',
    importance: Importance.max,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 3. App Updates
  AndroidNotificationChannel(
    'kym_ch_app_updates',
    'App Updates (ആപ്പ് അപ്‌ഡേറ്റുകൾ)',
    description: 'App updates, new releases, and build availability',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 4. Admin Broadcasts & Announcements
  AndroidNotificationChannel(
    'kym_ch_admin_messages',
    'Admin Announcements (അഡ്മിൻ അറിയിപ്പുകൾ)',
    description: 'Admin messages and community announcements',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 5. Direct Chat Messages
  AndroidNotificationChannel(
    'kym_ch_chat_messages',
    'Direct Messages (ചാറ്റ് സന്ദേശങ്ങൾ)',
    description: 'Direct 1-on-1 member chat messages',
    importance: Importance.max,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 6. Tharavadu Family Chat
  AndroidNotificationChannel(
    'kym_ch_tharavadu_chat',
    'Tharavadu Family Chat (തറവാട് ചാറ്റ്)',
    description: 'Tharavadu clan room chat messages',
    importance: Importance.max,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // Private one-to-one admin support, separate from member and clan chats.
  AndroidNotificationChannel(
    'admin_support_channel',
    'Admin Support (അഡ്മിൻ സപ്പോർട്ട്)',
    description: 'Private replies from Admin Support',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    showBadge: true,
  ),

  // 7. Profile Approval & Status
  AndroidNotificationChannel(
    'kym_ch_profile_approval',
    'Profile Approval (പ്രൊഫൈൽ അപ്രൂവൽ)',
    description: 'Profile review and approval status updates',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 8. Payments & Transactions
  AndroidNotificationChannel(
    'kym_ch_payments',
    'Payments & Receipts (ഇടപാടുകൾ)',
    description: 'Payment receipts, subscription, and escrow updates',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 9. Tharavadu Feed Posts
  AndroidNotificationChannel(
    'kym_ch_tharavadu_feed',
    'Tharavadu Feed (തറവാട് ഫീഡ്)',
    description: 'Tharavadu feed posts and community updates',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 10. Tharavadu Status & Stories
  AndroidNotificationChannel(
    'kym_ch_tharavadu_status',
    'Tharavadu Stories (തറവാട് സ്റ്റാറ്റസ്)',
    description: 'Tharavadu status and story updates',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 11. Security Alerts
  AndroidNotificationChannel(
    'kym_ch_security_alerts',
    'Security Alerts (സുരക്ഷാ മുന്നറിയിപ്പുകൾ)',
    description: 'Security alerts and anti-leak policy notices',
    importance: Importance.max,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 12. Express Interest
  AndroidNotificationChannel(
    'kym_ch_interest_express',
    'Express Interest (താല്പര്യങ്ങൾ)',
    description: 'Express interest requests received or sent',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 13. Interest Acceptance
  AndroidNotificationChannel(
    'kym_ch_interest_accept',
    'Interest Accepted (താല്പര്യം സ്വീകരിച്ചു)',
    description: 'Notifications when a member accepts your interest',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),

  // 14. Call Requests & Signals
  AndroidNotificationChannel(
    'kym_ch_call_requests',
    'Calls & Requests (കോൾ അഭ്യർത്ഥനകൾ)',
    description: 'Audio call signals and communication requests',
    importance: Importance.max,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 15. Admin Connect
  AndroidNotificationChannel(
    'kym_ch_admin_connect',
    'Admin Connect (അഡ്മിൻ കണക്റ്റ്)',
    description: 'Admin connect assistance and matchmaker requests',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 16. Photo Requests
  AndroidNotificationChannel(
    'kym_ch_photo_requests',
    'Photo Requests (ഫോട്ടോ അഭ്യർത്ഥനകൾ)',
    description: 'Photo view permission requests',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 17. Document Verification
  AndroidNotificationChannel(
    'kym_ch_document_verify',
    'Document Verification (രേഖകളുടെ വെരിഫിക്കേഷൻ)',
    description: 'ID document verification status',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 18. Family Tree
  AndroidNotificationChannel(
    'kym_ch_family_tree',
    'Family Tree (കുടുംബവൃക്ഷം)',
    description: 'Family tree member additions and updates',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 19. Package Promotions
  AndroidNotificationChannel(
    'kym_ch_promotions',
    'Promotional Offers (പ്രൊമോഷനുകൾ)',
    description: 'Package offers and membership discounts',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 20. 3D Coin Promotions
  AndroidNotificationChannel(
    'kym_ch_coin_promotions',
    'Coin Promotions (3D കോയിൻ പ്രൊമോഷൻ)',
    description: '3D coin slot ad activation and queue status',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 21. Daily Recommendations
  AndroidNotificationChannel(
    'kym_ch_daily_recommendations',
    'Daily Recommendations (ദിനചര്യ നിർദ്ദേശങ്ങൾ)',
    description: 'Daily recommended profiles for you',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 22. Profile Views
  AndroidNotificationChannel(
    'kym_ch_viewed_profile',
    'Profile Views (പ്രൊഫൈൽ സന്ദർശനങ്ങൾ)',
    description: 'Who viewed your profile alerts',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 23. Shortlist Alerts
  AndroidNotificationChannel(
    'kym_ch_shortlisted',
    'Shortlist Alerts (ഷോർട്ട്‌ലിസ്റ്റ് വിവരങ്ങൾ)',
    description: 'Who shortlisted your profile',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 24. Astrology & Horoscope
  AndroidNotificationChannel(
    'kym_ch_astrology_horoscope',
    'Astrology & Horoscope (ജാതക പൊരുത്തം)',
    description: 'Porutham score and horoscope updates',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 25. Event Reminders
  AndroidNotificationChannel(
    'kym_ch_event_reminders',
    'Event Reminders (ചടങ്ങ് ഓർമ്മപ്പെടുത്തലുകൾ)',
    description: 'Community meetups and event reminders',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 26. Account Corrections
  AndroidNotificationChannel(
    'kym_ch_account_corrections',
    'Correction Required (തിരുത്തലുകൾ)',
    description: 'Profile data correction notices',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 27. Guest Hub
  AndroidNotificationChannel(
    'kym_ch_guest_hub',
    'Guest Hub (ഗെസ്റ്റ് ഹബ്)',
    description: 'Guest hub and visitor interaction alerts',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 28. Panthi / Bandhu Moiety Hub
  AndroidNotificationChannel(
    'kym_ch_moiety_panthi',
    'Moiety Hub (പന്തി / ബന്ധു ഹബ്)',
    description: 'Panthi and Bandhu moiety updates',
    importance: Importance.defaultImportance,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 29. Support Desk & Tickets
  AndroidNotificationChannel(
    'kym_ch_support_tickets',
    'Support Desk (സഹായ കേന്ദ്രം)',
    description: 'Help desk ticket responses and customer support',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
  ),

  // 30. General System Default
  AndroidNotificationChannel(
    'kym_ch_system_general',
    'System Alerts (സിസ്റ്റം അറിയിപ്പുകൾ)',
    description: 'System maintenance and general alerts',
    importance: Importance.high,
    playSound: true,
    audioAttributesUsage: AudioAttributesUsage.notification,
    enableVibration: true,
    showBadge: true,
  ),
];

/// Old channels to delete on startup so Android recreates new dedicated channels.
const List<String> kLegacyNotificationChannelIds = [
  'high_importance_channel',
  'high_importance_channel_v2',
  'high_importance_channel_v3',
  'high_importance_channel_v4',
  'high_importance_channel_v6',
  'high_importance_channel_v7',
  'high_importance_channel_v8',
  'kurichiyar_chat_channel',
  'kurichiyar_chat_channel_v2',
  'kurichiyar_matches_channel',
  'kurichiyar_matches_channel_v2',
  'kurichiyar_payments_channel',
  'kurichiyar_payments_channel_v2',
  'kurichiyar_security_channel',
  'kurichiyar_security_channel_v2',
  'clan_high_importance_channel',
  'clan_high_importance_channel_v2',
  'app_updates',
  'app_updates_v2',
  'general_announcements',
  'general_announcements_v2',
  'match_alert_channel',
  'matrimony_alerts_channel',
  'kym_custom_sound_channel',
  'kym_admin_alerts_channel',
  'kurichiyar_announcements_channel',
];
