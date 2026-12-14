import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import '../bootstrap/app_theme_config.dart';
import '../localization/localization_service.dart';
import '../providers/app_config_provider.dart';
import '../routes/app_route_generator.dart';
import '../routes/app_routes.dart';
import '../security/window_security_service.dart';
import '../services/community_service.dart';
import '../services/feature_toggle_service.dart';
import '../services/global_features_service.dart';
import '../services/in_app_update_service.dart';
import '../services/notification_manager.dart';
import '../services/registration_route_helper.dart';
import '../services/status_service.dart';
import '../services/support_contact_service.dart';
import '../utils/mock_data.dart';
import 'app_viewport_wrapper.dart';

final RouteObserver<PageRoute> globalRouteObserver = RouteObserver<PageRoute>();
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class KurichiyarMatrimonyApp extends StatefulWidget {
  static bool isTesting = false;
  const KurichiyarMatrimonyApp({super.key});

  @override
  State<KurichiyarMatrimonyApp> createState() => _KurichiyarMatrimonyAppState();
}

class _KurichiyarMatrimonyAppState extends State<KurichiyarMatrimonyApp> {
  StreamSubscription<User?>? _globalAuthSub;

  @override
  void initState() {
    super.initState();
    if (KurichiyarMatrimonyApp.isTesting) return;
    WindowSecurityService.initializeGlobalSecurity();
    _globalAuthSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u != null && !u.isAnonymous) {
        NotificationManager.instance.registerFCMToken(u.uid);
      } else if (u == null) {
        RegistrationRouteHelper.clearStaleSession();
      }
    }, onError: (_) {});
    CommunityService.instance.subscribeToUpdates();
    StatusService.instance.subscribeToStatuses();
    SupportContactService.instance.startListening();
    unawaited(TharavaduService.instance.syncClans(maxRetries: 1, retryDelay: const Duration(seconds: 1)));
    InAppUpdateService.instance.initRealtimeUpdateListener();
  }

  @override
  void dispose() {
    _globalAuthSub?.cancel();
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
      builder: (_, __) => MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Kurichiyar Matrimony',
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: MockData().appLocale,
        theme: buildKurichiyarAppTheme(appConfig),
        initialRoute: '/',
        navigatorObservers: [globalRouteObserver],
        builder: (_, child) => AppViewportWrapper(config: appConfig, child: child),
        routes: buildAppRoutes(),
        onGenerateRoute: onGenerateAppRoute,
      ),
    );
  }
}
