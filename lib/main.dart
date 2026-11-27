import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:provider/provider.dart';
import 'core/providers/app_config_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/providers/notification_provider.dart';
import 'core/providers/unlocked_contacts_provider.dart';
import 'features/auth_splash/splash_screen.dart';
import 'core/widgets/matrimony_loading_screen.dart';
import 'core/widgets/app_loading_view.dart';
import 'features/auth_splash/welcome_screen.dart';
import 'features/auth_splash/guest_page.dart';
import 'features/auth/login_page.dart';
import 'features/registration/registration_wizard.dart';
import 'features/registration/registration_type_selection_screen.dart';
import 'features/family_tree/family_registration_screen.dart';
import 'features/agent_registration/agent_registration_screen.dart';
import 'features/registration/waiting_screen.dart';
import 'features/registration/widgets/verification_pending_screen.dart';
import 'features/dashboard/dashboard_shell.dart';
import 'features/agent_dashboard/agent_dashboard_shell.dart';
import 'features/agent_dashboard/agent_waiting_screen.dart';
import 'features/agent_dashboard/agent_qr_scanner_screen.dart';
import 'features/public/public_download_page.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'core/services/community_service.dart';
import 'core/services/status_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'features/clan_feed/tharavadu_list.dart';
import 'core/services/local_cache_service.dart';
import 'features/profile_detail/profile_detail_page.dart';
import 'core/widgets/auth_wrapper.dart';
import 'core/widgets/auth_gate.dart';
import 'core/widgets/auth_flow_wrapper.dart';
import 'core/widgets/global_security_blocker.dart';
import 'core/widgets/global_popup_interceptor.dart';
import 'core/utils/thug_dialogues.dart';
import 'core/localization/localization_service.dart';
import 'core/utils/mock_data.dart';
import 'dart:ui';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'features/registration/profile_completion_screen.dart';
import 'features/registration/correction_screen.dart';
import 'features/registration/force_photo_upload_screen.dart';
import 'features/registration/qr_register_screen.dart';
import 'core/services/global_features_service.dart';
import 'core/services/feature_toggle_service.dart';
import 'features/verification/verification_call_listener.dart';
import 'features/settings/guest_settings_screen.dart';
import 'features/settings/settings_page.dart';
import 'features/notifications/notification_center_screen.dart';
import 'core/services/approval_audio_notification_service.dart';
import 'features/subscriptions/subscription_page.dart';
import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/services/app_check_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'features/moiety_checker/checker_screen.dart';
import 'features/family_tree/realtime_family_tree_screen.dart';
import 'features/family_tree/user_family_tree_registration_screen.dart';
import 'features/matching/matches_page.dart';
import 'core/models/models.dart';
import 'core/services/notification_manager.dart';
import 'core/security/tamper_detection_service.dart';
import 'core/services/admob_service.dart';
import 'core/security/ssl_pinning_service.dart';
import 'core/services/in_app_update_service.dart';
import 'core/services/app_service.dart';
import 'package:screen_protector/screen_protector.dart';
import 'core/security/window_security_service.dart';
import 'core/services/kinship_service.dart';

final RouteObserver<PageRoute> globalRouteObserver = RouteObserver<PageRoute>();
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint(
    "FCM_DEBUG: Received BACKGROUND message: ${message.notification?.title}",
  );
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await _setupLocalNotifications();
  await NotificationManager.showNotification(
    title:
        message.notification?.title ?? message.data['title'] ?? 'Notification',
    body: message.notification?.body ?? message.data['body'] ?? '',
  );
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> _setupLocalNotifications() async {
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const DarwinInitializationSettings initializationSettingsIOS =
      DarwinInitializationSettings(
        requestSoundPermission: true,
        requestBadgePermission: true,
        requestAlertPermission: true,
      );
  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsIOS,
  );

  try {
    await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
    );
  } catch (e) {
    debugPrint("Local Notifications init error: $e");
  }
  const channels = [
    AndroidNotificationChannel(
      'high_importance_channel',
      'പ്രധാന അറിയിപ്പുകൾ (High Importance)',
      description: 'പുതിയ ഉപയോക്താക്കൾ, അപ്രൂവലുകൾ എന്നിവയ്ക്കുള്ള ചാനൽ',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    ),
    AndroidNotificationChannel(
      'high_importance_channel_v8',
      'High Importance Notifications',
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    ),
    AndroidNotificationChannel(
      'kym_custom_sound_channel',
      'User Custom Sound Channel',
      description:
          'This channel is used for important match and message notifications.',
      importance: Importance.max,
      playSound: true,
    ),
    AndroidNotificationChannel(
      'kym_admin_alerts_channel',
      'Admin Critical Alerts',
      description: 'Realtime loud alerts for new user registrations',
      importance: Importance.max,
      playSound: true,
    ),
    AndroidNotificationChannel(
      'clan_high_importance_channel',
      'Tharavadu Clan Notifications',
      description: 'Notifications for clan status updates and chat messages',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      enableLights: true,
    ),
    AndroidNotificationChannel(
      'app_updates',
      'App Updates (ആപ്പ് അപ്‌ഡേറ്റുകൾ)',
      description: 'Notifications for new app updates and releases',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    ),
    AndroidNotificationChannel(
      'general_announcements',
      'General Announcements (പൊതു അറിയിപ്പുകൾ)',
      description: 'Community news, general announcements, and system alerts',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    ),
  ];

  try {
    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin != null) {
      // Cleanup old cached channels
      await androidPlugin.deleteNotificationChannel(
        channelId: 'high_importance_channel_v3',
      );
      await androidPlugin.deleteNotificationChannel(
        channelId: 'high_importance_channel_v4',
      );
      await androidPlugin.deleteNotificationChannel(
        channelId: 'high_importance_channel_v6',
      );
      await androidPlugin.deleteNotificationChannel(
        channelId: 'high_importance_channel_v7',
      );

      for (final channel in channels) {
        await androidPlugin.createNotificationChannel(channel);
      }
    }
  } catch (e) {
    debugPrint("Notification channels setup error: $e");
  }
}

int _firebaseErrorLogCount = 0;
final Set<String> _loggedErrorSignatures = {};

Future<void> _logErrorToFirebase(String errorMessage) async {
  // Spark plan optimization: Cap error logging to 3 per session and deduplicate
  if (_firebaseErrorLogCount >= 3) return;
  final signature = errorMessage.length > 50 ? errorMessage.substring(0, 50) : errorMessage;
  if (_loggedErrorSignatures.contains(signature)) return;
  _loggedErrorSignatures.add(signature);
  _firebaseErrorLogCount++;

  try {
    final user =
        FirebaseAuth.instance.currentUser?.email ??
        FirebaseAuth.instance.currentUser?.uid ??
        'Guest';

    await FirebaseFirestore.instance.collection('app_error_logs').add({
      'error_message': errorMessage,
      'user_affected': user,
      'created_at': FieldValue.serverTimestamp(),
    });
  } catch (_) {
    // Silently fail if logging fails
  }
}

Future<void> setupFCM() async {
  try {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // 1. പെർമിഷൻ ചോദിക്കുന്നു (Android 13+ & iOS)
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. എല്ലാവർക്കുമുള്ള ടോപ്പിക്ക് സബ്‌സ്‌ക്രൈബ് ചെയ്യുന്നു
      await messaging.subscribeToTopic('all_users');
      debugPrint("Subscribed to all_users topic successfully!");
    }
  } catch (e) {
    debugPrint("setupFCM error: $e");
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;

  if (!dotenv.isInitialized) {
    try {
      await dotenv.load(fileName: ".env");
    } catch (_) {}
  }

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 🛡️ Activate Firebase App Check to protect database and endpoints
  await AppCheckService.initialize();

  // Spark Plan Optimization: Enable offline disk persistence to serve reads locally
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (e) {
    debugPrint('Firestore settings config note: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _initAppServices();
  }

  void _initAppServices() {
    // Global Crash & Isolate Boundaries: Intercept exceptions immediately so Hot Reload never kills the debug session
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('[FlutterError Caught]: ${details.exceptionAsString()}');
      _logErrorToFirebase(details.exceptionAsString());
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('[PlatformDispatcher Unhandled Error Caught]: $error');
      _logErrorToFirebase(error.toString());
      return true; // Stops the Dart VM isolate from terminating
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      debugPrint('[ErrorWidget.builder Caught]: ${details.exceptionAsString()}');
      return Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Render error caught safely:\n${details.exceptionAsString()}',
              style: const TextStyle(color: Colors.red, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    };

    unawaited(_initializePlatformAndBackgroundServices());
  }

  static Future<void> _initializePlatformAndBackgroundServices() async {
    if (!kIsWeb) {
      try {
        await MobileAds.instance.initialize();
        AdMobService.instance.loadRewardedAd();
        debugPrint("Google Mobile Ads initialized successfully on startup.");
      } catch (e) {
        debugPrint("MobileAds initialization error: $e");
      }

      try {
        await ScreenProtector.protectDataLeakageOn();
        await WindowSecurityService.enableSecureScreen();
        SslPinningService.initialize();
      } catch (e) {
        debugPrint('[Security] Startup ScreenProtector notice: $e');
      }

      try {
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
        await _setupLocalNotifications();
        await NotificationManager.instance.init();
        await setupFCM();
        await AppService.initializeFCM();

        await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      } catch (e) {
        debugPrint("Notifications & FCM setup notice: $e");
      }
    }

    try {
      await MockData().initLocale();
    } catch (e) {
      debugPrint('MockData initLocale error: $e');
    }

    unawaited(_initializeBackgroundServices());
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppConfigProvider()),
        ChangeNotifierProvider.value(value: FeatureToggleService.instance),
        ChangeNotifierProvider(create: (_) => NotificationProvider()..init()),
        ChangeNotifierProvider(create: (_) => UnlockedContactsProvider()),
      ],
      child: const KurichiyarMatrimonyApp(),
    );
  }
}

Future<void> _initializeBackgroundServices() async {
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    _logErrorToFirebase(details.exceptionAsString());
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    _logErrorToFirebase(error.toString());
    return true;
  };

  try {
    unawaited(TamperDetectionService.runSecurityAudit());
  } catch (e) {
    debugPrint("Security audit notice: $e");
  }

  if (!dotenv.isInitialized) {
    try {
      await dotenv.load(fileName: ".env");
    } catch (_) {}
  }

  try {
    await LocalCacheService.instance.initialize().timeout(
      const Duration(seconds: 2),
    );
    await TharavaduService.instance.loadCachedClans().timeout(
      const Duration(seconds: 2),
    );
    TharavaduService.instance.subscribeToUpdates();
  } catch (e) {
    debugPrint("Hive init warning: $e");
  }

  // --- PRODUCTION RELEASE COMPLETE DATA & STATE RESET ---
  try {
    final prefs = await SharedPreferences.getInstance();
    final bool resetDone = prefs.getBool('prod_release_reset_v1') ?? false;
    if (!resetDone) {
      debugPrint('[Production Reset] Running one-time complete data & state reset for production release...');
      await LocalCacheService.instance.clearEntireLocalStorage();
      MockData().resetAllData();
      if (Firebase.apps.isNotEmpty) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
      }
      await prefs.clear();
      await prefs.setBool('prod_release_reset_v1', true);
      debugPrint('[Production Reset] Complete reset successful. Clean blank state initialized.');
    }
  } catch (e) {
    debugPrint('[Production Reset] Startup reset notice: $e');
  }

  // Force fetch and print real FCM token on startup (mobile platforms)
  if (!kIsWeb) {
    try {
      final realStartupToken = await FirebaseMessaging.instance.getToken();
      debugPrint('========================================');
      debugPrint('STARTUP_REAL_FCM_TOKEN: $realStartupToken');
      debugPrint('========================================');

      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      if (currentUserId != null &&
          currentUserId.isNotEmpty &&
          realStartupToken != null) {
        await NotificationManager.instance.registerFCMToken(currentUserId);
      }
    } catch (e) {
      debugPrint('fcm error: $e');
    }
  }

  try {
    await GlobalFeaturesService.instance.loadSettings().timeout(
      const Duration(seconds: 2),
    );
    GlobalFeaturesService.instance.initRealtimeListener();
    await FeatureToggleService.instance.initialize().timeout(
      const Duration(seconds: 2),
      onTimeout: () => debugPrint("FeatureToggleService init timeout, using defaults"),
    );
    FeatureToggleService.instance.initRealtimeListener();
    TharavaduService.instance.subscribeToUpdates();
    KinshipService.instance.syncTharavadsFromFirestore();
    ThugDialogues.syncDialoguesFromCloud();
    ApprovalAudioNotificationService.instance.init();
  } catch (e) {
    debugPrint("Global features init warning: $e");
  }

  // --- AUTOMATIC FCM TOKEN REGISTRATION LISTENER ---
  try {
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user != null) {
        final userId = user.uid;
        if (kIsWeb) {
          debugPrint(
            'FCM: Web platform detected. Skipping mobile FCM token fetch for user $userId.',
          );
          return;
        }
        debugPrint(
          'critical_log: Auth session detected for user $userId. Checking FCM token...',
        );
        try {
          await FirebaseMessaging.instance.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          );
          final token = await FirebaseMessaging.instance.getToken();
          if (token != null) {
            await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .doc(userId)
                .set({
                  'fcm_token': token,
                  'updated_at': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
            debugPrint(
              'critical_log: FCM TOKEN UPDATED SUCCESSFULLY FOR USER: $userId',
            );
          } else {
            debugPrint(
              'critical_error: Failed to get FCM token from Firebase.',
            );
          }
        } catch (e) {
          debugPrint('critical_error: FCM token auto-registration failed: $e');
        }
      }
    }, onError: (e) {
      debugPrint('[main.dart] authStateChanges stream error: $e');
    });
  } catch (e) {
    debugPrint("Auth state listener init warning: $e");
  }
}

class KurichiyarMatrimonyApp extends StatefulWidget {
  static bool isTesting = false;

  const KurichiyarMatrimonyApp({super.key});

  @override
  State<KurichiyarMatrimonyApp> createState() => _KurichiyarMatrimonyAppState();
}

class _KurichiyarMatrimonyAppState extends State<KurichiyarMatrimonyApp> {
  StreamSubscription<User?>? _globalAuthSubscription;

  @override
  void initState() {
    super.initState();
    try {
      if (!KurichiyarMatrimonyApp.isTesting) {
        // Dynamically listen to Firestore screenshot flag and maintain window flags in real time
        WindowSecurityService.initializeGlobalSecurity();

        _globalAuthSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
          if (user != null && !user.isAnonymous) {
            // Auto-register FCM token for the active user
            NotificationManager.instance.registerFCMToken(user.uid);
          }
        }, onError: (e) {
          debugPrint('[KurichiyarMatrimonyApp] Auth subscription error: $e');
        });

        // Subscribe to community updates (announcements, history)
        CommunityService.instance.subscribeToUpdates();
        StatusService.instance.subscribeToStatuses();
        // Sync tharavadu list with retry (handles network cold-start errors)
        TharavaduService.instance.syncClans(
          maxRetries: 5,
          retryDelay: const Duration(seconds: 4),
        );

        // Listen for real-time Admin App update configs from Firestore (app_updates/latest)
        InAppUpdateService.instance.initRealtimeUpdateListener();
      }
    } catch (e) {
      debugPrint('[KurichiyarMatrimonyApp] initState error: $e');
    }
  }

  @override
  void dispose() {
    _globalAuthSubscription?.cancel();
    WindowSecurityService.dispose();
    InAppUpdateService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = Provider.of<AppConfigProvider>(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        MockData(),
        LocalizationService.instance,
        GlobalFeaturesService.instance,
        FeatureToggleService.instance,
      ]),
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'Kurichiyar Matrimony',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: MockData().appLocale,
          theme: ThemeData(
            scaffoldBackgroundColor: const Color(0xFFFFFFFF),
            fontFamilyFallback: const [
              'Noto Sans Malayalam',
              'Manjari',
              'Roboto',
              'sans-serif',
            ],
            colorScheme: ColorScheme.fromSeed(
              seedColor: appConfig.primaryColor,
              primary: appConfig.primaryColor,
              secondary: appConfig.accentColor,
            ),
            appBarTheme: AppBarTheme(
              backgroundColor: appConfig.primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: appConfig.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
            textTheme:
                GoogleFonts.notoSansMalayalamTextTheme(
                  ThemeData.light().textTheme,
                ).apply(
                  fontFamilyFallback: const [
                    'Noto Sans Malayalam',
                    'Manjari',
                    'Roboto',
                    'sans-serif',
                  ],
                  bodyColor: const Color(0xFF333333),
                  displayColor: const Color(0xFF333333),
                ),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.white,
              selectedItemColor: Color(0xFF000080),
              unselectedItemColor: Color(0xFF718096),
              selectedLabelStyle: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.2,
                height: 1.3,
              ),
              unselectedLabelStyle: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.2,
                height: 1.3,
              ),
              showSelectedLabels: true,
              showUnselectedLabels: true,
              type: BottomNavigationBarType.fixed,
              elevation: 8,
            ),
            useMaterial3: true,
          ),
          initialRoute: '/',
          navigatorObservers: [
            globalRouteObserver,
          ],
          builder: (context, child) {
            if (appConfig.isLoading) {
              return const AppLoadingView(
                statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...',
              );
            }

            if (appConfig.systemSwitches['maintenance_mode'] == true) {
              // A very basic interceptor for Maintenance Mode
              // Note: In reality, you'd check if currentUser is NOT admin before blocking
              return Scaffold(
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.build,
                        size: 60,
                        color: appConfig.primaryColor,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'System Under Maintenance',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('We will be back shortly!'),
                    ],
                  ),
                ),
              );
            }

            Widget appContent = ResponsiveBreakpoints.builder(
              child: child!,
              breakpoints: const [
                Breakpoint(start: 0, end: 450, name: MOBILE),
                Breakpoint(start: 451, end: 800, name: TABLET),
                Breakpoint(start: 801, end: 1920, name: DESKTOP),
              ],
            );
            if (kIsWeb) {
              final mediaQuery = MediaQuery.of(context);
              if (mediaQuery.size.width > 600) {
                appContent = Container(
                  color: const Color(0xFF000B4F),
                  alignment: Alignment.center,
                  child: ClipRRect(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 480),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: appContent,
                    ),
                  ),
                );
              }
            }

            return RepaintBoundary(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.0),
                ),
                child: VerificationCallListener(
                  child: GlobalPopupInterceptor(
                    child: GlobalSecurityBlocker(child: appContent),
                  ),
                ),
              ),
            );
          },
          routes: {
            '/': (context) => const SplashScreen(),
            '/home': (context) => const AuthWrapper(child: DashboardShell()),
            '/auth_gate': (context) => const AuthGate(),
            '/auth_flow': (context) => const AuthFlowWrapper(),
            '/profile_completion': (context) => ProfileCompletionScreen(
              initialData:
                  ModalRoute.of(context)!.settings.arguments
                      as Map<String, dynamic>? ??
                  {},
            ),
            '/splash': (context) => const SplashScreen(),
            '/welcome': (context) => const WelcomeScreen(),
            '/guest': (context) => GuestScreen(),
            '/login': (context) => const LoginPage(),
            '/login_or_register': (context) => const LoginPage(),
            '/registration_type_selection': (context) => const RegistrationTypeSelectionScreen(),
            '/register': (context) => const RegistrationWizard(),
            '/agent_register': (context) => const AgentRegistrationScreen(),
            '/family_registration': (context) => const FamilyRegistrationScreen(),
            '/waiting': (context) => const WaitingScreen(),
            '/dashboard': (context) =>
                const AuthWrapper(child: DashboardShell()),
            '/agent_dashboard': (context) => const AgentDashboardShell(),
            '/agent_waiting': (context) => const AgentWaitingScreen(),
            '/agent_qr_scanner': (context) => const AgentQrScannerScreen(),
            '/qr_register': (context) => const QrRegisterScreen(),
            '/download': (context) => const PublicDownloadPage(),
            '/moiety_checker': (context) => const MoietyCheckerScreen(),
            '/smart_tharavadu_registration': (context) =>
                const FamilyRegistrationScreen(),
            '/family_tree': (context) => const RealtimeFamilyTreeScreen(),
            '/realtime_family_tree': (context) => const RealtimeFamilyTreeScreen(),
            '/user_family_tree_registration': (context) {
              final args = ModalRoute.of(context)?.settings.arguments;
              final uid = args is String
                  ? args
                  : (FirebaseAuth.instance.currentUser?.uid ?? '');
              return UserFamilyTreeRegistrationScreen(userId: uid);
            },
            '/matches': (context) => const MatchesScreen(),
            '/verification_pending': (context) => const VerificationPendingScreen(),
            '/pending': (context) => const VerificationPendingScreen(),
            '/pending_screen': (context) => const VerificationPendingScreen(),
            '/pending_approval': (context) => const VerificationPendingScreen(),

            '/upload_photo': (context) => const ForcePhotoUploadScreen(),
            '/correction': (context) => CorrectionScreen(
              profile:
                  ModalRoute.of(context)!.settings.arguments as UserProfile,
            ),
            '/guest_settings': (context) => const GuestSettingsScreen(),
            '/settings': (context) => const SettingsPage(),
            '/notification_center': (context) => const NotificationCenterScreen(),
            '/subscription_plans': (context) {
              final user = MockData().currentUser ?? UserProfile.guest();
              return SubscriptionPage(currentUser: user);
            },
            '/subscriptions': (context) {
              final user = MockData().currentUser ?? UserProfile.guest();
              return SubscriptionPage(currentUser: user);
            },
          },
          onGenerateRoute: (RouteSettings settings) {
            final name = settings.name;
            if (name != null) {
              if (name == '/profile_detail') {
                final profileId = settings.arguments as String;
                return MaterialPageRoute(
                  builder: (context) => ProfileDetailPage(profileId: profileId),
                  settings: settings,
                );
              }
              final uri = Uri.tryParse(name);
              if (uri != null) {
                final segments = uri.pathSegments;
                if (segments.length >= 2 &&
                    (segments[0] == 'profile' || segments[0] == 'p')) {
                  final profileId = segments[1].replaceAll('km-2026-', '');
                  return MaterialPageRoute(
                    builder: (context) =>
                        ProfileDetailPage(profileId: profileId),
                    settings: settings,
                  );
                }
              }
            }
            return null; // Fallback to routes map
          },
        );
      },
    );
  }
}
