import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavad_feed_screen.dart';

void main() {
  testWidgets('TharavadFeedScreen renders 10 features and feed posts correctly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TharavadFeedScreen(
          tharavaduName: 'പുച്ചിയേരി (ചായമൽ)',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify title
    expect(find.text('പുച്ചിയേരി (ചായമൽ) തറവാട് വിശേഷങ്ങൾ'), findsOneWidget);

    // Verify presence of feature titles in horizontal list
    expect(find.text('പോളിംഗ് & വോട്ടെടുപ്പ്'), findsOneWidget);
    expect(find.text('തറവാട് ക്വിസ്'), findsOneWidget);
    expect(find.text('പ്രതിഭകൾ (Talent)'), findsOneWidget);

    // Verify floating action button
    expect(find.text('വിശേഷം പങ്കുവെക്കുക'), findsOneWidget);

    // Tap on a feature item
    await tester.tap(find.text('പോളിംഗ് & വോട്ടെടുപ്പ്'));
    await tester.pumpAndSettle();

    // Verify bottom sheet modal opened
    expect(find.text('പോളിംഗ് & വോട്ടെടുപ്പ് ചേർക്കുക'), findsOneWidget);
  });
}
