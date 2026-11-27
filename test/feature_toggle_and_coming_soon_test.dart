import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/feature_toggle_service.dart';
import 'package:kurichiyar_matrimony/features/auth_splash/widgets/guest_auth_bottom_sheet.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/registration_type_selection_body.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _TestHttpOverrides();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeatureToggleService.instance.clearTestOverrides();
  });

  tearDown(() {
    FeatureToggleService.instance.clearTestOverrides();
  });

  Widget buildTestableWidget(Widget child, {NavigatorObserver? observer}) {
    return MaterialApp(
      navigatorObservers: observer != null ? [observer] : [],
      routes: {
        '/agent_register': (context) => const Scaffold(body: Text('Agent Screen Placeholder')),
        '/family_registration': (context) => const Scaffold(body: Text('Family Screen Placeholder')),
      },
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ml', ''),
        Locale('en', ''),
      ],
      home: child,
    );
  }

  group('Feature Toggle & Coming Soon Handler Tests', () {
    test('1. FeatureToggleService defaults to enabled and properly overrides flags', () {
      final service = FeatureToggleService.instance;

      // Defaults
      expect(service.isAgentRegEnabled, isTrue);
      expect(service.isFamilyTreeEnabled, isTrue);

      // Disable agent registration
      service.setFeatureOverride(FeatureToggleService.keyAgentRegEnabled, false);
      expect(service.isAgentRegEnabled, isFalse);
      expect(service.isFamilyTreeEnabled, isTrue);

      // Disable family tree
      service.setFeatureOverride(FeatureToggleService.keyFamilyTreeEnabled, false);
      expect(service.isAgentRegEnabled, isFalse);
      expect(service.isFamilyTreeEnabled, isFalse);

      // Reset
      service.clearTestOverrides();
      expect(service.isAgentRegEnabled, isTrue);
      expect(service.isFamilyTreeEnabled, isTrue);
    });

    test('2. FeatureToggleService flagsStream emits updates to subscribers', () async {
      final service = FeatureToggleService.instance;
      final emitted = <Map<String, bool>>[];

      final sub = service.flagsStream.listen((event) {
        emitted.add(event);
      });

      service.setFeatureOverride(FeatureToggleService.keyAgentRegEnabled, false);
      await Future.delayed(const Duration(milliseconds: 10));

      service.setFeatureOverride(FeatureToggleService.keyFamilyTreeEnabled, false);
      await Future.delayed(const Duration(milliseconds: 10));

      await sub.cancel();

      expect(emitted.isNotEmpty, isTrue);
      expect(emitted.last[FeatureToggleService.keyAgentRegEnabled], isFalse);
      expect(emitted.last[FeatureToggleService.keyFamilyTreeEnabled], isFalse);
    });

    testWidgets('3. Disabled Agent button stays visible, blocks navigation, and triggers Coming Soon (ഉടൻ വരുന്നു)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      // Turn OFF agent registration
      FeatureToggleService.instance.setFeatureOverride(
        FeatureToggleService.keyAgentRegEnabled,
        false,
      );

      final observer = _MockNavigatorObserver();

      await tester.pumpWidget(
        buildTestableWidget(
          const Scaffold(
            body: GuestAuthBottomSheet(),
          ),
          observer: observer,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Button MUST remain visible on interface
      final agentButton = find.text('ഏജന്റ് രജിസ്ട്രേഷൻ / ലോഗിൻ');
      expect(agentButton, findsOneWidget);

      // 2. Tap the disabled button
      await tester.tap(agentButton);
      await tester.pump();

      // 3. Navigation is strictly blocked: Agent screen placeholder is never pushed
      expect(find.text('Agent Screen Placeholder'), findsNothing);
      expect(observer.pushedRoutes.where((r) => r.settings.name == '/agent_register').isEmpty, isTrue);

      // 4. "Coming Soon" (ഉടൻ വരുന്നു) is instantly triggered via SnackBar
      expect(find.textContaining('ഉടൻ വരുന്നു'), findsOneWidget);
      expect(find.textContaining('Coming Soon'), findsOneWidget);

      // Button is still visible on screen
      expect(agentButton, findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('4. Disabled Family Tree button stays visible, blocks navigation, and triggers Coming Soon (ഉടൻ വരുന്നു)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      // Turn OFF family tree
      FeatureToggleService.instance.setFeatureOverride(
        FeatureToggleService.keyFamilyTreeEnabled,
        false,
      );

      final observer = _MockNavigatorObserver();

      await tester.pumpWidget(
        buildTestableWidget(
          const Scaffold(
            body: GuestAuthBottomSheet(),
          ),
          observer: observer,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Button MUST remain visible on interface
      final familyButton = find.text('കുടുംബമാല (Family Tree)');
      expect(familyButton, findsOneWidget);

      // 2. Tap the disabled button
      await tester.tap(familyButton);
      await tester.pump();

      // 3. Navigation is strictly blocked
      expect(find.text('Family Screen Placeholder'), findsNothing);

      // 4. "Coming Soon" (ഉടൻ വരുന്നു) is instantly triggered
      expect(find.textContaining('ഉടൻ വരുന്നു'), findsOneWidget);
      expect(find.textContaining('Coming Soon'), findsOneWidget);

      // Button is still visible on screen
      expect(familyButton, findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('5. Enabled buttons navigate normally when flags are ON', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      // Both flags are ON (default)
      FeatureToggleService.instance.clearTestOverrides();

      final observer = _MockNavigatorObserver();

      await tester.pumpWidget(
        buildTestableWidget(
          const Scaffold(
            body: GuestAuthBottomSheet(),
          ),
          observer: observer,
        ),
      );
      await tester.pumpAndSettle();

      // Tap agent button
      final agentButton = find.text('ഏജന്റ് രജിസ്ട്രേഷൻ / ലോഗിൻ');
      await tester.tap(agentButton);
      await tester.pumpAndSettle();

      // Verifies route was pushed
      expect(observer.pushedRoutes.any((r) => r.settings.name == '/agent_register'), isTrue);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('6. RegistrationTypeSelectionBody honors feature flags for Agent & Family Tree options', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1200));

      // Turn OFF both
      FeatureToggleService.instance.setFeatureOverride(FeatureToggleService.keyAgentRegEnabled, false);
      FeatureToggleService.instance.setFeatureOverride(FeatureToggleService.keyFamilyTreeEnabled, false);

      await tester.pumpWidget(
        buildTestableWidget(
          const Scaffold(
            body: SingleChildScrollView(
              child: RegistrationTypeSelectionBody(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Buttons are visible
      final agentOption = find.text('ഏജന്റായി അപേക്ഷിക്കാം');
      final familyOption = find.text('കുടുംബ വിവരങ്ങൾ ചേർക്കാം');
      expect(agentOption, findsOneWidget);
      expect(familyOption, findsOneWidget);

      // Tap Agent option -> blocked + Coming Soon
      await tester.tap(agentOption);
      await tester.pump();
      expect(find.textContaining('ഉടൻ വരുന്നു'), findsOneWidget);

      // Tap Family option -> blocked + Coming Soon
      await tester.tap(familyOption);
      await tester.pump();
      expect(find.textContaining('ഉടൻ വരുന്നു'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });
  });
}

class _MockNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoutes.add(route);
    super.didPush(route, previousRoute);
  }
}

