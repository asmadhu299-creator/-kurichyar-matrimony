import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import '../../features/auth_splash/guest_page.dart';
import '../bootstrap/app_theme_config.dart';
import '../localization/app_strings.dart';
import '../localization/localization_service.dart';
import '../providers/app_config_provider.dart';
import '../routes/app_route_generator.dart';
import '../routes/app_routes.dart';
import '../security/window_security_service.dart';
import '../services/community_service.dart';
import '../services/in_app_update_service.dart';
import '../services/notification_manager.dart';
import '../services/registration_route_helper.dart';
import '../services/status_service.dart';
import '../services/support_contact_service.dart';
import '../utils/mock_data.dart';
import 'app_viewport_wrapper.dart';
import '../../theme/app_theme.dart' show AppThemeTokens;
import '../../theme/verified_tier_theme_controller.dart';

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
  late final Map<String, WidgetBuilder> _routes;
  late final ValueNotifier<Locale> _localeNotifier;
  late final VerifiedTierThemeController _tierThemeController;
  VoidCallback? _localeSyncListener;

  @override
  void initState() {
    super.initState();
    _routes = buildAppRoutes();
    _tierThemeController = VerifiedTierThemeController();
    _localeNotifier = ValueNotifier<Locale>(MockData().appLocale);
    _localeSyncListener = () {
      final nextLocale = MockData().appLocale;
      if (_localeNotifier.value != nextLocale) {
        _localeNotifier.value = nextLocale;
      }
    };
    MockData().addListener(_localeSyncListener!);
    LocalizationService.instance.addListener(_localeSyncListener!);
    if (KurichiyarMatrimonyApp.isTesting) return;
    WindowSecurityService.initializeGlobalSecurity();
    bool sawAuthenticatedUser = FirebaseAuth.instance.currentUser != null;
    _globalAuthSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u != null) {
        sawAuthenticatedUser = true;
        if (!u.isAnonymous) {
          NotificationManager.instance.registerFCMToken(u.uid);
        }
      } else if (sawAuthenticatedUser) {
        sawAuthenticatedUser = false;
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
    if (_localeSyncListener != null) {
      MockData().removeListener(_localeSyncListener!);
      LocalizationService.instance.removeListener(_localeSyncListener!);
    }
    _localeNotifier.dispose();
    _tierThemeController.dispose();
    _globalAuthSub?.cancel();
    WindowSecurityService.dispose();
    InAppUpdateService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = Provider.of<AppConfigProvider>(context);
    return ValueListenableBuilder<Locale>(
      valueListenable: _localeNotifier,
      builder: (_, activeLocale, __) => AnimatedBuilder(
        animation: _tierThemeController,
        builder: (_, __) => MaterialApp(
        navigatorKey: appNavigatorKey,
        onGenerateTitle: (ctx) => AppStrings.of(ctx, 'appTitle'),
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: activeLocale,
        theme: buildKurichiyarAppTheme(
          appConfig,
          tier: _tierThemeController.tier,
        ),
        themeAnimationDuration: AppThemeTokens.transitionDuration,
        initialRoute: '/',
        navigatorObservers: [globalRouteObserver],
        builder: (_, child) => AppViewportWrapper(config: appConfig, child: child),
        routes: _routes,
        onGenerateRoute: onGenerateAppRoute,
        onUnknownRoute: (settings) => MaterialPageRoute<void>(
          builder: (_) => const GuestScreen(),
          settings: settings,
        ),
        ),
      ),
    );
  }
}
