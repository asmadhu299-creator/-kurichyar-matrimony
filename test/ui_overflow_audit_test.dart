import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/widgets/security_pin_dialog.dart';
import 'package:kurichiyar_matrimony/core/widgets/support_dialog.dart';
import 'package:kurichiyar_matrimony/features/premium_packages/payment_success_dialog.dart';
import 'package:kurichiyar_matrimony/report_post_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UI Overflow Audit Tests (320px width & 480px height)', () {
    testWidgets('PaymentSuccessDialog renders without any overflow on narrow screen', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PaymentSuccessDialog(planName: 'Gold Premium Plan (ഒരു വർഷത്തേക്ക്)'),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('പേയ്മെന്റ് വിജയിച്ചു! 🎉'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SecurityPinDialog renders without any overflow on narrow screen with large font scale', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 480),
              textScaler: TextScaler.linear(1.4),
            ),
            child: Scaffold(
              body: SecurityPinDialog(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Security Verification'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ReportPostSheet renders without any overflow on narrow screen with keyboard inset', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 480),
              viewInsets: EdgeInsets.only(bottom: 120),
            ),
            child: Scaffold(
              body: ReportPostSheet(
                postId: 'sample_post_123',
                reporterProfileId: 'user_456',
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('പ്രൊഫൈൽ / പോസ്‌റ്റ് പരാതി'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showSupportDialog renders without overflow on 320px width', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showSupportDialog(ctx),
                  child: const Text('Support'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();

      expect(find.text('ഫോൺ സഹായം'), findsOneWidget);
      expect(find.text('ഇമെയിൽ സഹായം'), findsOneWidget);
      expect(find.text('+91 81290 57934'), findsOneWidget);
      expect(find.text('Kurichar8@gmail.com'), findsOneWidget);
      expect(find.text('kurichiyarmatrimony.app'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
