import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/features/family_tree/family_registration_screen.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/registration/family_tree_login_view.dart';
import 'package:kurichiyar_matrimony/features/agent_registration/agent_registration_screen.dart';
import 'package:kurichiyar_matrimony/features/agent_registration/widgets/agent_login_view.dart';
import 'package:kurichiyar_matrimony/features/auth_splash/widgets/guest_auth_bottom_sheet.dart';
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
  });

  Widget buildTestableWidget(Widget child) {
    return MaterialApp(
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

  group('Family Tree & Agent Registration/Login UI & Auth Tests', () {
    testWidgets('FamilyRegistrationScreen includes both Register and Login tabs and toggles between them', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      await tester.pumpWidget(
        buildTestableWidget(const FamilyRegistrationScreen()),
      );
      await tester.pumpAndSettle();

      // 1. Verify Top TabBar has both Register and Login options
      expect(find.text('രജിസ്റ്റർ ചെയ്യുക'), findsWidgets);
      expect(find.text('ലോഗിൻ ചെയ്യുക'), findsWidgets);

      // 2. Initial state is Registration form
      expect(find.text('കുടുംബമാല രജിസ്ട്രേഷൻ'), findsOneWidget);
      expect(find.byType(FamilyTreeLoginView), findsNothing);

      // 3. Verify presence of prompt button on the registration form
      expect(find.text('ഇതിനകം രജിസ്റ്റർ ചെയ്തവരാണോ?'), findsWidgets);

      // 4. Verify visible Back Arrow in AppBar
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

      // 5. Tap Login tab to switch
      await tester.tap(find.text('ലോഗിൻ ചെയ്യുക').first);
      await tester.pumpAndSettle();

      // 6. Verify Login view is now displayed
      expect(find.text('കുടുംബമാല ലോഗിൻ'), findsWidgets);
      expect(find.byType(FamilyTreeLoginView), findsOneWidget);
      expect(find.text('✉️ ഇമെയിൽ ഒടിപി (Email OTP)'), findsOneWidget);
      expect(find.text('🔑 പാസ്‌വേഡ് (Password)'), findsOneWidget);

      // 7. Tap Register button inside login view to switch back
      final registerBackBtn = find.text('കുടുംബമാല രജിസ്ട്രേഷൻ (Register Now)');
      expect(registerBackBtn, findsOneWidget);
      await tester.tap(registerBackBtn);
      await tester.pumpAndSettle();

      expect(find.byType(FamilyTreeLoginView), findsNothing);
      expect(find.text('കുടുംബമാല രജിസ്ട്രേഷൻ'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('AgentRegistrationScreen includes both Register and Login tabs and toggles between them', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      await tester.pumpWidget(
        buildTestableWidget(const AgentRegistrationScreen()),
      );
      await tester.pumpAndSettle();

      // 1. Verify Top TabBar has both Agent Register and Agent Login options
      expect(find.text('ഏജന്റ് രജിസ്ട്രേഷൻ'), findsWidgets);
      expect(find.text('ഏജന്റ് ലോഗിൻ'), findsWidgets);

      // 2. Initial state is Agent Registration form
      expect(find.byType(AgentLoginView), findsNothing);

      // 3. Verify presence of prompt button on the agent registration form
      expect(find.text('ഇതിനകം ഏജന്റായി രജിസ്റ്റർ ചെയ്തവരാണോ?'), findsWidgets);

      // 4. Verify visible Back Arrow in AppBar
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

      // 5. Tap Agent Login tab to switch
      await tester.tap(find.text('ഏജന്റ് ലോഗിൻ').first);
      await tester.pumpAndSettle();

      // 6. Verify Agent Login view is displayed
      expect(find.byType(AgentLoginView), findsOneWidget);
      expect(find.text('Agent Portal • Partner Login'), findsOneWidget);
      expect(find.text('📱 ഫോൺ നമ്പർ (Phone)'), findsOneWidget);
      expect(find.text('✉️ ഇമെയിൽ (Email)'), findsOneWidget);

      // 7. Tap switch to register button to switch back
      final registerBackBtn = find.text('ഏജന്റ് രജിസ്ട്രേഷൻ (Register as Agent)');
      expect(registerBackBtn, findsOneWidget);
      await tester.tap(registerBackBtn);
      await tester.pumpAndSettle();

      expect(find.byType(AgentLoginView), findsNothing);
      expect(find.text('Agent Portal • Partner Registration'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('GuestAuthBottomSheet renders Yellow Agent button and Red Family Tree button with clear Register/Login labels', (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1000));

      await tester.pumpWidget(
        buildTestableWidget(
          const Scaffold(
            body: GuestAuthBottomSheet(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Yellow Agent button exists with label
      expect(find.text('ഏജന്റ് രജിസ്ട്രേഷൻ / ലോഗിൻ'), findsOneWidget);
      expect(find.byIcon(Icons.assignment_ind), findsWidgets);

      // Verify Red Family Tree button exists with label
      expect(find.text('കുടുംബമാല (Family Tree)'), findsOneWidget);
      expect(find.byIcon(Icons.account_tree_outlined), findsWidgets);

      await tester.binding.setSurfaceSize(null);
    });
  });
}

