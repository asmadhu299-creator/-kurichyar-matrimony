// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/main.dart';
import 'package:kurichiyar_matrimony/core/widgets/logo_widget.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:provider/provider.dart';
import 'package:kurichiyar_matrimony/core/providers/app_config_provider.dart';
import 'package:kurichiyar_matrimony/core/providers/notification_provider.dart';
import 'package:kurichiyar_matrimony/core/providers/unlocked_contacts_provider.dart';

void main() {
  testWidgets('App rendering smoke test', (WidgetTester tester) async {
    await dotenv.load(fileName: ".env");

    KurichiyarMatrimonyApp.isTesting = true;
    MockData().logout();
    // Mock the Terms and Conditions agreement state
    SharedPreferences.setMockInitialValues({'hasAgreedTerms': true});

    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppConfigProvider()),
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider(create: (_) => UnlockedContactsProvider()),
        ],
        child: const KurichiyarMatrimonyApp(),
      ),
    );
    
    // Pump multiple frames to let SharedPreferences, MethodChannels, and async permission checks resolve
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Verify that the splash screen with LogoWidget is rendered initially
    expect(find.byType(LogoWidget), findsOneWidget);

    // Fast-forward past the splash screen transition (2.6s timer)
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump(const Duration(milliseconds: 500));

    // Tap on the Moiety Checker tab in the bottom navigation bar
    final checkerTab = find.text('Moiety Checker');
    if (checkerTab.evaluate().isNotEmpty) {
      await tester.tap(checkerTab);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Moiety Compatibility Checker'), findsAtLeast(1));
    }
  });
}
