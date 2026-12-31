import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'core/bootstrap/app_error_logger.dart';
import 'core/bootstrap/app_services_bootstrapper.dart';
import 'core/providers/app_config_provider.dart';
import 'core/providers/notification_provider.dart';
import 'core/providers/unlocked_contacts_provider.dart';
import 'core/services/app_check_service.dart';
import 'core/services/feature_toggle_service.dart';
import 'core/widgets/kurichiyar_matrimony_app.dart';
import 'firebase_options.dart';

export 'core/bootstrap/app_notifications_setup.dart'
    show flutterLocalNotificationsPlugin;
export 'core/widgets/kurichiyar_matrimony_app.dart'
    show KurichiyarMatrimonyApp, appNavigatorKey, globalRouteObserver;

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    configureGlobalErrorHandlers();
    GoogleFonts.config.allowRuntimeFetching = true;

    if (!dotenv.isInitialized) {
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      try {
        FirebaseFirestore.instance.settings = const Settings(
          persistenceEnabled: true,
          cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
        );
      } catch (e) {
        debugPrint('Firestore settings config note: $e');
      }
    } catch (e) {
      debugPrint('Firebase init note: $e');
    }

    runApp(const MyApp());
  }, (error, stackTrace) {
    debugPrint('Uncaught async error: $error\n$stackTrace');
    FlutterError.dumpErrorToConsole(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'async error handler',
      ),
    );
  });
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
    configureGlobalErrorHandlers();
    unawaited(AppCheckService.initialize());
    unawaited(AppServicesBootstrapper.initializeAll());
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppConfigProvider()),
        ChangeNotifierProvider.value(value: FeatureToggleService.instance),
        ChangeNotifierProvider(create: (_) => NotificationProvider()..init()),
        ChangeNotifierProvider(
          create: (_) => UnlockedContactsProvider()..initializeForAuth(),
        ),
      ],
      child: const KurichiyarMatrimonyApp(),
    );
  }
}
