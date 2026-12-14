import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../firebase_options.dart';
import '../services/call_privacy_patterns.dart';
import '../services/call_signal_guard.dart';
import '../services/fcm_call_guard_helper.dart';
import '../services/fcm_handler_service.dart';
import '../services/notification_manager.dart';
import 'notification_channels_data.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await setupLocalNotifications();

  if (FcmCallGuardHelper.isIncomingCallPush(message.data)) {
    final allow = await FcmCallGuardHelper.shouldDisplayPushCall(
      message,
      firestore: FirebaseFirestore.instance,
    );
    if (!allow) return;

    final callId = (message.data['call_id'] ?? message.data['callId'] ?? '')
        .toString()
        .trim();
    if (callId.isEmpty) return;
    final callType =
        (message.data['call_type'] ?? 'audio').toString().toLowerCase();
    final isVideo = message.data['type']?.toString().toUpperCase() == 'VIDEO_CALL' ||
        callType == 'video';
    final remainingMs =
        CallSignalGuard.remainingActiveSeconds(message.data).clamp(5, 45) * 1000;
    await FlutterCallkitIncoming.showCallkitIncoming(
      CallKitParams(
        id: callId,
        nameCaller: CallPrivacyPatterns.redactPhoneFromName(
          message.data['caller_name']?.toString() ?? 'അഡ്മിൻ സപ്പോർട്ട്',
        ),
        appName: 'Kurichiyar Matrimony',
        type: isVideo ? 1 : 0,
        duration: remainingMs,
        textAccept: 'സ്വീകരിക്കുക',
        textDecline: 'കട്ട് ചെയ്യുക',
        extra: <String, dynamic>{
          'call_id': callId,
          'caller_id': message.data['caller_id']?.toString() ?? '',
          'call_type': callType,
        },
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
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('[NotificationTap] Local notification response: ${response.payload}');
        NotificationManager.handleNotificationTapPayload(response.payload);
      },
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
    await FcmHandlerService.instance.initialize();
  } catch (e) {
    debugPrint('setupFCM error: $e');
  }
}
