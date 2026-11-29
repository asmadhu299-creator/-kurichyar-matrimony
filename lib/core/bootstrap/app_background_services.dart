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
import '../services/feature_toggle_service.dart';
import '../services/global_features_service.dart';
import '../services/kinship_service.dart';
import '../services/local_cache_service.dart';
import '../services/notification_manager.dart';
import '../utils/mock_data.dart';
import '../utils/thug_dialogues.dart';

/// Background initialization of Hive, remote config toggles, and FCM listeners.
class AppBackgroundServices {
  static Future<void> run() async {
    try {
      unawaited(TamperDetectionService.runSecurityAudit());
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
      if (user == null || kIsWeb) return;
      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token == null) return;
        await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(user.uid).set(
          {'fcm_token': token, 'updated_at': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
      } catch (_) {}
    }, onError: (_) {});
  }
}
