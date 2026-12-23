import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:screen_protector/screen_protector.dart';
import '../core/security/ssl_pinning_service.dart';
import '../core/security/tamper_detection_service.dart';
import '../core/security/window_security_service.dart';
import '../core/services/admob_service.dart';
import '../core/services/app_service.dart';
import '../core/services/approval_audio_notification_service.dart';
import '../core/services/community_service.dart';
import '../core/services/global_features_service.dart';
import '../core/services/kinship_service.dart';
import '../core/services/local_cache_service.dart';
import '../core/services/notification_manager.dart';
import '../core/services/realtime_approved_profiles_service.dart';
import '../core/services/realtime_moiety_prompt_stream.dart';
import '../core/services/tharavadu_master_seeder_service.dart';
import '../core/utils/mock_data.dart';
import '../core/utils/thug_dialogues.dart';
import '../features/clan_feed/tharavadu_list.dart';
import 'fcm_background_handler.dart';
import 'fcm_token_listener.dart';
import 'firebase_error_logger.dart';
import 'notification_channels.dart';

Future<void> initializePlatformAndBackgroundServices() async {
  if (!kIsWeb) {
    try {
      await AdMobService.instance.ensureInitialized();
      AdMobService.instance.loadRewardedAd();
    } catch (e) {
      debugPrint('MobileAds initialization error: $e');
    }
    try {
      await ScreenProtector.protectDataLeakageOn();
      await WindowSecurityService.enableSecureScreen();
      SslPinningService.initialize();
    } catch (e) {
      debugPrint('[Security] Startup ScreenProtector notice: $e');
    }
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await setupLocalNotifications();
      await NotificationManager.instance.init();
      await setupFCM();
      await AppService.initializeFCM();
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('Notifications & FCM setup notice: $e');
    }
  }
  try {
    await MockData().initLocale();
  } catch (e) {
    debugPrint('MockData initLocale error: $e');
  }
  _initializeBackgroundServices().catchError((e) {
    debugPrint('[BackgroundServicesInit] Init error: $e');
  });
}

Future<void> _initializeBackgroundServices() async {
  configureGlobalErrorHandlers();
  try {
    unawaited(
      TamperDetectionService.runSecurityAudit().catchError((e) {
        debugPrint('[BackgroundServicesInit] Audit notice: $e');
        return const TamperAuditResult(
          isCompromised: false,
          status: SecurityIntegrityStatus.unknown,
          detectedThreats: [],
        );
      }),
    );
    await dotenv.load(fileName: '.env').timeout(const Duration(seconds: 1));
  } catch (_) {}
  try {
    await LocalCacheService.instance.initialize().timeout(const Duration(seconds: 2));
    await TharavaduService.instance.loadCachedClans().timeout(const Duration(seconds: 2));
    TharavaduService.instance.subscribeToUpdates();
    await GlobalFeaturesService.instance.loadSettings().timeout(const Duration(seconds: 2));
    GlobalFeaturesService.instance.initRealtimeListener();
    KinshipService.instance.syncTharavadsFromFirestore();
    ThugDialogues.syncDialoguesFromCloud();
    ApprovalAudioNotificationService.instance.init();
    CommunityService.instance.subscribeToUpdates();
    RealtimeApprovedProfilesService.instance.startStreaming();
    RealtimeMoietyPromptStream.instance.initStream();
    unawaited(TharavaduMasterSeederService.instance.seedTharavaduMasterIfNeeded());
  } catch (_) {}
  attachFcmAuthListener();
}
