import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/family_tree/controllers/family_tree_controller.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/family_tree_node_card.dart';

void main() {
  group('Two-Way Family Tree Linking & Parent Rendering Tests', () {
    test('1.1 Parent-Child Reciprocal Link: resolveFatherData and resolveMotherData bind from linked parent profile', () {
      final childUserDoc = {
        'uid': 'child_001',
        'fullName': 'അനൂപ് രാമൻ',
        'father_id': 'father_101',
        'mother_id': 'mother_202',
      };

      final linkedFatherDoc = {
        'uid': 'father_101',
        'full_name': 'രാമൻ നമ്പ്യാർ',
        'name': 'ഞാൻ', // Note: placeholder in father's own doc should be bypassed
        'tharavadu': 'നെല്ലിയമ്പം',
      };

      final linkedMotherDoc = {
        'uid': 'mother_202',
        'fullName': 'ദേവകി അമ്മ',
        'name': 'ഞാൻ',
        'tharavadu': 'പൂച്ചേരി',
      };

      final fatherData = FamilyTreeController.resolveFatherData(
        {},
        childUserDoc,
        linkedFather: linkedFatherDoc,
      );

      final motherData = FamilyTreeController.resolveMotherData(
        {},
        childUserDoc,
        linkedMother: linkedMotherDoc,
      );

      expect(fatherData['name'], 'രാമൻ നമ്പ്യാർ');
      expect(fatherData['father_name'], 'രാമൻ നമ്പ്യാർ');
      expect(fatherData['father_id'], 'father_101');

      expect(motherData['name'], 'ദേവകി അമ്മ');
      expect(motherData['mother_name'], 'ദേവകി അമ്മ');
      expect(motherData['mother_id'], 'mother_202');
    });

    test('1.2 Spouse Linking: resolveSpouseData binds linked spouse profile across husband & wife perspectives', () {
      final husbandDoc = {
        'uid': 'husband_1',
        'name': 'സുരേഷ് കുമാർ',
        'gender': 'male',
        'is_married': true,
        'spouse_uid': 'wife_1',
      };

      final linkedWifeDoc = {
        'uid': 'wife_1',
        'full_name': 'ഷീജ സുരേഷ്',
        'gender': 'female',
        'tharavadu': 'കണിയാരം',
      };

      // Viewing from Husband's perspective
      final spouseForHusband = FamilyTreeController.resolveSpouseData(
        {},
        husbandDoc,
        linkedSpouse: linkedWifeDoc,
        isWifePerspective: false,
      );

      expect(spouseForHusband['name'], 'ഷീജ സുരേഷ്');
      expect(spouseForHusband['role'], 'ഭാര്യ');
      expect(spouseForHusband['tharavadu'], 'കണിയാരം');

      // Viewing from Wife's perspective
      final wifeDoc = {
        'uid': 'wife_1',
        'name': 'ഷീജ സുരേഷ്',
        'gender': 'female',
        'is_married': true,
        'spouse_uid': 'husband_1',
      };

      final linkedHusbandDoc = {
        'uid': 'husband_1',
        'full_name': 'സുരേഷ് കുമാർ',
        'gender': 'male',
        'tharavadu': 'പൂച്ചേരി',
      };

      final spouseForWife = FamilyTreeController.resolveSpouseData(
        {},
        wifeDoc,
        linkedSpouse: linkedHusbandDoc,
        isWifePerspective: true,
      );

      expect(spouseForWife['name'], 'സുരേഷ് കുമാർ');
      expect(spouseForWife['role'], 'ഭർത്താവ്');
      expect(spouseForWife['tharavadu'], 'പൂച്ചേരി');
    });

    test('1.3 Multi-directional Visibility: Nuclear family children merge without duplication', () {
      final husbandTree = {
        'children': [
          {'uid': 'child_1', 'name': 'ആദിത്യൻ', 'gender': 'male'},
          {'uid': 'child_2', 'name': 'അനന്യ', 'gender': 'female'},
        ],
      };

      final wifeDoc = {
        'children': [
          {'uid': 'child_2', 'name': 'അനന്യ', 'gender': 'female'},
          {'uid': 'child_3', 'name': 'അഭിനവ്', 'gender': 'male'},
        ],
      };

      final mergedChildren = FamilyTreeController.resolveChildrenList(
        husbandTree,
        {},
        linkedSpouse: wifeDoc,
      );

      expect(mergedChildren.length, 3);
      final childNames = mergedChildren.map((c) => c['name']).toList();
      expect(childNames, containsAll(['ആദിത്യൻ', 'അനന്യ', 'അഭിനവ്']));
    });

    test('1.4 Multi-directional Visibility: Child account auto-resolves siblings from parents children list', () {
      final childUser = {
        'uid': 'child_1',
        'name': 'ആദിത്യൻ',
        'gender': 'male',
      };

      final fatherDoc = {
        'children': [
          {'uid': 'child_1', 'name': 'ആദിത്യൻ', 'gender': 'male'},
          {'uid': 'child_2', 'name': 'അനന്യ', 'gender': 'female'},
          {'uid': 'child_3', 'name': 'അഭിനവ്', 'gender': 'male'},
        ],
      };

      final siblings = FamilyTreeController.resolveSiblingsList(
        {},
        childUser,
        linkedFather: fatherDoc,
      );

      // Child 1 should see Child 2 and Child 3, but not themselves as a sibling
      expect(siblings.length, 2);
      final siblingNames = siblings.map((s) => s['name']).toList();
      expect(siblingNames, containsAll(['അനന്യ', 'അഭിനവ്']));
      expect(siblingNames, isNot(contains('ആദിത്യൻ')));
    });

    testWidgets('2.1 UI Fix: FamilyTreeNodeCard renders real Father & Mother names and never shows N/A', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FamilyTreeNodeCard(
                  userId: 'user_child',
                  roleKey: 'father',
                  roleLabel: 'അച്ഛൻ',
                  memberData: {
                    'name': 'ശങ്കരൻ',
                    'role': 'അച്ഛൻ',
                  },
                  selfData: {
                    'father_name': 'ശങ്കരൻ',
                  },
                  isSelf: false,
                ),
                FamilyTreeNodeCard(
                  userId: 'user_child',
                  roleKey: 'mother',
                  roleLabel: 'അമ്മ',
                  memberData: {
                    'name': 'കല്യാണി',
                    'role': 'അമ്മ',
                  },
                  selfData: {
                    'mother_name': 'കല്യാണി',
                  },
                  isSelf: false,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('അച്ഛൻ: ശങ്കരൻ'), findsOneWidget);
      expect(find.text('അമ്മ: കല്യാണി'), findsOneWidget);
      expect(find.textContaining('N/A'), findsNothing);
    });

    testWidgets('2.2 UI Fix: FamilyTreeNodeCard defaults to role label rather than N/A when no real name is entered', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FamilyTreeNodeCard(
                  userId: 'user_child_unknown',
                  roleKey: 'father',
                  roleLabel: 'അച്ഛൻ',
                  memberData: {
                    'name': 'അച്ഛൻ',
                    'role': 'അച്ഛൻ',
                  },
                  selfData: {},
                  isSelf: false,
                ),
                FamilyTreeNodeCard(
                  userId: 'user_child_unknown',
                  roleKey: 'mother',
                  roleLabel: 'അമ്മ',
                  memberData: {
                    'name': 'അമ്മ',
                    'role': 'അമ്മ',
                  },
                  selfData: {},
                  isSelf: false,
                ),
              ],
            ),
          ),
        ),
      );

      // Should show role title cleanly, never "N/A" or "അച്ഛൻ: N/A"
      expect(find.text('അച്ഛൻ'), findsWidgets);
      expect(find.text('അമ്മ (സ്വന്തം അമ്മ)'), findsWidgets);
      expect(find.textContaining('N/A'), findsNothing);
    });
  });
}

