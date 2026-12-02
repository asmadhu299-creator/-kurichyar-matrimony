import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../core/localization/localization_service.dart';
import '../core/providers/app_config_provider.dart';
import '../core/security/window_security_service.dart';
import '../core/services/global_features_service.dart';
import '../core/services/in_app_update_service.dart';
import '../core/utils/mock_data.dart';
import 'app_route_generator.dart';
import 'app_routes.dart';
import 'app_shell_builder.dart';
import 'app_startup_subscriptions.dart';
import 'app_theme.dart';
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

  @override
  void initState() {
    super.initState();
    if (!KurichiyarMatrimonyApp.isTesting) {
      _globalAuthSubscription =
          startKurichiyarRuntimeSubscriptions(context, () => mounted);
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
      ]),
      builder: (context, _) => MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Kurichiyar Matrimony',
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: MockData().appLocale,
        theme: buildKurichiyarAppTheme(appConfig),
        initialRoute: '/',
        navigatorObservers: [globalRouteObserver],
        builder: (ctx, child) => buildKurichiyarAppShell(ctx, child, appConfig),
        routes: buildKurichiyarRoutes(),
        onGenerateRoute: onGenerateKurichiyarRoute,
      ),
    );
  }
}

Future<void> initMyAppServices() => initializePlatformAndBackgroundServices();
