import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';
import 'package:kurichiyar_matrimony/features/family_tree/controllers/family_tree_controller.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/family_tree_node_card.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/family_tree_content.dart';
import 'package:kurichiyar_matrimony/features/family_tree/realtime_family_tree_screen.dart';

void main() {
  group('QR Scan Full Family Tree Access & Relational Addressing Tests', () {
    final maleVisitor = PersonModel(
      id: 'visitor_male_01',
      name: 'മധുസൂദനൻ',
      gender: 'male',
      tharavadu: 'നെല്ലിയമ്പം', // Maternal clan
      fatherTharavadu: 'എടത്തറ', // Paternal clan
      age: 28,
    );

    final femaleVisitor = PersonModel(
      id: 'visitor_fem_01',
      name: 'ബിന്ദു',
      gender: 'female',
      tharavadu: 'നെല്ലിയമ്പം',
      fatherTharavadu: 'എടത്തറ',
      age: 26,
    );

    test('1.1 Customary Relational Addressing: Mother Node resolves correct term for visitor', () {
      // (a) Mother has same maternal clan as visitor -> വല്യമ്മ (elder) / കുഞ്ഞമ്മ (younger)
      final sameMaternalOlder = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'mother',
        targetGender: 'female',
        targetTharavadu: 'നെല്ലിയമ്പം',
        targetAge: 55,
        visitorAge: 28,
      );
      expect(sameMaternalOlder, 'വല്യമ്മ');

      final sameMaternalYounger = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'mother',
        targetGender: 'female',
        targetTharavadu: 'നെല്ലിയമ്പം',
        targetAge: 25,
        visitorAge: 28,
      );
      expect(sameMaternalYounger, 'കുഞ്ഞമ്മ');

      // (b) Mother is in visitor's father's clan -> അമ്മായി
      final paternalClanMother = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'mother',
        targetGender: 'female',
        targetTharavadu: 'എടത്തറ',
      );
      expect(paternalClanMother, 'അമ്മായി');

      // (c) Mother is in an allied/bandhu clan -> അമ്മായി
      final alliedClanMother = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'mother',
        targetGender: 'female',
        targetTharavadu: 'പൂച്ചേരി',
      );
      expect(alliedClanMother, 'അമ്മായി');
    });

    test('1.2 Customary Relational Addressing: Father Node resolves correct term for visitor', () {
      // (a) Father has visitor's maternal clan (Mother's brother/elder) -> മാമൻ
      final maternalClanFather = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'father',
        targetGender: 'male',
        targetTharavadu: 'നെല്ലിയമ്പം',
      );
      expect(maternalClanFather, 'മാമൻ');

      // (b) Father has visitor's father's clan -> മൂത്തച്ഛൻ (elder) / പാപ്പൻ (younger)
      final paternalClanFatherOlder = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'father',
        targetGender: 'male',
        targetTharavadu: 'എടത്തറ',
        targetAge: 60,
        visitorAge: 28,
      );
      expect(paternalClanFatherOlder, 'മൂത്തച്ഛൻ');

      final paternalClanFatherYounger = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'father',
        targetGender: 'male',
        targetTharavadu: 'എടത്തറ',
        targetAge: 27,
        visitorAge: 28,
      );
      expect(paternalClanFatherYounger, 'പാപ്പൻ');

      // (c) Father is in allied/bandhu clan -> മാമൻ
      final alliedClanFather = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'father',
        targetGender: 'male',
        targetTharavadu: 'പാലോടൻ',
      );
      expect(alliedClanFather, 'മാമൻ');
    });

    test('1.3 Customary Relational Addressing: Scanned Member & Siblings in bandhu clan', () {
      // Male visitor viewing female member in bandhu clan -> മുറപ്പെണ്ണ് (younger) / ഏടത്തി (older)
      final maleViewsFemaleYounger = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'self',
        targetGender: 'female',
        targetTharavadu: 'പൂച്ചേരി',
        targetAge: 24,
        visitorAge: 28,
      );
      expect(maleViewsFemaleYounger, 'മുറപ്പെണ്ണ്');

      final maleViewsFemaleOlder = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'self',
        targetGender: 'female',
        targetTharavadu: 'പൂച്ചേരി',
        targetAge: 32,
        visitorAge: 28,
      );
      expect(maleViewsFemaleOlder, 'ഏടത്തി');

      // Male visitor viewing male member in bandhu clan -> അളിയൻ
      final maleViewsMale = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: maleVisitor,
        targetRole: 'self',
        targetGender: 'male',
        targetTharavadu: 'പൂച്ചേരി',
      );
      expect(maleViewsMale, 'അളിയൻ');

      // Female visitor viewing female member in bandhu clan -> നാത്തൂൻ
      final femaleViewsFemale = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: femaleVisitor,
        targetRole: 'self',
        targetGender: 'female',
        targetTharavadu: 'പൂച്ചേരി',
      );
      expect(femaleViewsFemale, 'നാത്തൂൻ');

      // Female visitor viewing male member in bandhu clan -> മുറിച്ചെറുക്കൻ (younger) / ചേട്ടൻ (older)
      final femaleViewsMaleYounger = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: femaleVisitor,
        targetRole: 'self',
        targetGender: 'male',
        targetTharavadu: 'പൂച്ചേരി',
        targetAge: 22,
        visitorAge: 26,
      );
      expect(femaleViewsMaleYounger, 'മുറിച്ചെറുക്കൻ');

      final femaleViewsMaleOlder = FamilyTreeController.resolveVisitorCallingTerm(
        visitor: femaleVisitor,
        targetRole: 'self',
        targetGender: 'male',
        targetTharavadu: 'പൂച്ചേരി',
        targetAge: 30,
        visitorAge: 26,
      );
      expect(femaleViewsMaleOlder, 'ചേട്ടൻ');
    });

    testWidgets('2.1 UI Test: FamilyTreeNodeCard renders Father & Mother nodes with names, Tharavadu, and വിളിപ്പേര്', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  FamilyTreeNodeCard(
                    userId: 'scanned_user_123',
                    roleKey: 'father',
                    roleLabel: 'അച്ഛൻ',
                    memberData: {
                      'name': 'ശങ്കരൻ',
                      'tharavadu': 'പാലോടൻ',
                    },
                    selfData: {
                      'father_name': 'ശങ്കരൻ',
                      'father_tharavadu': 'പാലോടൻ',
                    },
                    isSelf: false,
                    isExternalViewer: true,
                    customCallingTitle: 'മാമൻ',
                  ),
                  FamilyTreeNodeCard(
                    userId: 'scanned_user_123',
                    roleKey: 'mother',
                    roleLabel: 'അമ്മ (സ്വന്തം അമ്മ)',
                    memberData: {
                      'name': 'കല്യാണി',
                      'tharavadu': 'പൂച്ചേരി',
                    },
                    selfData: {
                      'mother_name': 'കല്യാണി',
                      'mother_tharavadu': 'പൂച്ചേരി',
                    },
                    isSelf: false,
                    isExternalViewer: true,
                    customCallingTitle: 'അമ്മായി',
                  ),
                  FamilyTreeNodeCard(
                    userId: 'scanned_user_123',
                    roleKey: 'self',
                    roleLabel: 'പ്രൊഫൈൽ ഉടമ',
                    memberData: {
                      'name': 'മാധവി',
                      'tharavadu': 'പൂച്ചേരി',
                      'gender': 'female',
                    },
                    selfData: {
                      'name': 'മാധവി',
                      'tharavadu': 'പൂച്ചേരി',
                    },
                    isSelf: false,
                    isExternalViewer: true,
                    customCallingTitle: 'മുറപ്പെണ്ണ്',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Father Details
      expect(find.text('അച്ഛൻ: ശങ്കരൻ'), findsOneWidget);
      expect(find.text('പാലോടൻ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മാമൻ'), findsOneWidget);

      // 2. Mother Details
      expect(find.text('അമ്മ: കല്യാണി'), findsOneWidget);
      expect(find.text('പൂച്ചേരി'), findsNWidgets(2)); // Mother and Scanned Person
      expect(find.text('വിളിപ്പേര്: അമ്മായി'), findsOneWidget);

      // 3. Scanned Person (Self Node viewed by visitor)
      expect(find.text('മാധവി'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മുറപ്പെണ്ണ്'), findsOneWidget);
      expect(find.text('ഞാൻ'), findsNothing); // Never shows "ഞാൻ" to an external viewer!

      // 4. Secure: No N/A and No edit buttons for external visitor
      expect(find.textContaining('N/A'), findsNothing);
      expect(find.byIcon(Icons.edit), findsNothing);
    });

    testWidgets('2.2 Full FamilyTreeContent renders nuclear family with customary addressing terms for external viewer', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FamilyTreeContent(
                uid: 'scanned_user_123',
                viewingUser: maleVisitor,
                selfData: const {
                  'id': 'scanned_user_123',
                  'name': 'മാധവി',
                  'gender': 'female',
                  'tharavadu': 'പൂച്ചേരി',
                  'father_tharavadu': 'പാലോടൻ',
                  'mother_tharavadu': 'പൂച്ചേരി',
                },
                fatherData: const {
                  'name': 'ശങ്കരൻ',
                  'fullName': 'ശങ്കരൻ',
                  'father_name': 'ശങ്കരൻ',
                  'tharavadu': 'പാലോടൻ',
                  'role': 'അച്ഛൻ',
                },
                motherData: const {
                  'name': 'കല്യാണി',
                  'fullName': 'കല്യാണി',
                  'mother_name': 'കല്യാണി',
                  'tharavadu': 'പൂച്ചേരി',
                  'role': 'അമ്മ',
                },
                spouseData: const {},
                childrenList: const [],
                siblingsList: const [
                  {
                    'id': 'sib_1',
                    'name': 'രാജേഷ്',
                    'gender': 'male',
                    'tharavadu': 'പൂച്ചേരി',
                    'role': 'ആങ്ങള',
                  }
                ],
                isViewingRelativeUnit: false,
                branchNavigationStack: const [],
                viewPerspective: 'auto',
                onPerspectiveChanged: (_) {},
                onOpenEditSheet: (context, userId, memberData, {
                  required roleKey,
                  required roleLabel,
                  required isWifePerspective,
                  required isCustodian,
                  required connectedSiblings,
                }) {},
                onNavigateToBranch: (context, personData, {depth = 1, relationshipTitle}) {},
                onPopBranchNavigation: () {},
                onJumpToBranchLevel: (_) {},
                onAddSibling: (_) {},
                onAddChild: (_) {},
              ),
            ),
          ),
        ),
      );

      // Verify Father details & addressing term
      expect(find.text('അച്ഛൻ: ശങ്കരൻ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മാമൻ'), findsOneWidget);

      // Verify Mother details & addressing term
      expect(find.text('അമ്മ: കല്യാണി'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: അമ്മായി'), findsOneWidget);

      // Verify Profile Owner (മാധവി) & addressing term for male visitor (മുറപ്പെണ്ണ്)
      expect(find.text('മാധവി'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മുറപ്പെണ്ണ്'), findsOneWidget);

      // Verify Sibling (രാജേഷ്) & addressing term for male visitor (അളിയൻ)
      expect(find.text('രാജേഷ്'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: അളിയൻ'), findsOneWidget);

      // Verify headline & secure view
      expect(find.text('പ്രൊഫൈൽ ഉടമ'), findsOneWidget);
      expect(find.textContaining('N/A'), findsNothing);
      expect(find.byIcon(Icons.edit), findsNothing);
    });

    testWidgets('2.3 RealtimeFamilyTreeScreen initializes overrides from targetPerson so parents render without N/A', (tester) async {
      final scannedTarget = PersonModel(
        id: 'target_qr_456',
        name: 'മാധവി',
        gender: 'female',
        tharavadu: 'പൂച്ചേരി',
        fatherTharavadu: 'പാലോടൻ',
        extraData: {
          'father_name': 'ശങ്കരൻ',
          'mother_name': 'കല്യാണി',
          'father_tharavadu': 'പാലോടൻ',
          'mother_tharavadu': 'പൂച്ചേരി',
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RealtimeFamilyTreeScreen(
            currentUserId: scannedTarget.id,
            targetPerson: scannedTarget,
            viewingUser: maleVisitor,
            showAppBar: false,
          ),
        ),
      );

      // Pump to settle timers/animations
      await tester.pump(const Duration(milliseconds: 300));

      // Check that Father and Mother nodes render with names and Tharavadu
      expect(find.text('അച്ഛൻ: ശങ്കരൻ'), findsOneWidget);
      expect(find.text('അമ്മ: കല്യാണി'), findsOneWidget);
      expect(find.text('പാലോടൻ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മാമൻ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: അമ്മായി'), findsOneWidget);
      expect(find.textContaining('N/A'), findsNothing);
    });

    testWidgets('2.4 Kinship badge on Profile Owner card aligns cleanly without overlapping container border or avatar', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: FamilyTreeNodeCard(
                userId: 'owner_user_789',
                roleKey: 'self',
                roleLabel: 'പ്രൊഫൈൽ ഉടമ',
                memberData: {
                  'name': 'രാജേഷ്',
                  'tharavadu': 'പലോടൻ',
                  'gender': 'male',
                },
                selfData: {
                  'name': 'രാജേഷ്',
                  'tharavadu': 'പലോടൻ',
                },
                isSelf: false,
                isExternalViewer: true,
                customCallingTitle: 'മുറിച്ചെറുക്കൻ',
              ),
            ),
          ),
        ),
      );

      // Verify that the badge 'മുറിച്ചെറുക്കൻ' is present
      final badgeFinder = find.text('മുറിച്ചെറുക്കൻ');
      expect(badgeFinder, findsOneWidget);

      // Verify layout positions:
      final cardRect = tester.getRect(find.byType(FamilyTreeNodeCard));
      final badgeRect = tester.getRect(badgeFinder);
      final avatarFinder = find.byType(ClipOval);
      expect(avatarFinder, findsOneWidget);
      final avatarRect = tester.getRect(avatarFinder);

      // 1. Badge does not overlap top border of the card (has positive headroom)
      expect(badgeRect.top, greaterThan(cardRect.top + 10));

      // 2. Badge does not overlap the avatar (badge bottom is strictly above avatar top)
      expect(badgeRect.bottom, lessThan(avatarRect.top));

      // 3. Badge width is properly constrained within the card boundaries
      expect(badgeRect.width, lessThanOrEqualTo(125.0));

      // 4. Role and name are displayed cleanly
      expect(find.text('രാജേഷ്'), findsOneWidget);
      expect(find.text('പ്രൊഫൈൽ ഉടമ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മുറിച്ചെറുക്കൻ'), findsOneWidget);
    });
  });
}

