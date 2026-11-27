import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/tharavadu_approval_request_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tharavadu Selection Strict 57 Predefined List Enforcement', () {
    testWidgets('TharavaduApprovalRequestDialog displays strictly 57 clans and NO free-text TextField',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TharavaduApprovalRequestDialog(
              currentTharavadu: 'കാര്യമ്പത്ത്',
              userId: 'test_user_1',
              memberName: 'രാഹുൽ',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify NO TextField exists for free typing custom tharavadu
      expect(find.byType(TextField), findsNothing);

      // 2. Verify DropdownButtonFormField is present
      final dropdownFinder = find.byType(DropdownButtonFormField<String>);
      expect(dropdownFinder, findsOneWidget);

      // 3. Verify total authorized clans from TharavaduService
      final clans57 = TharavaduService.allClans
          .where((c) => c.isActive && c.id >= 1 && c.id <= 57)
          .toList();
      expect(clans57.length, equals(57));

      // 4. Verify submit button is initially disabled (since no new tharavadu selected)
      final submitButtonFinder = find.widgetWithText(
        ElevatedButton,
        'അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക',
      );
      expect(submitButtonFinder, findsOneWidget);
      final ElevatedButton submitBtn = tester.widget(submitButtonFinder);
      expect(submitBtn.onPressed, isNull);

      // 5. Verify the dialog title and current tharavadu text
      expect(find.text('തറവാടിൽ മാറ്റം വരുത്തുക'), findsOneWidget);
      expect(find.textContaining('നിലവിലെ തറവാട്: കാര്യമ്പത്ത്'), findsOneWidget);
      expect(find.textContaining('അംഗീകൃത 57 തറവാടുകൾ'), findsOneWidget);
    });

    testWidgets('CustodianTharavaduSelector contains strictly 57 clans and NO free-text TextField',
        (WidgetTester tester) async {
      final firstClan = TharavaduService.allClans
          .firstWhere((c) => c.isActive && c.id >= 1 && c.id <= 57);
      final controller = TextEditingController(text: firstClan.displayLabel);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustodianTharavaduSelector(
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify NO TextField exists
      expect(find.byType(TextField), findsNothing);

      // 2. Verify DropdownButtonFormField is present
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);

      // 3. Verify the selection matches current
      expect(find.text('${firstClan.id}. ${firstClan.displayLabel}'), findsOneWidget);
    });
  });
}

