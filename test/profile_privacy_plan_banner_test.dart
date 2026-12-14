import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/registration/registration_wizard.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/profile_privacy_plan_banner.dart';

void main() {
  testWidgets('ProfilePrivacyPlanBanner renders 6-month ₹100 auto-unlock Malayalam copy cleanly on 320px width', (tester) async {
    expect(const RegistrationWizard(), isA<Widget>());
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: ProfilePrivacyPlanBanner(amount: 100, durationMonths: 6),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('6 മാസം കാലയളവ്'), findsOneWidget);
    expect(find.text('കാലാവധി: 6 മാസം (₹100 — 6 മാസത്തേക്ക്)'), findsOneWidget);
    expect(
      find.text('6 മാസത്തേക്ക് നിങ്ങളെ ആരും കാണില്ല; നിങ്ങൾക്ക് എല്ലാവരെയും കാണാം.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('6 മാസം കഴിഞ്ഞാൽ ലോക്ക് ഓട്ടോമാറ്റിക്കായി ഒഴിവാകും'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
