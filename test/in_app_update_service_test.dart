import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/in_app_update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InAppUpdateService Unit & UI Tests', () {
    test('Default store URL and notifiers are initialized properly', () {
      expect(InAppUpdateService.defaultStoreUrl, contains('play.google.com'));
      expect(InAppUpdateService.hasUpdateNotifier.value, isFalse);
      expect(InAppUpdateService.latestUpdateDataNotifier.value, isNull);
    });

    testWidgets('showTelegramStyleUpdateSheet displays non-blocking dismissible sheet with release notes',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      InAppUpdateService.instance.showTelegramStyleUpdateSheet(
                        context,
                        latestVersion: '1.0.4',
                        currentVersion: '1.0.1',
                        apkUrl: 'https://example.com/app.apk',
                        releaseNotes: 'പുതിയ ഡിസൈനും വേഗതയാർന്ന സെർച്ച് ഫീച്ചറുകളും ഉൾപ്പെടുത്തിയിട്ടുണ്ട്.',
                        versionCode: 4,
                      );
                    },
                    child: const Text('Show Update Sheet'),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap button to open update sheet
      await tester.tap(find.text('Show Update Sheet'));
      await tester.pumpAndSettle();

      // 1. Verify sheet header
      expect(find.text('പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്'), findsOneWidget);
      expect(find.textContaining('1.0.4'), findsOneWidget);

      // 2. Verify release notes
      expect(find.textContaining('പുതിയ ഡിസൈനും വേഗതയാർന്ന സെർച്ച് ഫീച്ചറുകളും'), findsOneWidget);

      // 3. Verify action buttons
      expect(find.text('ഡൗൺലോഡ് / ഇൻസ്റ്റാൾ ചെയ്യുക'), findsOneWidget);
      expect(find.text('പിന്നീട്'), findsOneWidget);

      // 4. Tap "പിന്നീട്" (Dismiss)
      await tester.tap(find.text('പിന്നീട്'));
      await tester.pumpAndSettle();

      // Verify sheet is dismissed
      expect(find.text('പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്'), findsNothing);
    });

    testWidgets('showTelegramStyleFloatingBanner renders floating snackbar',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      InAppUpdateService.instance.showTelegramStyleFloatingBanner(
                        context,
                        latestVersion: '1.0.4',
                        apkUrl: 'https://example.com/app.apk',
                        releaseNotes: 'പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്',
                        versionCode: 4,
                      );
                    },
                    child: const Text('Show Banner'),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Show Banner'));
      await tester.pumpAndSettle();

      expect(find.text('പുതിയ അപ്ഡേറ്റ് ലഭ്യമാണ്'), findsWidgets);
      expect(find.text('ഇൻസ്റ്റാൾ ചെയ്യുക'), findsOneWidget);
    });
  });
}

