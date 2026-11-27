import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/edit_member_bottom_sheet.dart';

void main() {
  group('Family Tree Member Form - Parent vs Sibling Ranking Tests', () {
    testWidgets('Editing Father hides Elder/Younger rank and displays parent kinship card', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_test_1',
                    {
                      'name': 'ശങ്കരൻ കുറിച്യർ',
                      'tharavadu': 'നെല്ലിയമ്പം',
                      'gender': 'male',
                      'birth_year': '1960',
                    },
                    roleKey: 'father',
                    roleLabel: 'അച്ഛൻ',
                    isCustodian: false,
                    isWifePerspective: false,
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Edit Father'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Father'));
      await tester.pumpAndSettle();

      // Sibling rank section should NOT be shown
      expect(find.text('സഹോദര ക്രമം / പ്രായ പദവി (Elder / Younger Rank):'), findsNothing);
      expect(find.text('മൂത്തയാൾ (Elder)'), findsNothing);
      expect(find.text('ഇളയയാൾ (Younger)'), findsNothing);

      // Parent badge should be displayed
      expect(find.text('ബന്ധുത്വ പദവി: അച്ഛൻ'), findsOneWidget);
      expect(find.text('മാതാപിതാക്കൾക്ക് സഹോദര ക്രമം (മൂത്തയാൾ / ഇളയയാൾ) ബാധകമല്ല.'), findsOneWidget);
    });

    testWidgets('Editing Mother hides Elder/Younger rank and displays parent kinship card', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_test_1',
                    {
                      'name': 'ദേവകി കുറിച്യർ',
                      'tharavadu': 'പുച്ചേരി ചായമിൽ',
                      'gender': 'female',
                      'birth_year': '1965',
                    },
                    roleKey: 'mother',
                    roleLabel: 'അമ്മ (സ്വന്തം അമ്മ)',
                    isCustodian: false,
                    isWifePerspective: false,
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Edit Mother'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Mother'));
      await tester.pumpAndSettle();

      // Sibling rank section should NOT be shown
      expect(find.text('സഹോദര ക്രമം / പ്രായ പദവി (Elder / Younger Rank):'), findsNothing);
      expect(find.text('മൂത്തയാൾ (Elder)'), findsNothing);
      expect(find.text('ഇളയയാൾ (Younger)'), findsNothing);

      // Parent badge should be displayed
      expect(find.text('ബന്ധുത്വ പദവി: അമ്മ'), findsOneWidget);
      expect(find.text('മാതാപിതാക്കൾക്ക് സഹോദര ക്രമം (മൂത്തയാൾ / ഇളയയാൾ) ബാധകമല്ല.'), findsOneWidget);
    });

    testWidgets('Editing Sibling strictly displays Elder/Younger rank fields', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_test_1',
                    {
                      'name': 'രതീഷ് കുറിച്യർ',
                      'tharavadu': 'നെല്ലിയമ്പം',
                      'gender': 'male',
                      'birth_year': '1995',
                    },
                    roleKey: 'sibling',
                    roleLabel: 'സഹോദരൻ',
                    isCustodian: false,
                    isWifePerspective: false,
                    selfData: const {'birth_year': '1992', 'gender': 'male'},
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Edit Sibling'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Sibling'));
      await tester.pumpAndSettle();

      // Sibling rank section SHOULD be shown
      expect(find.text('സഹോദര ക്രമം / പ്രായ പദവി (Elder / Younger Rank):'), findsOneWidget);
      expect(find.text('മൂത്തയാൾ (Elder)'), findsOneWidget);
      expect(find.text('ഇളയയാൾ (Younger)'), findsOneWidget);
      expect(find.text('പ്രായം വഴി സ്വയം നിർണ്ണയിക്കുക (Auto)'), findsOneWidget);
    });

    testWidgets('Custodian mode for deceased Father hides ancestral title dropdown and sibling selector', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_test_1',
                    {
                      'name': 'പരേതനായ അച്ഛൻ',
                      'tharavadu': 'നെല്ലിയമ്പം',
                      'gender': 'male',
                      'is_deceased': true,
                    },
                    roleKey: 'father',
                    roleLabel: 'അച്ഛൻ',
                    isCustodian: true,
                    isWifePerspective: false,
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Edit Deceased Father'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Deceased Father'));
      await tester.pumpAndSettle();

      // Deceased Father badge should appear
      expect(find.text('പരേതനായ പിതാവ് (Deceased Father)'), findsOneWidget);
      expect(find.text('മാതാപിതാക്കൾക്ക് സഹോദര ക്രമമോ പൂർവ്വിക പദവികളോ ബാധകമല്ല.'), findsOneWidget);

      // Ancestral title dropdown and sibling selector should NOT appear for father
      expect(find.text('പൂർവ്വിക ബന്ധുത്വ പദവി (Ancestral Kinship Title):'), findsNothing);
      expect(find.text('സഹോദര ക്രമം / പദവി (Older / Younger Selector):'), findsNothing);
    });

    testWidgets('Custodian mode for Ancestor shows ancestral title dropdown and rank selector', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_test_1',
                    {
                      'name': 'മൂത്ത കാരണവർ',
                      'tharavadu': 'നെല്ലിയമ്പം',
                      'gender': 'male',
                      'is_deceased': true,
                    },
                    roleKey: 'ancestor_1',
                    roleLabel: 'മുത്തശ്ശൻ / കാരണവർ',
                    isCustodian: true,
                    isWifePerspective: false,
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Edit Ancestor'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Ancestor'));
      await tester.pumpAndSettle();

      // Ancestral title and older/younger selector SHOULD appear for ancestors
      expect(find.text('പൂർവ്വിക ബന്ധുത്വ പദവി (Ancestral Kinship Title):'), findsOneWidget);
      expect(find.text('സഹോദര ക്രമം / പദവി (Older / Younger Selector):'), findsOneWidget);
      expect(find.text('മൂത്തയാൾ (Elder)'), findsOneWidget);
      expect(find.text('ഇളയയാൾ (Younger)'), findsOneWidget);
    });
  });
}
