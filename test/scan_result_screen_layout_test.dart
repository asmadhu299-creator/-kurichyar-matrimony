import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';
import 'package:kurichiyar_matrimony/screens/scan_result_screen.dart';

void main() {
  testWidgets('KinshipAddressCard renders without overflow on 320px narrow screens', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final testResult = {
      'callTargetAs': 'ജ്യേഷ്ഠൻ (മുതിർന്ന ചേട്ടൻ)',
      'targetCallsUserAs': 'ഇളയ സഹോദരൻ (അനിയൻ)',
      'relationshipNote': 'മാതൃദായ പാരമ്പര്യപ്രകാരം ഒരേ തറവാട്ടിലെ അടുത്ത തലമുറ അംഗം',
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: KinshipAddressCard(result: testResult),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(KinshipAddressCard), findsOneWidget);
    expect(find.text('ജ്യേഷ്ഠൻ (മുതിർന്ന ചേട്ടൻ)'), findsOneWidget);
  });

  testWidgets('ScanResultScreen layout renders inside SingleChildScrollView without overflow on narrow width', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final currentUser = PersonModel(
      id: 'user_1',
      name: 'രാഘവൻ പലോടൻ വളരെ നീളമുള്ള പേര്',
      tharavadu: 'പലോടൻ തറവാട് വയനാട്',
      relationRole: 'ഞാൻ',
      gender: 'male',
      moiety: 'പന്തി',
      birthYear: '1980',
    );

    final scannedPerson = PersonModel(
      id: 'user_2',
      name: 'ചന്ദ്രൻ നെല്ലിയമ്പം വലിയ തറവാട് പ്രതിനിധി',
      tharavadu: 'നെല്ലിയമ്പം തറവാട് മാനന്തവാടി',
      relationRole: 'ബന്ധു',
      gender: 'male',
      moiety: 'ബന്ധു',
      birthYear: '1982',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ScanResultScreen(
          scannedPerson: scannedPerson,
          currentUser: currentUser,
        ),
      ),
    );

    // Let any async evaluation resolve
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Verify SingleChildScrollView is present
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(find.text('കുടുംബ ബന്ധുത്വ പരിശോധന'), findsOneWidget);
  });
}
