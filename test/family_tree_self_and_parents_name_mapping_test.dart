import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/widgets/family_tree_view.dart';
import 'package:kurichiyar_matrimony/features/family_tree/controllers/family_tree_controller.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/family_tree_node_card.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';

void main() {
  group('Family Tree Self & Parents Name Mapping Tests', () {
    test('FamilyTreeController.resolveSelfData maps fullName from user doc when tree has placeholder', () {
      final selfData = FamilyTreeController.resolveSelfData(
        {
          'self': {'name': 'ഞാൻ', 'tharavadu': ''},
        },
        {
          'fullName': 'അനൂപ് കുറിച്ച്യൻ',
          'tharavadu': 'നെല്ലിയമ്പം',
          'gender': 'male',
        },
      );

      expect(selfData['name'], 'അനൂപ് കുറിച്ച്യൻ');
      expect(selfData['fullName'], 'അനൂപ് കുറിച്ച്യൻ');
    });

    test('FamilyTreeController.resolveSelfData maps full_name or name from user doc', () {
      final selfData = FamilyTreeController.resolveSelfData(
        {
          'self': {'name': 'N/A'},
        },
        {
          'full_name': 'രാഹുൽ കുമാരൻ',
          'gender': 'male',
        },
      );

      expect(selfData['name'], 'രാഹുൽ കുമാരൻ');
    });

    test('FamilyTreeController.resolveFatherData and resolveMotherData map names from user doc', () {
      final fatherData = FamilyTreeController.resolveFatherData(
        {
          'father': {'name': 'അച്ഛൻ'},
        },
        {
          'fatherName': 'വേലായുധൻ കാരണവർ',
        },
      );

      expect(fatherData['name'], 'വേലായുധൻ കാരണവർ');

      final motherData = FamilyTreeController.resolveMotherData(
        {
          'mother': {'name': 'അമ്മ'},
        },
        {
          'mother_name': 'ജാനകി അമ്മ',
        },
      );

      expect(motherData['name'], 'ജാനകി അമ്മ');
    });

    testWidgets('FamilyTreeNodeCard displays resolved full name for Self node', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: FamilyTreeNodeCard(
                userId: 'test_user_1',
                roleKey: 'self',
                roleLabel: 'ഞാൻ',
                memberData: {
                  'name': 'ഞാൻ',
                  'fullName': 'കിരൺ കുറിച്ച്യൻ',
                  'tharavadu': 'നെല്ലിയമ്പം',
                },
                selfData: {
                  'fullName': 'കിരൺ കുറിച്ച്യൻ',
                },
                isSelf: true,
              ),
            ),
          ),
        ),
      );

      // Should display actual full name rather than "ഞാൻ" or "N/A"
      expect(find.text('കിരൺ കുറിച്ച്യൻ'), findsOneWidget);
      expect(find.text('ഞാൻ'), findsOneWidget); // Role subtitle label
    });

    testWidgets('FamilyTreeNodeCard retrieves Self name from selfData when memberData only has generic role', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: FamilyTreeNodeCard(
                userId: 'test_user_2',
                roleKey: 'self',
                roleLabel: 'ഞാൻ',
                memberData: {
                  'name': 'ഞാൻ',
                  'tharavadu': 'പുച്ചേരി',
                },
                selfData: {
                  'fullName': 'ദിവ്യ ശ്രീ',
                  'tharavadu': 'പുച്ചേരി',
                },
                isSelf: true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('ദിവ്യ ശ്രീ'), findsOneWidget);
    });

    testWidgets('FamilyTreeNodeCard displays Father & Mother retrieved names', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FamilyTreeNodeCard(
                  userId: 'test_user_3',
                  roleKey: 'father',
                  roleLabel: 'അച്ഛൻ',
                  memberData: {'name': 'അച്ഛൻ'},
                  selfData: {'fatherName': 'കാലൻ രാമൻ'},
                  isSelf: false,
                ),
                FamilyTreeNodeCard(
                  userId: 'test_user_3',
                  roleKey: 'mother',
                  roleLabel: 'അമ്മ',
                  memberData: {'name': 'അമ്മ'},
                  selfData: {'mother_name': 'നീലി അമ്മ'},
                  isSelf: false,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('അച്ഛൻ: കാലൻ രാമൻ'), findsOneWidget);
      expect(find.text('അമ്മ: നീലി അമ്മ'), findsOneWidget);
    });

    test('FamilyTreeView.fromModels maps resolved full name to myName', () {
      final selfPerson = PersonModel(
        id: 'self_1',
        name: 'ഞാൻ',
        extraData: {
          'fullName': 'ശരത് മോഹൻ',
          'fatherName': 'മോഹനൻ',
          'motherName': 'ലക്ഷ്മി',
        },
      );

      final treeView = FamilyTreeView.fromModels(self: selfPerson);
      expect(treeView.myName, 'ശരത് മോഹൻ');
      expect(treeView.fatherName, 'മോഹനൻ');
      expect(treeView.motherName, 'ലക്ഷ്മി');
    });
  });
}

