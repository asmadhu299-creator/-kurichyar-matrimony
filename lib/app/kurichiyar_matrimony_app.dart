import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../core/localization/localization_service.dart';
import '../core/providers/app_config_provider.dart';
import '../core/security/window_security_service.dart';
import '../core/services/in_app_update_service.dart';
import '../core/utils/mock_data.dart';
import '../features/auth_splash/guest_page.dart';
import 'app_route_generator.dart';
import 'app_routes.dart';
import 'app_shell_builder.dart';
import 'app_startup_subscriptions.dart';
import 'app_theme.dart';
import '../theme/app_theme.dart' show AppThemeTokens;
import '../theme/verified_tier_theme_controller.dart';
import 'background_services_init.dart';

final RouteObserver<PageRoute> globalRouteObserver = RouteObserver<PageRoute>();
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class KurichiyarMatrimonyApp extends StatefulWidget {
  static bool isTesting = false;
  const KurichiyarMatrimonyApp({super.key});

  @override
  State<KurichiyarMatrimonyApp> createState() => _KurichiyarMatrimonyAppState();
}

class _KurichiyarMatrimonyAppState extends State<KurichiyarMatrimonyApp> {
  StreamSubscription<User?>? _globalAuthSubscription;
  late final Map<String, WidgetBuilder> _routes;
  late final ValueNotifier<Locale> _localeNotifier;
  late final VerifiedTierThemeController _tierThemeController;
  VoidCallback? _localeSyncListener;

  @override
  void initState() {
    super.initState();
    _routes = buildKurichiyarRoutes();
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
    if (!KurichiyarMatrimonyApp.isTesting) {
      _globalAuthSubscription =
          startKurichiyarRuntimeSubscriptions(context, () => mounted);
    }
  }

  @override
  void dispose() {
    if (_localeSyncListener != null) {
      MockData().removeListener(_localeSyncListener!);
      LocalizationService.instance.removeListener(_localeSyncListener!);
    }
    _localeNotifier.dispose();
    _tierThemeController.dispose();
    _globalAuthSubscription?.cancel();
    WindowSecurityService.dispose();
    InAppUpdateService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = Provider.of<AppConfigProvider>(context);
    return ValueListenableBuilder<Locale>(
      valueListenable: _localeNotifier,
      builder: (context, activeLocale, _) => AnimatedBuilder(
        animation: _tierThemeController,
        builder: (context, _) => MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Kurichiyar Matrimony',
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: activeLocale,
        theme: buildKurichiyarAppTheme(tier: _tierThemeController.tier),
        themeAnimationDuration: AppThemeTokens.transitionDuration,
        initialRoute: '/',
        navigatorObservers: [globalRouteObserver],
        builder: (ctx, child) => buildKurichiyarAppShell(ctx, child, appConfig),
        routes: _routes,
        onGenerateRoute: onGenerateKurichiyarRoute,
        onUnknownRoute: (settings) => MaterialPageRoute<void>(
          builder: (_) => const GuestScreen(),
          settings: settings,
        ),
        ),
      ),
    );
  }
}

Future<void> initMyAppServices() => initializePlatformAndBackgroundServices();
