import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/widgets/family_tree_view.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';

void main() {
  group('Conditional Spouse & Children in Family Tree & Profile Tests', () {
    test('UserFamilyDetails and UserProfile spouseName resolution', () {
      final familyWithSpouse = UserFamilyDetails.fromMap({
        'spouse_name': 'ശാരദ',
        'has_children': true,
        'children_count': 2,
      });
      expect(familyWithSpouse.spouseName, 'ശാരദ');
      expect(familyWithSpouse.hasChildren, isTrue);
      expect(familyWithSpouse.childrenCount, 2);

      final familyWithoutSpouse = UserFamilyDetails.fromMap({
        'spouse_name': null,
      });
      expect(familyWithoutSpouse.spouseName, isNull);

      final profileWithSpouse = UserProfile(
        id: 'test_1',
        email: 'test@example.com',
        name: 'രാഘവൻ',
        age: 35,
        photoUrl: '',
        additionalPhotos: const [],
        gender: Gender.male,
        maritalStatus: MaritalStatus.remarriage2nd,
        subscriptionTier: SubscriptionTier.free,
        viewedProfileIds: const [],
        favoriteProfileIds: const [],
        agreedMutualMatches: const [],
        mutedUserIds: const [],
        visitors: const [],
        lifestyleAnswers: const {},
        hobbies: const [],
        isElder: false,
        elderVouchesCount: 0,
        memberVouchesCount: 0,
        trustBadge: '',
        profileViewsUsed: 0,
        viewQuota: 10,
        educationCareer: const UserEducationCareer(),
        familyDetails: familyWithSpouse,
        lineageDetails: const UserLineageDetails(),
        accountStatusDetails: const UserAccountStatus(),
      );

      expect(profileWithSpouse.spouseName, 'ശാരദ');
      expect(profileWithSpouse.hasChildren, isTrue);

      final profileWithoutSpouse = UserProfile(
        id: 'test_2',
        email: 'test2@example.com',
        name: 'വിനോദ്',
        age: 26,
        photoUrl: '',
        additionalPhotos: const [],
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        subscriptionTier: SubscriptionTier.free,
        viewedProfileIds: const [],
        favoriteProfileIds: const [],
        agreedMutualMatches: const [],
        mutedUserIds: const [],
        visitors: const [],
        lifestyleAnswers: const {},
        hobbies: const [],
        isElder: false,
        elderVouchesCount: 0,
        memberVouchesCount: 0,
        trustBadge: '',
        profileViewsUsed: 0,
        viewQuota: 10,
        educationCareer: const UserEducationCareer(),
        familyDetails: familyWithoutSpouse,
        lineageDetails: const UserLineageDetails(),
        accountStatusDetails: const UserAccountStatus(),
      );

      expect(profileWithoutSpouse.spouseName, isNull);
    });

    testWidgets('FamilyTreeView hides spouse card when spouse is null / absent', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FamilyTreeView(
              fatherName: 'ഗോപാലൻ',
              motherName: 'ലക്ഷ്മി',
              myName: 'മനോജ്',
              spouseName: null, // No spouse
            ),
          ),
        ),
      );

      // Verify header says 'ഞാൻ (Self)' and NOT 'ദമ്പതികൾ'
      expect(find.text('ഞാൻ (Self)'), findsOneWidget);
      expect(find.text('ദമ്പതികൾ (Self & Spouse)'), findsNothing);

      // Verify 'മനോജ്' is rendered
      expect(find.text('മനോജ്'), findsOneWidget);

      // Verify no placeholder spouse card is rendered
      expect(find.text('പങ്കാളി'), findsNothing);
    });

    testWidgets('FamilyTreeView renders spouse card when valid spouseName is provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FamilyTreeView(
              fatherName: 'ഗോപാലൻ',
              motherName: 'ലക്ഷ്മി',
              myName: 'മനോജ്',
              spouseName: 'മാധവി', // Valid spouse
              spouseTharavadu: 'തെറ്റമല',
            ),
          ),
        ),
      );

      // Verify header says 'ദമ്പതികൾ (Self & Spouse)'
      expect(find.text('ദമ്പതികൾ (Self & Spouse)'), findsOneWidget);

      // Verify both self and spouse cards are rendered
      expect(find.text('മനോജ്'), findsOneWidget);
      expect(find.text('മാധവി'), findsOneWidget);
      expect(find.text('തെറ്റമല'), findsOneWidget);
    });

    testWidgets('FamilyTreeView.fromModels hides spouse when spouse is null or empty', (tester) async {
      final self = PersonModel(
        id: '1',
        name: 'രാജേഷ്',
        tharavadu: 'കാരക്കാട്',
        relationRole: 'ഞാൻ',
        gender: 'male',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FamilyTreeView.fromModels(
              self: self,
              spouse: null, // No spouse
            ),
          ),
        ),
      );

      expect(find.text('ഞാൻ (Self)'), findsOneWidget);
      expect(find.text('ദമ്പതികൾ (Self & Spouse)'), findsNothing);
      expect(find.text('രാജേഷ്'), findsOneWidget);
      expect(find.text('പങ്കാളി'), findsNothing);
    });
  });

  group('Dedicated Age TextFormField Validation Tests', () {
    testWidgets('Age TextFormField validates required input properly', (tester) async {
      final ageController = TextEditingController();
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: TextFormField(
                controller: ageController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'വയസ്സ് (Age)',
                  hintText: 'നിങ്ങളുടെ വയസ്സ് നൽകുക',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'ദയവായി വയസ്സ് നൽകുക';
                  }
                  return null;
                },
              ),
            ),
          ),
        ),
      );

      // Initial validation with empty input should fail with Malayalam error
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('ദയവായി വയസ്സ് നൽകുക'), findsOneWidget);

      // Entering valid age should pass validation
      await tester.enterText(find.byType(TextFormField), '27');
      expect(formKey.currentState!.validate(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('ദയവായി വയസ്സ് നൽകുക'), findsNothing);
      expect(ageController.text, '27');
    });
  });
}

