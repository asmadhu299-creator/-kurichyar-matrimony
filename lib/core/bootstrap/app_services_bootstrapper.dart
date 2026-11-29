import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:screen_protector/screen_protector.dart';
import '../security/ssl_pinning_service.dart';
import '../security/window_security_service.dart';
import '../services/admob_service.dart';
import '../services/app_service.dart';
import '../services/notification_manager.dart';
import '../utils/mock_data.dart';
import 'app_background_services.dart';
import 'app_notifications_setup.dart';

/// Initializes platform SDKs and kicks off background service startup.
class AppServicesBootstrapper {
  static Future<void> initializeAll() async {
    if (!kIsWeb) await _initMobileServices();
    try {
      await MockData().initLocale();
    } catch (_) {}
    unawaited(AppBackgroundServices.run());
  }

  static Future<void> _initMobileServices() async {
    try {
      await MobileAds.instance.initialize();
      AdMobService.instance.loadRewardedAd();
    } catch (_) {}
    try {
      await ScreenProtector.protectDataLeakageOn();
      await WindowSecurityService.enableSecureScreen();
      SslPinningService.initialize();
    } catch (_) {}
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await setupLocalNotifications();
      await NotificationManager.instance.init();
      await setupFCM();
      await AppService.initializeFCM();
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}
  }
}
