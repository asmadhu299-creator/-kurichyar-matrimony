import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import '../security/tamper_detection_service.dart';
import '../services/approval_audio_notification_service.dart';
import '../services/fcm_handler_service.dart';
import '../services/feature_toggle_service.dart';
import '../services/global_features_service.dart';
import '../services/kinship_service.dart';
import '../services/local_cache_service.dart';
import '../services/notification_manager.dart';
import '../services/realtime_moiety_prompt_stream.dart';
import '../utils/mock_data.dart';
import '../utils/thug_dialogues.dart';

/// Background initialization of Hive, remote config toggles, and FCM listeners.
class AppBackgroundServices {
  static Future<void> run() async {
    try {
      TamperDetectionService.runSecurityAudit().catchError((e) {
        debugPrint('[AppBackgroundServices] Audit notice: $e');
      });
      if (!dotenv.isInitialized) await dotenv.load(fileName: '.env');
    } catch (_) {}
    try {
      await LocalCacheService.instance.initialize().timeout(const Duration(seconds: 2));
      await TharavaduService.instance.loadCachedClans().timeout(const Duration(seconds: 2));
      TharavaduService.instance.subscribeToUpdates();
    } catch (_) {}
    await _runOneTimeProductionReset();
    try {
      await GlobalFeaturesService.instance.loadSettings().timeout(const Duration(seconds: 2));
      GlobalFeaturesService.instance.initRealtimeListener();
      await FeatureToggleService.instance.initialize().timeout(const Duration(seconds: 2));
      FeatureToggleService.instance.initRealtimeListener();
      KinshipService.instance.syncTharavadsFromFirestore();
      ThugDialogues.syncDialoguesFromCloud();
      ApprovalAudioNotificationService.instance.init();
      RealtimeMoietyPromptStream.instance.initStream();
    } catch (_) {}
    _attachFcmTokenListener();
  }

  static Future<void> _runOneTimeProductionReset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('prod_release_reset_v2') ?? false) return;
      await LocalCacheService.instance.clearEntireLocalStorage();
      MockData().resetAllData();
      if (Firebase.apps.isNotEmpty) {
        try { await FirebaseAuth.instance.signOut(); } catch (_) {}
      }
      await prefs.clear();
      await prefs.setBool('prod_release_reset_v2', true);
      debugPrint('[AppBackgroundServices] Fresh production reset v2 executed successfully.');
    } catch (_) {}
  }

  static void _attachFcmTokenListener() {
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user == null || user.isAnonymous || kIsWeb) return;
      try {
        await NotificationManager.instance.registerFCMToken(user.uid);
        await FcmHandlerService.instance.syncTokenForCurrentUser(user.uid);
      } catch (_) {}
    }, onError: (_) {});
  }
}
