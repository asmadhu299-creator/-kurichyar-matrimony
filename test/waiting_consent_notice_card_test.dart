import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/features/registration/waiting_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/verification_pending_screen.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/waiting_consent_notice_content.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('WaitingConsentNoticeCard shows all required Malayalam copy cleanly on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: WaitingConsentNoticeCard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsOneWidget);
    expect(
      find.text('ഇതൊരു പ്ലാറ്റ്‌ഫോം മാത്രമാണ് — അനുയോജ്യമായ പങ്കാളിയെ കണ്ടെത്താൻ നിങ്ങളെ സഹായിക്കുന്ന ഒരു വേദി.'),
      findsOneWidget,
    );
    expect(
      find.text('വീട്ടുകാരോട് പറഞ്ഞ്, പരസ്പരം സംസാരിച്ച്, കാര്യങ്ങൾ നേരിട്ട് ഉറപ്പിക്കേണ്ടത് നിങ്ങളാണ്.'),
      findsOneWidget,
    );
    for (final pt in WaitingConsentNoticeContent.points) {
      expect(find.text(pt), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('waiting_consent_checkbox')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Checking consent checkbox dismisses card and persists in SharedPreferences', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WaitingConsentNoticeCard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('waiting_consent_checkbox')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('waiting_platform_consent_dismissed'), isTrue);
  });

  testWidgets('Card remains hidden on reopen when already dismissed in prefs', (tester) async {
    SharedPreferences.setMockInitialValues({'waiting_platform_consent_dismissed': true});

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WaitingConsentNoticeCard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsNothing);
  });

  testWidgets('VerificationPendingScreen shows consent card cleanly on 320px width and hides on tick', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    expect(const WaitingScreen(), isA<WaitingScreen>());

    await tester.pumpWidget(
      const MaterialApp(
        home: VerificationPendingScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(VerificationPendingScreen), findsOneWidget);
    expect(find.text('പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു'), findsOneWidget);
    expect(
      find.text('വീട്ടുകാരോട് പറഞ്ഞ്, പരസ്പരം സംസാരിച്ച്, കാര്യങ്ങൾ നേരിട്ട് ഉറപ്പിക്കേണ്ടത് നിങ്ങളാണ്.'),
      findsOneWidget,
    );

    final checkbox = find.byKey(const ValueKey('waiting_consent_checkbox'));
    await tester.ensureVisible(checkbox);
    await tester.pump();
    await tester.tap(checkbox);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byKey(const ValueKey('waiting_consent_card')), findsNothing);
    expect(find.text('നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിന്റെ പരിശോധനയിലാണ്'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
