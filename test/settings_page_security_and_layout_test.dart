import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/security/window_security_service.dart';
import 'package:kurichiyar_matrimony/core/services/biometric_auth_service.dart';
import 'package:kurichiyar_matrimony/features/settings/settings_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'is_app_lock_enabled': false,
      'app_lock_enabled': false,
    });
  });

  group('Settings Page & Security Flags Verification', () {
    test('WindowSecurityService completely clears FLAG_SECURE and allows screenshots', () async {
      // Verify enableSecureScreen / disableSecureScreen calls do not enable restrictions
      await WindowSecurityService.enableSecureScreen();
      expect(WindowSecurityService.currentUserAllowsScreenshots, isTrue);

      await WindowSecurityService.disableSecureScreen();
      expect(WindowSecurityService.currentUserAllowsScreenshots, isTrue);
    });

    test('BiometricAuthService isAppLockEnabled reads from SharedPreferences', () async {
      final biometric = BiometricAuthService.instance;
      expect(await biometric.isAppLockEnabled(), isFalse);

      await biometric.setAppLockEnabled(true);
      expect(await biometric.isAppLockEnabled(), isTrue);

      await biometric.setAppLockEnabled(false);
      expect(await biometric.isAppLockEnabled(), isFalse);
    });

    testWidgets('SettingsPage completely removes Allow Screenshot and provides aligned App Lock tile',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsPage(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify "Allow Screenshot" / "സ്ക്രീൻഷോട്ട് അനുവാദം" is COMPLETELY REMOVED
      expect(find.text('സ്ക്രീൻഷോട്ട് അനുവാദം (Allow Screenshot)'), findsNothing);
      expect(find.textContaining('Allow Screenshot'), findsNothing);
      expect(find.textContaining('സ്ക്രീൻഷോട്ട് അനുവാദം'), findsNothing);

      // 2. Verify App Lock tile exists with proper title & subtitle
      expect(find.text('ആപ്പ് ലോക്ക് / ഫിംഗർപ്രിന്റ് (App Lock)'), findsOneWidget);
      expect(
        find.text('ഫോൺ ഫിംഗർപ്രിന്റ് അല്ലെങ്കിൽ സ്ക്രീൻ ലോക്ക് ഉപയോഗിച്ച് ആപ്പ് സുരക്ഷിതമാക്കുക'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.fingerprint), findsOneWidget);

      // 3. Verify App Lock has a Switch widget
      final appLockSwitchFinder = find.descendant(
        of: find.widgetWithText(ListTile, 'ആപ്പ് ലോക്ക് / ഫിംഗർപ്രിന്റ് (App Lock)'),
        matching: find.byType(Switch),
      );
      expect(appLockSwitchFinder, findsOneWidget);

      // 4. Verify no RenderFlex overflow occurs
      expect(tester.takeException(), isNull);
    });
  });
}

