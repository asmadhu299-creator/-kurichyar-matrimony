import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'fcm_http_helper.dart';
import 'matching_service.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../../features/agent_dashboard/agent_dashboard_shell.dart';
import '../../features/calls/incoming_call_dialog.dart';
import '../../features/calls/services/call_accept_navigation_helper.dart';
import '../../features/calls/webrtc_incoming_call_screen.dart';
import '../widgets/kurichiyar_matrimony_app.dart';
import '../bootstrap/app_notifications_setup.dart';
import '../bootstrap/notification_channels_data.dart';
import 'call_privacy_patterns.dart';
import 'support_contact_service.dart';
import 'call_service.dart';
import 'call_signal_guard.dart';
import 'fcm_call_guard_helper.dart';
import 'fcm_token_sync_helper.dart';
import 'profile_email_lookup_helper.dart';
import 'notification_recipient_guard.dart';

class NotificationManager {
  NotificationManager._();
  static final NotificationManager instance = NotificationManager._();

  static String? currentActiveChatId;

  static void playNotificationTone([String? soundName]) {
    try {
      final rawClean = (soundName ?? '')
          .trim()
          .replaceAll('.mp3', '')
          .replaceAll('.wav', '')
          .toLowerCase();

      // Only Match Ready / compatibility match notification uses custom match_found sound asset
      if (rawClean == 'match_found' ||
          rawClean == 'match_ready' ||
          rawClean == 'new_match') {
        try {
          final player = AudioPlayer();
          player.play(AssetSource('sounds/match_found.wav')).then((_) {
            player.onPlayerComplete.first.then((_) => player.dispose());
          }).catchError((_) {
            player.play(AssetSource('sounds/match_found.mp3')).then((_) {
              player.onPlayerComplete.first.then((_) => player.dispose());
            }).catchError((_) {});
          });
          return;
        } catch (_) {}
      }

      // All other 29 notification types use standard system default notification sound
      try {
        FlutterRingtonePlayer().playNotification();
      } catch (_) {}
    } catch (e) {
      debugPrint('[NotificationManager] Tone error: $e');
    }
  }

  /// Navigates directly to Notification Center when a notification is tapped.
  /// If it is an update notification, passes `trigger_update: true` to present update sheet right away.
  static void handleNotificationTapPayload(dynamic payload,
      {Map<String, dynamic>? data}) {
    final Map<String, dynamic> combinedData = {};
    if (data != null) combinedData.addAll(data);

    final String rawStr = (payload ?? '').toString();
    final String type =
        (combinedData['type'] ?? rawStr).toString().toLowerCase();
    final String title = (combinedData['title'] ?? '').toString().toLowerCase();
    final String body = (combinedData['body'] ?? '').toString().toLowerCase();

    final bool isUpdate = type.contains('update') ||
        type.contains('app_update') ||
        type.contains('version_update') ||
        title.contains('update') ||
        title.contains('അപ്ഡേറ്റ്') ||
        body.contains('update') ||
        body.contains('അപ്ഡേറ്റ്') ||
        rawStr.contains('app_update') ||
        rawStr.contains('update');

    final navState = appNavigatorKey.currentState;
    if (navState != null) {
      if (type == 'admin_pending_review' ||
          rawStr.toLowerCase().contains('admin_pending_review')) {
        navState.push(
          MaterialPageRoute(builder: (_) => const AgentDashboardShell()),
        );
        return;
      }
      final String route =
          (combinedData['route'] ?? '').toString().trim().toLowerCase();
      final bool isCommunityPost = type == 'community_obituary' ||
          type == 'community_announcement' ||
          type == 'community_post' ||
          type == 'obituary' ||
          type == 'admin_community_pending' ||
          route == '/community' ||
          rawStr.toLowerCase().contains('community_obituary') ||
          rawStr.toLowerCase().contains('community_announcement') ||
          rawStr.toLowerCase().contains('admin_community_pending');
      if (isCommunityPost) {
        navState.pushNamed(
          '/community',
          arguments: <String, dynamic>{
            'payload': rawStr,
            ...combinedData,
          },
        );
        return;
      }
      navState.pushNamed(
        '/notification_center',
        arguments: <String, dynamic>{
          'trigger_update': isUpdate,
          'payload': rawStr,
          ...combinedData,
        },
      );
    }
  }

  /// Initialize FCM permissions, Android Notification Channel, and foreground listener.
  Future<void> init() async {
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        provisional: false,
        sound: true,
      );

      final androidPlugin =
          flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        for (final legacyId in kLegacyNotificationChannelIds) {
          await androidPlugin.deleteNotificationChannel(channelId: legacyId);
        }
        for (final channel in kAppNotificationChannels) {
          await androidPlugin.createNotificationChannel(channel);
        }
      }

      // Enable heads-up banner display & sound when app is in foreground
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Listen for native CallKit incoming events (Accept, Decline, Timeout)
      try {
        FlutterCallkitIncoming.onEvent.listen((CallEvent? event) async {
          if (event == null) return;
          debugPrint('[CALLKIT_EVENT] ${event.event}');
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

          switch (event.event) {
            case Event.actionCallAccept:
              try {
                FlutterRingtonePlayer().stop();
              } catch (_) {}

              final callId = event.body?['extra']?['call_id']?.toString() ??
                  event.body?['id']?.toString() ??
                  '';
              final callerId =
                  event.body?['extra']?['caller_id']?.toString() ?? '';
              final callerName = CallPrivacyPatterns.redactPhoneFromName(
                event.body?['nameCaller']?.toString() ??
                    'കുറിച്ച്യർ ഉപയോക്താവ്',
              );
              final rawCallType =
                  event.body?['extra']?['call_type']?.toString() ?? '';
              final isWebRtc = rawCallType == 'webrtc_voip';
              final callType = (event.body?['type'] == 1) ? 'video' : 'audio';

              if (callId.isNotEmpty) {
                await CallSignalGuard.instance.markHandled(callId);
                IncomingCallDialog.dismissIfActive(callId);
              }
              if (callId.isNotEmpty && appNavigatorKey.currentState != null) {
                if (isWebRtc) {
                  appNavigatorKey.currentState!.push(
                    MaterialPageRoute(
                      builder: (_) => WebRtcIncomingCallScreen(
                        callId: callId,
                        callerName: callerName,
                        currentUserId: currentUserId,
                      ),
                    ),
                  );
                } else {
                  await CallAcceptNavigationHelper.acceptAndOpenCall(
                    navigator: appNavigatorKey.currentState!,
                    callId: callId,
                    callerId: callerId,
                    callerName: callerName,
                    callType: callType,
                    currentUserId: currentUserId,
                  );
                }
              }
              break;

            case Event.actionCallDecline:
              try {
                FlutterRingtonePlayer().stop();
              } catch (_) {}
              final callId = event.body?['extra']?['call_id']?.toString() ??
                  event.body?['id']?.toString() ??
                  '';
              if (callId.isNotEmpty) {
                await CallService.instance.rejectCallSession(
                  callId,
                  currentUserId,
                );
              }
              break;

            case Event.actionCallTimeout:
              try {
                FlutterRingtonePlayer().stop();
              } catch (_) {}
              final callId = event.body?['extra']?['call_id']?.toString() ??
                  event.body?['id']?.toString() ??
                  '';
              if (callId.isNotEmpty) {
                await CallService.instance.timeoutCallSession(
                  callId,
                  currentUserId,
                );
              }
              break;

            case Event.actionCallEnded:
              try {
                FlutterRingtonePlayer().stop();
              } catch (_) {}
              final endedId = event.body?['extra']?['call_id']?.toString() ??
                  event.body?['id']?.toString() ??
                  '';
              if (endedId.isNotEmpty) {
                await CallSignalGuard.instance.markHandled(endedId);
                IncomingCallDialog.dismissIfActive(endedId);
              }
              break;

            default:
              break;
          }
        });
      } catch (e) {
        debugPrint('[CALLKIT] onEvent listen error: $e');
      }

      // Listen for foreground notifications and display high-importance local alert
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        debugPrint(
          "FCM_DEBUG: Received FOREGROUND message: ${message.notification?.title}",
        );

        final type = message.data['type']?.toString().toUpperCase();
        if (FcmCallGuardHelper.isIncomingCallPush(message.data)) {
          final allow = await FcmCallGuardHelper.shouldDisplayPushCall(
            message,
            firestore: FirebaseFirestore.instance,
          );
          if (!allow) return;

          final callId = (message.data['call_id'] ??
                  message.data['callId'] ??
                  message.data['id'] ??
                  '')
              .toString()
              .trim();
          if (callId.isEmpty) return;
          final callerId = message.data['caller_id']?.toString() ?? '';
          final callerName = CallPrivacyPatterns.redactPhoneFromName(
            message.data['caller_name']?.toString() ?? 'അഡ്മിൻ സപ്പോർട്ട്',
          );
          final callType =
              (message.data['call_type'] ?? 'audio').toString().toLowerCase();
          final isWebRtc =
              callType == 'webrtc_voip' || type == 'INCOMING_WEBRTC_CALL';
          final isVideo = callType == 'video' || type == 'VIDEO_CALL';
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
          final remainingSec =
              CallSignalGuard.remainingActiveSeconds(message.data).clamp(5, 45);

          // Play system ringtone
          try {
            FlutterRingtonePlayer().playRingtone(looping: true);
          } catch (e) {
            debugPrint('Foreground ringtone error: $e');
          }

          // Show in-app call dialog
          final navContext = appNavigatorKey.currentContext;
          if (navContext != null && navContext.mounted) {
            IncomingCallDialog.show(
              navContext,
              callId: callId,
              callerId: callerId,
              callerName: callerName,
              callType:
                  isWebRtc ? 'webrtc_voip' : (isVideo ? 'video' : 'audio'),
              currentUserId: currentUserId,
              isWebRtcVoip: isWebRtc,
              autoDismissSeconds: remainingSec,
            );
          }

          // Also trigger native CallKit overlay
          try {
            final CallKitParams params = CallKitParams(
              id: callId,
              nameCaller: callerName,
              appName: 'Kurichiyar Matrimony',
              avatar: 'assets/images/logo_kym.png',
              handle: 'കമ്മ്യൂണിറ്റി സുരക്ഷിത കോൾ',
              type: isVideo ? 1 : 0,
              duration: remainingSec * 1000,
              textAccept: 'സ്വീകരിക്കുക',
              textDecline: 'കട്ട് ചെയ്യുക',
              extra: <String, dynamic>{
                'call_id': callId,
                'caller_id': callerId,
                'call_type': callType,
              },
              android: const AndroidParams(
                isCustomNotification: true,
                isShowLogo: false,
                ringtonePath: 'system_ringtone_default',
                backgroundColor: '#0F172A',
                actionColor: '#4CAF50',
                textColor: '#FFFFFF',
                incomingCallNotificationChannelName: 'In-App Mediated Calls',
              ),
            );
            FlutterCallkitIncoming.showCallkitIncoming(params);
          } catch (e) {
            debugPrint('Foreground CallKit trigger error: $e');
          }
          return;
        }

        final senderId = message.data['sender_id']?.toString() ??
            message.data['userId']?.toString();
        final isCurrentChat =
            senderId != null && senderId == currentActiveChatId;

        // --- AUDIO & HAPTIC PLAYBACK FOR HEADS-UP ALERT ---
        if (!isCurrentChat) {
          try {
            final soundName =
                message.data['sound_name'] ?? message.data['tone_category'];
            playNotificationTone(soundName?.toString());
            HapticFeedback.mediumImpact();
          } catch (e) {
            debugPrint("FCM_DEBUG: Audio fallback failed: $e");
          }
        }
        // ----------------------------------

        final title = message.notification?.title ??
            message.data['title'] ??
            'പുതിയ അറിയിപ്പ്';
        final body = message.notification?.body ?? message.data['body'] ?? '';
        final notifId = message.notification?.hashCode ?? message.hashCode;

        final rawType = message.data['type']?.toString();
        final lowerType = (rawType ?? '').trim().toLowerCase();
        final isDirectRouteType = lowerType == 'admin_pending_review' ||
            lowerType == 'community_obituary' ||
            lowerType == 'community_announcement' ||
            lowerType == 'community_post' ||
            lowerType == 'obituary' ||
            lowerType == 'admin_community_pending';
        showNotification(
          id: notifId,
          title: title,
          body: body,
          type: rawType,
          payload: isDirectRouteType
              ? lowerType
              : (message.data['sender_id'] ??
                  message.data['match_id'] ??
                  message.data['userId']),
          soundName: message.data['sound_name'] ??
              message.data['sound'] ??
              message.data['tone_category'],
        );
      }, onError: (e) {
        debugPrint('FCM_DEBUG onMessage error: $e');
      });

      // Listen for messages opened from background (when user taps notification)
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('FCM_NOTIFICATION_TAP: ${message.notification?.title}');
        handleNotificationTapPayload(
          message.data['type'] ??
              message.data['payload'] ??
              message.data['sender_id'],
          data: <String, dynamic>{
            if (message.notification?.title != null)
              'title': message.notification!.title,
            if (message.notification?.body != null)
              'body': message.notification!.body,
            ...message.data,
          },
        );
      }, onError: (e) {
        debugPrint('FCM_NOTIFICATION_TAP error: $e');
      });

      // Refresh token listener
      FirebaseMessaging.instance.onTokenRefresh.listen((String newToken) async {
        debugPrint('FCM_TOKEN_REFRESHED');
        await registerFCMToken('');
      }, onError: (e) {
        debugPrint('FCM_TOKEN_REFRESHED error: $e');
      });

      // Auto-subscribe all users (including guests) to global broadcast topic
      await FirebaseMessaging.instance.subscribeToTopic('all_users');
      debugPrint('FCM_TOPIC_SUBSCRIPTION: Subscribed to all_users topic');

      listenForRealtimeInterests();
    } catch (e) {
      debugPrint('NotificationManager init error: $e');
    }
  }

  StreamSubscription? _interestSubscription;

  void listenForRealtimeInterests() {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;

    try {
      _interestSubscription?.cancel();
      bool isInitial = true;
      _interestSubscription = FirebaseFirestore.instance
          .collection('notifications')
          .where('user_id', isEqualTo: me)
          .where('type', whereIn: ['interest', 'mutual_interest', 'new_match'])
          .snapshots()
          .listen((snapshot) {
            if (isInitial) {
              isInitial = false;
              return;
            }

            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.added) {
                final data = change.doc.data() ?? {};
                final String senderName =
                    data['sender_name'] ?? data['title'] ?? 'ഒരു ഉപയോക്താവ്';
                final String titleText = data['type'] == 'mutual_interest'
                    ? '🎉 പരസ്പര പൊരുത്തം!'
                    : (data['title'] ?? '❤️ പുതിയ താല്പര്യം ലഭിച്ചു!');

                // 1. Cross-Device Heavy Haptic Vibration
                HapticFeedback.heavyImpact();

                // 2. Cross-Device Audio Tone Playback
                playNotificationTone('general_notification');

                // 3. Local High Importance Notification
                showNotification(
                  title: titleText,
                  body: data['body'] ??
                      '$senderName നിങ്ങൾക്ക് താല്പര്യം അറിയിച്ചിട്ടുണ്ട്.',
                  type: data['type'] ?? 'interest',
                );
              }
            }
          }, onError: (e) {
            debugPrint('Error in realtime interest stream: $e');
          });
    } catch (e) {
      debugPrint('Error subscribing to realtime interest channel: $e');
    }
  }

  /// Resolves the dedicated channel ID from 30 distinct Android notification channels.
  static String resolveChannelId(String? rawType) {
    final type = (rawType ?? '').trim().toLowerCase();
    switch (type) {
      case 'admin_pending_review':
        return 'admin_high_priority_alerts';

      // 1. Match Ready / Compatibility Match (ONLY CUSTOM SOUND)
      case 'match_ready':
      case 'new_match':
      case 'match_found':
      case 'compatibility_match':
      case 'mutual_interest':
      case 'match':
        return 'kym_ch_match_ready';

      // 2. OTP & Verification
      case 'otp':
      case 'email_otp':
      case 'sms_otp':
      case 'login_otp':
      case 'verification_code':
        return 'kym_ch_otp';

      // 3. App Updates
      case 'app_update':
      case 'update':
      case 'app_updates':
      case 'version_update':
        return 'kym_ch_app_updates';

      // 4. Admin Messages & Announcements
      case 'admin_announcement':
      case 'admin_message':
      case 'announcement':
      case 'broadcast':
      case 'general_announcements':
        return 'kym_ch_admin_messages';

      // 5. Direct Chat Messages
      case 'chat':
      case 'chat_message':
      case 'new_message':
      case 'direct_message':
        return 'kym_ch_chat_messages';

      // 6. Tharavadu Family Chat
      case 'tharavadu_chat':
      case 'family_chat':
      case 'clan_chat':
        return 'kym_ch_tharavadu_chat';

      // 7. Profile Approval & Status
      case 'approval':
      case 'profile_approval':
      case 'profile_approved':
      case 'photo_approved':
      case 'registration_approval':
      case 'new_registration':
      case 'approved':
        return 'kym_ch_profile_approval';

      // 8. Payments & Transactions
      case 'payment':
      case 'payment_success':
      case 'payment_receipt':
      case 'billing':
      case 'escrow':
      case 'receipt':
      case 'subscription':
        return 'kym_ch_payments';

      // 9. Tharavadu Feed
      case 'feed':
      case 'feed_post':
      case 'tharavadu_feed':
      case 'kym_ch_tharavadu_feed':
      case 'clan_feed':
        return 'kym_ch_tharavadu_feed';

      // 10. Tharavadu Status & Stories
      case 'status':
      case 'story':
      case 'tharavadu_status':
      case 'kym_ch_tharavadu_status':
        return 'kym_ch_tharavadu_status';

      // 11. Security Alerts
      case 'security':
      case 'penalty':
      case 'security_alert':
      case 'login_alert':
        return 'kym_ch_security_alerts';

      // 12. Express Interest
      case 'interest':
      case 'express_interest':
      case 'interest_received':
      case 'interest_sent':
      case 'kym_ch_interest_express':
        return 'kym_ch_interest_express';

      // 13. Interest Acceptance
      case 'interest_accepted':
      case 'accept_interest':
      case 'kym_ch_interest_accept':
        return 'kym_ch_interest_accept';

      // 14. Call Requests
      case 'call':
      case 'call_signal':
      case 'audio_call':
      case 'video_call':
      case 'incoming_call':
      case 'incoming_webrtc_call':
      case 'webrtc_call':
        return 'kym_ch_call_requests';

      // 15. Admin Connect
      case 'admin_connect':
      case 'connect_request':
        return 'kym_ch_admin_connect';

      // 16. Photo Requests
      case 'photo_request':
      case 'photo_access':
        return 'kym_ch_photo_requests';

      // 17. Document Verification
      case 'document_verification':
      case 'id_verification':
        return 'kym_ch_document_verify';

      // 18. Family Tree
      case 'family_tree':
      case 'family_link_request':
      case 'ft_member':
        return 'kym_ch_family_tree';

      // 19. Promotions
      case 'promotion':
      case 'package_offer':
      case 'discount':
        return 'kym_ch_promotions';

      // 20. 3D Coin Promotions
      case 'coin_slot':
      case 'coin_promotion':
        return 'kym_ch_coin_promotions';

      // 21. Daily Recommendations
      case 'recommendation':
      case 'daily_recommendation':
        return 'kym_ch_daily_recommendations';

      // 22. Profile Views
      case 'profile_view':
      case 'viewed_profile':
        return 'kym_ch_viewed_profile';

      // 23. Shortlist Alerts
      case 'shortlist':
      case 'shortlisted':
        return 'kym_ch_shortlisted';

      // 24. Astrology & Horoscope
      case 'astrology':
      case 'horoscope':
      case 'porutham':
        return 'kym_ch_astrology_horoscope';

      // 25. Event Reminders
      case 'event':
      case 'event_reminder':
      case 'meetup':
        return 'kym_ch_event_reminders';

      // 25b. Community Announcements & Obituary Alerts
      case 'community_obituary':
      case 'obituary':
        return 'kym_ch_obituary_alerts';
      case 'community_announcement':
      case 'community_post':
      case 'community':
        return 'kym_ch_community_notices';

      // 26. Account Corrections
      case 'correction_required':
      case 'data_correction':
      case 'photo_rejected':
      case 'account_correction':
        return 'kym_ch_account_corrections';

      // 27. Guest Hub
      case 'guest_hub':
      case 'guest_visitor':
        return 'kym_ch_guest_hub';

      // 28. Panthi / Bandhu Moiety
      case 'moiety':
      case 'panthi_hub':
      case 'bandhu_hub':
        return 'kym_ch_moiety_panthi';

      // 29. Support Tickets & Admin Support Channel
      case 'admin_support_channel':
      case 'support_message':
        return 'admin_support_channel';
      case 'support_ticket':
      case 'help_desk':
      case 'customer_support':
        return 'kym_ch_support_tickets';

      // 30. General System Default
      default:
        return 'kym_ch_system_general';
    }
  }

  /// Keeps explicitly selected current channels, but never lets old channel IDs
  /// leak into FCM payloads. Unknown IDs fall back to the channel for the type.
  static String resolveDispatchChannelId(String? rawType, String? requestedId) {
    final requested = (requestedId ?? '').trim();
    if (requested.isNotEmpty &&
        kAppNotificationChannels.any((channel) => channel.id == requested)) {
      return requested;
    }
    return resolveChannelId(rawType);
  }

  /// Displays a local notification routed to its dedicated channel ID
  static Future<void> showNotification({
    required String title,
    required String body,
    String? type,
    String? payload,
    String? soundName,
    int? id,
  }) async {
    final channelId = resolveChannelId(type);
    final isMatch = channelId == 'kym_ch_match_ready';
    final isMessage = channelId == 'kym_ch_chat_messages' ||
        channelId == 'kym_ch_tharavadu_chat';

    List<AndroidNotificationAction>? actions;
    if (isMatch) {
      actions = [
        const AndroidNotificationAction(
          'view_match',
          'View Match',
          showsUserInterface: true,
        ),
        const AndroidNotificationAction(
          'chat',
          'Chat',
          showsUserInterface: true,
        ),
      ];
    } else if (isMessage) {
      actions = [
        const AndroidNotificationAction(
          'quick_reply',
          'Quick Reply',
          showsUserInterface: true,
          inputs: [AndroidNotificationActionInput(label: 'Type a reply...')],
        ),
        const AndroidNotificationAction(
          'open_chat',
          'Open Chat',
          showsUserInterface: true,
        ),
      ];
    }

    final channel = kAppNotificationChannels.firstWhere(
      (ch) => ch.id == channelId,
      orElse: () => kAppNotificationChannels.last,
    );

    // ONLY Match Ready / compatibility match notification uses custom sound.
    // All 29 other notification channels use standard system default notification sound (sound: null).
    final RawResourceAndroidNotificationSound? soundResource = isMatch
        ? const RawResourceAndroidNotificationSound('match_found')
        : null;

    final isUrgentCommunity = channelId == 'kym_ch_obituary_alerts' ||
        channelId == 'kym_ch_call_requests';
    final isCommunity = channelId == 'kym_ch_community_notices' ||
        channelId == 'admin_support_channel' ||
        channelId == 'kym_ch_interest_express' ||
        channelId == 'kym_ch_interest_accept' ||
        channelId == 'kym_ch_profile_approval' ||
        channelId == 'kym_ch_account_corrections' ||
        channelId == 'kym_ch_payments';

    final AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      channel.id,
      channel.name,
      channelDescription: channel.description,
      importance: channel.importance,
      priority: isUrgentCommunity
          ? Priority.max
          : (isMatch || isMessage || isCommunity
              ? Priority.high
              : Priority.defaultPriority),
      playSound: true,
      sound: soundResource,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableLights: true,
      fullScreenIntent: isMatch || channelId == 'kym_ch_call_requests',
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(body, contentTitle: title),
      actions: actions,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    try {
      final notificationId =
          id ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
      await flutterLocalNotificationsPlugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error showing local notification: $e');
    }
  }

  Future<Map<String, dynamic>> sendPush({
    required List<String> tokens,
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? actorUid,
    String? actorEmail,
    String? recipientUid,
    String? recipientEmail,
  }) async {
    if (tokens.isEmpty) return {'successCount': 0, 'failureCount': 0};
    final payload = data ?? const <String, dynamic>{};
    final resolvedActorUid = actorUid ??
        (payload['sender_id'] ?? payload['caller_id'] ?? payload['actor_uid'])
            ?.toString();
    final resolvedRecipientUid = recipientUid ??
        (payload['user_id'] ??
                payload['target_user_id'] ??
                payload['recipient_id'])
            ?.toString();
    if (await NotificationRecipientGuard.isSelfNotification(
      actorUid: resolvedActorUid,
      actorEmail: actorEmail ?? payload['sender_email']?.toString(),
      recipientUid: resolvedRecipientUid,
      recipientEmail: recipientEmail ?? payload['recipient_email']?.toString(),
    )) {
      return {
        'successCount': 0,
        'failureCount': tokens.length,
        'skippedSelf': true
      };
    }

    // FCM Legacy HTTP API limits registration_ids to 1000 per request.
    // We will batch them into chunks of 500 to guarantee delivery.
    const int batchSize = 500;
    int totalSuccess = 0;
    int totalFailure = 0;

    for (var i = 0; i < tokens.length; i += batchSize) {
      final end =
          (i + batchSize < tokens.length) ? i + batchSize : tokens.length;
      final batch = tokens.sublist(i, end);

      final batchResult = await sendFcmViaHttp(batch, title, body, data ?? {});
      final staleTokens = batchResult['staleTokens'] as List<String>;
      totalSuccess += batchResult['successCount'] as int;
      totalFailure += batchResult['failureCount'] as int;

      if (staleTokens.isNotEmpty) {
        debugPrint(
          'FCM_MULTICAST: Found ${staleTokens.length} stale tokens. Removing them from database...',
        );
        try {
          for (final token in staleTokens) {
            final snap = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .where('fcm_token', isEqualTo: token)
                .get();
            for (final doc in snap.docs) {
              await doc.reference.update({'fcm_token': null});
            }
          }
          debugPrint('FCM_MULTICAST: Successfully cleaned up stale tokens.');
        } catch (e) {
          debugPrint('FCM_MULTICAST: Failed to clean up stale tokens: $e');
        }
      }
      debugPrint(
        'FCM_MULTICAST: Sent batch ${i ~/ batchSize + 1} of ${(tokens.length / batchSize).ceil()}',
      );
    }
    return {'successCount': totalSuccess, 'failureCount': totalFailure};
  }

  Future<String?> sendTopicPush({
    required String topic,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    return await sendFcmTopicViaHttp(topic, title, body, data ?? {});
  }

  Future<bool> sendTestNotification({
    String? token,
    String? title,
    String? body,
  }) async {
    final testTitle = title ?? '🔔 Test Notification';
    final testBody =
        body ?? 'Sound, vibration, and popup alert working properly!';

    List<String> targetTokens = [];

    if (token == null) {
      debugPrint(
        'sendTestNotification: Fetching active FCM tokens with timeout...',
      );
      try {
        final snap = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .where('fcm_token', isNull: false)
            .limit(50)
            .get();

        targetTokens = snap.docs
            .map((d) => d.data()['fcm_token']?.toString() ?? '')
            .where((t) => t.isNotEmpty)
            .toList();
      } catch (e) {
        debugPrint(
          'Failed or timed out fetching tokens for test notification: $e',
        );
      }
    } else {
      targetTokens = [token];
    }

    if (targetTokens.isNotEmpty) {
      try {
        await sendPush(
          tokens: targetTokens,
          title: testTitle,
          body: testBody,
        ).timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Push dispatch error/timeout: $e');
      }
    }

    return true;
  }

  // --- LEGACY WRAPPERS (to fix compilation errors across the app) ---
  Future<void> sendAdminBroadcast(
    String message, [
    Map<String, dynamic>? data,
  ]) async {
    List<String> allTokens = [];
    try {
      final snap = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .where('fcm_token', isNull: false)
          .limit(100)
          .get();

      final currentUser = FirebaseAuth.instance.currentUser;
      final mockUser = MockData().currentUser;
      for (final doc in snap.docs) {
        if (await NotificationRecipientGuard.isSelfNotification(
          actorUid: currentUser?.uid ?? mockUser?.id,
          actorEmail: currentUser?.email ?? mockUser?.email,
          recipientUid: doc.id,
          recipientProfile: doc.data(),
        )) {
          continue;
        }
        final token = doc.data()['fcm_token']?.toString() ?? '';
        if (token.isNotEmpty) allTokens.add(token);
      }
    } catch (e) {
      debugPrint('Failed to fetch tokens for broadcast: $e');
    }

    if (allTokens.isNotEmpty) {
      await sendPush(
        tokens: allTokens,
        title: 'Admin Update',
        body: message,
        data: data,
      );
    } else {
      debugPrint('No valid FCM tokens found for broadcast.');
    }
  }

  Future<void> sendPushNotification(
    String title,
    String body,
    String token, {
    Map<String, dynamic>? data,
    String? actorUid,
    String? actorEmail,
    String? recipientUid,
    String? recipientEmail,
  }) async {
    await sendPush(
      tokens: [token],
      title: title,
      body: body,
      data: data,
      actorUid: actorUid ??
          (data?['sender_id'] ?? data?['caller_id'] ?? data?['actor_uid'])
              ?.toString(),
      actorEmail: actorEmail ?? data?['sender_email']?.toString(),
      recipientUid: recipientUid ??
          (data?['target_user_id'] ?? data?['recipient_id'])?.toString(),
      recipientEmail: recipientEmail ?? data?['recipient_email']?.toString(),
    );
  }

  Future<void> notifyAdminNewRegistration({
    required String userName,
    required String userPhone,
    required String userId,
  }) async {
    List<String> adminTokens = [];
    try {
      final snap = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .get();

      for (final doc in snap.docs) {
        final data = doc.data();
        final role = (data['role'] ?? '').toString().toLowerCase().trim();
        final isAdmin = data['is_admin'] == true ||
            data['isAdmin'] == true ||
            role == 'admin' ||
            role == 'super_admin';
        final email = (data['email'] ?? '').toString().toLowerCase().trim();
        final isKnownAdmin = email == 'kurichar8@gmail.com' ||
            email == 'matimonykuchiyar@gmail.com';

        if (isAdmin || isKnownAdmin) {
          if (await NotificationRecipientGuard.isSelfNotification(
            actorUid: userId,
            recipientUid: doc.id,
            recipientEmail: email,
            recipientProfile: data,
          )) {
            continue;
          }
          final token =
              data['fcm_token']?.toString() ?? data['fcmToken']?.toString();
          if (token != null && token.trim().isNotEmpty) {
            adminTokens.add(token.trim());
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch admin tokens for registration notice: $e');
    }

    if (adminTokens.isNotEmpty) {
      await sendPush(
        tokens: adminTokens.toSet().toList(),
        title: 'Kurichiyar Matrimony - പുതിയ രജിസ്ട്രേഷൻ',
        body: 'പുതിയ പ്രൊഫൈൽ അപ്രൂവലിനായി വന്നിട്ടുണ്ട്: $userName',
        data: {
          'type': 'new_registration',
          'userId': userId,
          'sound': 'alert_sound',
          'sound_name': 'alert_sound',
          'icon': 'ic_launcher',
        },
      );
    } else {
      debugPrint('No admin tokens found for new registration notification.');
    }
  }

  /// Triggers clan/moiety filtering logic when a profile is approved by Admin,
  /// sending a Rich Push Notification to all compatible opposite-gender users.
  Future<void> notifyMatchingUsersOnApproval(String approvedUserId) async {
    try {
      // 1. Fetch approved user's profile
      final approvedDoc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(approvedUserId)
          .get();

      final approvedRow = approvedDoc.data();
      if (approvedRow == null) {
        debugPrint(
          "notifyMatchingUsersOnApproval: Profile $approvedUserId not found.",
        );
        return;
      }
      approvedRow['id'] = approvedDoc.id;

      final String name =
          (approvedRow['name'] ?? 'പുതിയ പൊരുത്തം').toString().trim();
      final String gender =
          (approvedRow['gender']?.toString() ?? '').toLowerCase();

      // Calculate Age
      int age = 22;
      if (approvedRow['age'] != null &&
          approvedRow['age'] is int &&
          approvedRow['age'] > 0) {
        age = approvedRow['age'] as int;
      } else if (approvedRow['dob'] != null ||
          approvedRow['date_of_birth'] != null) {
        final dobStr =
            (approvedRow['dob'] ?? approvedRow['date_of_birth']).toString();
        final dob = DateTime.tryParse(dobStr);
        if (dob != null) {
          age = DateTime.now().year - dob.year;
        }
      }

      final String familyName = (approvedRow['family_name'] ??
              approvedRow['house_name'] ??
              approvedRow['family'] ??
              'കുടുംബം')
          .toString()
          .trim();

      final String tharavaduName = (approvedRow['tharavad_name'] ??
              approvedRow['mother_clan_name'] ??
              approvedRow['tharavadu'] ??
              'തറവാട്')
          .toString()
          .trim();

      String photoUrl =
          (approvedRow['photo_url'] ?? approvedRow['profile_photo_url'] ?? '')
              .toString();
      if (photoUrl.isEmpty &&
          approvedRow['photos'] is List &&
          (approvedRow['photos'] as List).isNotEmpty) {
        photoUrl = (approvedRow['photos'] as List).first.toString();
      }

      // 2. Query candidate profiles
      final candidateSnap = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .get();

      final candidateRows =
          candidateSnap.docs.where((d) => d.id != approvedUserId).map((d) {
        final data = d.data();
        data['id'] = d.id;
        return data;
      }).toList();

      if (candidateRows.isEmpty) {
        debugPrint(
          "notifyMatchingUsersOnApproval: No FCM candidate users found.",
        );
        return;
      }

      final approvedUserProfile = UserProfile.fromMap(approvedRow);

      List<String> matchingTokens = [];
      List<String> matchingUserIds = [];

      for (final row in candidateRows) {
        final candGender = (row['gender']?.toString() ?? '').toLowerCase();

        // Opposite gender check
        final isMaleA = (gender == 'male' || gender == 'ആൺ' || gender == 'm');
        final isMaleB =
            (candGender == 'male' || candGender == 'ആൺ' || candGender == 'm');
        if (isMaleA == isMaleB) {
          continue;
        }

        final candidateId = row['id']?.toString();
        if (await NotificationRecipientGuard.isSelfNotification(
          actorUid: approvedUserId,
          recipientUid: candidateId,
          recipientEmail: row['email']?.toString(),
          recipientProfile: row,
        )) {
          continue;
        }

        final candidateUserProfile = UserProfile.fromMap(row);

        // Compatibility check using MatchingService.isMatchEligible
        final isCompatible = MatchingService.isMatchEligible(
          approvedUserProfile,
          candidateUserProfile,
        );

        if (isCompatible) {
          final token =
              row['fcm_token']?.toString() ?? row['fcmToken']?.toString();
          final candId = row['id']?.toString();
          if (token != null && token.isNotEmpty) {
            matchingTokens.add(token);
          }
          if (candId != null && candId.isNotEmpty) {
            matchingUserIds.add(candId);
          }
        }
      }

      if (matchingTokens.isEmpty) {
        debugPrint(
          "notifyMatchingUsersOnApproval: No compatible matching users with FCM tokens.",
        );
        return;
      }

      final String notificationTitle = 'Kurichiyar Matrimony - പുതിയ പൊരുത്തം!';
      final String notificationBody =
          '$name ($age), കുടുംബം: $familyName, തറവാട്: $tharavaduName';

      debugPrint(
        "📢 Broadcasting Match Push to ${matchingTokens.length} compatible profiles: $notificationTitle | $notificationBody",
      );

      await sendPush(
        tokens: matchingTokens,
        title: notificationTitle,
        body: notificationBody,
        data: {
          'type': 'new_match',
          'match_id': approvedUserId,
          'sender_id': approvedUserId,
          'sound': 'match_found',
          'sound_name': 'match_found',
          'icon': 'ic_launcher',
          if (photoUrl.isNotEmpty) 'image_url': photoUrl,
          if (photoUrl.isNotEmpty) 'image': photoUrl,
        },
        actorUid: approvedUserId,
      );

      // Save notification to DB for matching candidates
      for (final candId in matchingUserIds) {
        try {
          if (await NotificationRecipientGuard.isSelfNotification(
            actorUid: approvedUserId,
            recipientUid: candId,
          )) {
            continue;
          }
          await FirebaseFirestore.instance.collection('notifications').add({
            'user_id': candId,
            'title': notificationTitle,
            'body': notificationBody,
            'type': 'new_match',
            'sender_id': approvedUserId,
            'image_url': photoUrl.isNotEmpty ? photoUrl : null,
            'created_at': FieldValue.serverTimestamp(),
            'is_read': false,
          });
        } catch (dbErr) {
          debugPrint("Db notification insert error for $candId: $dbErr");
        }
      }
    } catch (e, st) {
      debugPrint("Error in notifyMatchingUsersOnApproval: $e\n$st");
    }
  }

  Future<void> sendTargetedTestNotification({
    required String target,
    required String title,
    required String body,
    String? imageUrl,
    String? type,
    Map<String, dynamic>? data,
    String? actorUid,
    String? actorEmail,
    String? recipientEmail,
  }) async {
    if (await NotificationRecipientGuard.isSelfNotification(
      actorUid: actorUid,
      actorEmail: actorEmail,
      recipientUid: target,
      recipientEmail: recipientEmail,
    )) {
      return;
    }
    String finalToken = target;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(target)
          .get();

      if (doc.exists &&
          doc.data()?['fcm_token'] != null &&
          doc.data()!['fcm_token'].toString().isNotEmpty) {
        finalToken = doc.data()!['fcm_token'].toString();
        debugPrint('Direct Token Fetch successful for user $target');
      }
    } catch (e) {
      debugPrint('Direct Token Fetch failed: $e');
    }

    final mergedData = <String, dynamic>{
      if (data != null) ...data,
      if (type != null && type.trim().isNotEmpty) 'type': type.trim(),
      if (imageUrl != null && imageUrl.trim().isNotEmpty) 'image_url': imageUrl.trim(),
    };
    if (mergedData.isNotEmpty) {
      try {
        await sendPush(
          tokens: [finalToken],
          title: title,
          body: body,
          data: mergedData,
          actorUid: actorUid,
          actorEmail: actorEmail,
          recipientUid: target,
          recipientEmail: recipientEmail,
        ).timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Targeted push dispatch error/timeout: $e');
      }
      return;
    }

    await sendTestNotification(token: finalToken, title: title, body: body);
  }

  /// Look up recipient FCM token across target UID and normalized email in Firestore and Supabase
  Future<String?> getUserFcmToken(String targetUserId,
      [String? targetEmail]) async {
    if (targetUserId.trim().isEmpty &&
        (targetEmail == null || targetEmail.trim().isEmpty)) {
      return null;
    }

    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      targetEmail ?? (targetUserId.contains('@') ? targetUserId : null),
    );
    final targetDocIds = <String>{
      if (targetUserId.trim().isNotEmpty) targetUserId.trim(),
      if (cleanEmail.isNotEmpty) cleanEmail,
    };

    final fastToken = await FcmTokenSyncHelper.lookupTokenFromTokensAndLookup(
      FirebaseFirestore.instance,
      targetDocIds,
      cleanEmail,
    );
    if (fastToken != null) return fastToken;

    // 1. Try direct doc lookup across collections for all target doc IDs
    for (final docId in targetDocIds) {
      for (final col in ['kurichiyar_profiles', 'users']) {
        try {
          final doc =
              await FirebaseFirestore.instance.collection(col).doc(docId).get();
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            final token = data['fcm_token']?.toString() ??
                data['fcmToken']?.toString() ??
                data['fcm_device_token']?.toString() ??
                data['token']?.toString();
            if (token != null && token.trim().isNotEmpty) {
              debugPrint(
                  '[NotificationManager] Found FCM token in $col/$docId');
              return token.trim();
            }
          }
        } catch (_) {}
      }
    }

    // 2. Query Firestore by email if cleanEmail is present
    if (cleanEmail.isNotEmpty) {
      for (final col in ['kurichiyar_profiles', 'users']) {
        try {
          final q = await FirebaseFirestore.instance
              .collection(col)
              .where('email', isEqualTo: cleanEmail)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = q.docs.first.data();
            final token = data['fcm_token']?.toString() ??
                data['fcmToken']?.toString() ??
                data['token']?.toString();
            if (token != null && token.trim().isNotEmpty) {
              debugPrint(
                  '[NotificationManager] Found FCM token by email in $col for $cleanEmail');
              return token.trim();
            }
          }
        } catch (_) {}
      }
    }

    // 3. Fallback: Query Supabase REST for user token
    try {
      final supabaseUrl = (dotenv.env['SUPABASE_URL'] ??
              'https://noidreeslytswkmsnmcn.supabase.co')
          .trim()
          .replaceAll(RegExp(r'/+$'), '');
      final anonKey = (dotenv.env['SUPABASE_ANON_KEY'] ??
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5vaWRyZWVzbHl0c3drbXNubWNuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODM5NTA2ODksImV4cCI6MjA5OTUyNjY4OX0.VnpX0xjRNi89efECRAzMiu79trSQlblpRjfWZLkjMo4')
          .trim();

      final res = await http.get(
        Uri.parse(
            '$supabaseUrl/rest/v1/users?id=eq.$targetUserId&select=fcm_token'),
        headers: {
          'apikey': anonKey,
          'Authorization': 'Bearer $anonKey',
        },
      ).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List && decoded.isNotEmpty) {
          final row = decoded.first as Map<String, dynamic>;
          final token = row['fcm_token']?.toString();
          if (token != null && token.trim().isNotEmpty) {
            debugPrint(
              '[NotificationManager] Found FCM token in Supabase users table for $targetUserId',
            );
            return token.trim();
          }
        }
      }
    } catch (e) {
      debugPrint('[NotificationManager] Supabase users token lookup note: $e');
    }

    return null;
  }

  Future<bool> registerFCMToken(String userId) async {
    try {
      String? token;
      try {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );

        if (kIsWeb) {
          debugPrint(
            'FCM: Web platform detected. Skipping mobile FCM token fetch.',
          );
          return false;
        }

        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          try {
            final apnsToken = await FirebaseMessaging.instance.getAPNSToken();
            debugPrint('FCM_APNS_TOKEN: $apnsToken');
          } catch (apnsErr) {
            debugPrint('FCM_APNS_FETCH_ERR: $apnsErr');
          }
        }

        // Retry loop up to 3 attempts with exponential delay
        for (int attempt = 0; attempt < 3; attempt++) {
          try {
            token = await FirebaseMessaging.instance.getToken();
            if (token != null && token.trim().isNotEmpty) break;
          } catch (tErr) {
            debugPrint('FCM_TOKEN_ATTEMPT_${attempt + 1}_FAILED: $tErr');
          }
          await Future.delayed(Duration(seconds: attempt + 1));
        }
      } catch (e) {
        debugPrint('FirebaseMessaging.getToken error: $e');
      }

      if (token == null || token.trim().isEmpty) {
        debugPrint('========================================');
        debugPrint(
          'CRITICAL_FCM_ERROR: Could not retrieve a real FCM token from Firebase.',
        );
        debugPrint('========================================');
        return false;
      }

      debugPrint('========================================');
      debugPrint('REAL_FCM_TOKEN_REGISTERED');
      debugPrint('========================================');

      await FcmTokenSyncHelper.persistFcmTokenSafely(
        db: FirebaseFirestore.instance,
        token: token,
        fallbackUserId: userId,
      );

      return true;
    } catch (e, stack) {
      debugPrint('registerFCMToken ERROR: $e');
      debugPrint('STACKTRACE: $stack');
      return false;
    }
  }

  void subscribeToUserNotifications(String userId) {
    debugPrint('subscribeToUserNotifications stub called for $userId');
  }

  /// Displays a local notification when an optional or new app update is available.
  static Future<void> showUpdateNotification({
    required String latestVersion,
    String? apkUrl,
    String? releaseNotes,
  }) async {
    final title = 'പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്! (v$latestVersion)';
    final body = releaseNotes != null && releaseNotes.trim().isNotEmpty
        ? 'പുതിയ പതിപ്പ് v$latestVersion ഇപ്പോൾ ലഭ്യമാണ്. കൂടുതൽ സൗകര്യങ്ങൾക്കായി ഇപ്പോൾ അപ്ഡേറ്റ് ചെയ്യുക.\n$releaseNotes'
        : 'കുറിച്ച്യർ മാട്രിമോണി പുതിയ പതിപ്പ് v$latestVersion ഇപ്പോൾ ലഭ്യമാണ്. കൂടുതൽ സൗകര്യങ്ങൾക്കായി ഇപ്പോൾ അപ്ഡേറ്റ് ചെയ്യുക.';

    await showNotification(
      id: 999101, // Dedicated notification ID for in-app updates
      title: title,
      body: body,
      type: 'app_update',
      payload: apkUrl ??
          SupportContactService.instance.current.buildUrl('/download/app.apk'),
    );
  }
}

// Trigger IDE cache invalidation
