import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/step2_personal_details.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';

void main() {
  final testClans = [
    const Clan(id: 1, name: 'Clan One', nameMl: 'തറവാട് ഒന്ന്', type: 'bandhu', clanGroup: 'ബന്ധു'),
    const Clan(id: 2, name: 'Clan Two', nameMl: 'തറവാട് രണ്ട്', type: 'pandi', clanGroup: 'പന്തി'),
  ];

  testWidgets('Primary Tharavadu is read-only, non-selectable, and automatically binds to Mother\'s Tharavadu selection', (WidgetTester tester) async {
    final formKey = GlobalKey<FormState>();
    final primaryTharavaduController = TextEditingController();
    final houseNameController = TextEditingController();
    final fatherClanController = TextEditingController();
    final motherClanController = TextEditingController();
    final educationOtherController = TextEditingController();
    final mothersTarawadController = TextEditingController();

    final step2Keys = {
      'primaryTharavadu': GlobalKey<FormFieldState>(),
      'house': GlobalKey<FormFieldState>(),
      'father': GlobalKey<FormFieldState>(),
      'mother': GlobalKey<FormFieldState>(),
      'restrictedList': GlobalKey<FormFieldState<List<Clan>>>(),
    };

    Clan? primaryTharavaduClan;
    Clan? motherClan;
    Clan? fatherClan;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ml'),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Step2PersonalDetails(
                formKey: formKey,
                primaryTharavaduController: primaryTharavaduController,
                primaryTharavaduClan: primaryTharavaduClan,
                onPrimaryTharavaduClanChanged: (v) {
                  setState(() {
                    primaryTharavaduClan = v;
                  });
                },
                houseNameController: houseNameController,
                fatherClanController: fatherClanController,
                motherClanController: motherClanController,
                fatherClan: fatherClan,
                motherClan: motherClan,
                loadingClans: false,
                clans: testClans,
                onRefreshClans: () {},
                onAddTharavadu: () {},
                onFatherClanChanged: (v) {
                  setState(() {
                    fatherClan = v;
                  });
                },
                onMotherClanChanged: (v) {
                  setState(() {
                    motherClan = v;
                    primaryTharavaduClan = v;
                    if (v != null) {
                      primaryTharavaduController.text = v.displayLabel;
                    } else {
                      primaryTharavaduController.text = '';
                    }
                  });
                },
                height: null,
                weight: null,
                bloodGroup: null,
                physicalStatus: null,
                educationLevel: null,
                educationOtherController: educationOtherController,
                onHeightChanged: (_) {},
                onWeightChanged: (_) {},
                onBloodGroupChanged: (_) {},
                onPhysicalStatusChanged: (_) {},
                onEducationLevelChanged: (_) {},
                hasFamilyRestriction: false,
                mothersTarawadController: mothersTarawadController,
                selectedRestrictedFamilies: const [],
                onFamilyRestrictionChanged: (_) {},
                onRestrictedFamiliesChanged: (_) {},
                config: const {'show_education': false},
                buildCard: ({required Widget child}) => Card(child: child),
                step2Keys: step2Keys,
              );
            },
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify Primary Tharavadu field is rendered as a read-only and non-selectable TextField
    final primaryTharavaduFinder = find.byKey(step2Keys['primaryTharavadu']!);
    expect(primaryTharavaduFinder, findsOneWidget);

    final textFieldFinder = find.descendant(
      of: primaryTharavaduFinder,
      matching: find.byType(TextField),
    );
    expect(textFieldFinder, findsOneWidget);

    final textField = tester.widget<TextField>(textFieldFinder);
    expect(textField.readOnly, isTrue);
    expect(textField.enableInteractiveSelection, isFalse);

    // Initial value is empty
    expect(primaryTharavaduController.text, '');

    // 2. Select Mother's Tharavadu from DropdownMenu: first clan
    final motherDropdownFinder = find.byKey(step2Keys['mother']!);
    await tester.tap(motherDropdownFinder);
    await tester.pumpAndSettle();

    final entry1Finder = find.text('തറവാട് ഒന്ന്').last;
    await tester.tap(entry1Finder);
    await tester.pumpAndSettle();

    // Verify Primary Tharavadu field automatically bound to 'തറവാട് ഒന്ന്'
    expect(primaryTharavaduController.text, 'തറവാട് ഒന്ന്');
    expect(primaryTharavaduClan, testClans[0]);

    // 3. Switch Mother's Tharavadu to second clan: 'തറവാട് രണ്ട്'
    await tester.tap(motherDropdownFinder);
    await tester.pumpAndSettle();

    final entry2Finder = find.text('തറവാട് രണ്ട്').last;
    await tester.tap(entry2Finder);
    await tester.pumpAndSettle();

    // Verify Primary Tharavadu field automatically and instantly updated to 'തറവാട് രണ്ട്'
    expect(primaryTharavaduController.text, 'തറവാട് രണ്ട്');
    expect(primaryTharavaduClan, testClans[1]);
  });

  testWidgets('Pre-selected Mother clan populates Primary Tharavadu on build', (WidgetTester tester) async {
    final formKey = GlobalKey<FormState>();
    final primaryTharavaduController = TextEditingController();
    final houseNameController = TextEditingController();
    final fatherClanController = TextEditingController();
    final motherClanController = TextEditingController(text: testClans[0].displayLabel);
    final educationOtherController = TextEditingController();
    final mothersTarawadController = TextEditingController();

    final step2Keys = {
      'primaryTharavadu': GlobalKey<FormFieldState>(),
      'house': GlobalKey<FormFieldState>(),
      'father': GlobalKey<FormFieldState>(),
      'mother': GlobalKey<FormFieldState>(),
      'restrictedList': GlobalKey<FormFieldState<List<Clan>>>(),
    };

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ml'),
        home: Scaffold(
          body: Step2PersonalDetails(
            formKey: formKey,
            primaryTharavaduController: primaryTharavaduController,
            primaryTharavaduClan: testClans[0],
            houseNameController: houseNameController,
            fatherClanController: fatherClanController,
            motherClanController: motherClanController,
            fatherClan: null,
            motherClan: testClans[0],
            loadingClans: false,
            clans: testClans,
            onRefreshClans: () {},
            onAddTharavadu: () {},
            onFatherClanChanged: (_) {},
            onMotherClanChanged: (_) {},
            height: null,
            weight: null,
            bloodGroup: null,
            physicalStatus: null,
            educationLevel: null,
            educationOtherController: educationOtherController,
            onHeightChanged: (_) {},
            onWeightChanged: (_) {},
            onBloodGroupChanged: (_) {},
            onPhysicalStatusChanged: (_) {},
            onEducationLevelChanged: (_) {},
            hasFamilyRestriction: false,
            mothersTarawadController: mothersTarawadController,
            selectedRestrictedFamilies: const [],
            onFamilyRestrictionChanged: (_) {},
            onRestrictedFamiliesChanged: (_) {},
            config: const {'show_education': false},
            buildCard: ({required Widget child}) => Card(child: child),
            step2Keys: step2Keys,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Primary Tharavadu is automatically set from the pre-selected motherClan
    expect(primaryTharavaduController.text, 'തറവാട് ഒന്ന്');
  });
}
