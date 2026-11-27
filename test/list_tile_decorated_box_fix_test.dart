import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/matching/widgets/lineage_checker_card.dart';
import 'package:kurichiyar_matrimony/features/agreements/marriage_agreement_screen.dart';

void main() {
  testWidgets('LineageCheckerCard renders without ListTile DecoratedBox assertion',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LineageCheckerCard(),
        ),
      ),
    );

    expect(find.byType(LineageCheckerCard), findsOneWidget);
    expect(find.byType(ExpansionTile), findsOneWidget);
  });

  testWidgets('MarriageAgreementScreen CheckboxListTile renders without DecoratedBox assertion',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarriageAgreementScreen(
            groomName: 'Groom User',
            brideName: 'Bride User',
            onProceedToPay: () {},
          ),
        ),
      ),
    );

    expect(find.byType(MarriageAgreementScreen), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
  });
}
