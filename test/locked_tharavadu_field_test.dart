import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/features/dashboard/widgets/edit_profile/personal_details_section.dart';
import 'package:kurichiyar_matrimony/features/family_tree/widgets/edit_member_bottom_sheet.dart';

void main() {
  group('Locked Tharavadu Field Tests', () {
    late UserProfile testUser;
    late TextEditingController nameCtrl;
    late TextEditingController dobCtrl;
    late TextEditingController ageCtrl;
    late TextEditingController emailCtrl;
    late TextEditingController bioCtrl;
    late TextEditingController locationCtrl;
    late TextEditingController educationCtrl;
    late TextEditingController occupationCtrl;
    late TextEditingController phoneCtrl;
    late TextEditingController publicDisplayNumberCtrl;

    setUp(() {
      testUser = UserProfile(
        id: 'user_tharavadu_1',
        name: 'Rineesh Kurichiyar',
        email: 'rineesh@example.com',
        age: 28,
        photoUrl: '',
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        fatherTharavadu: 'കണിയാമ്പറ്റ',
        motherTharavadu: 'പുച്ചേരി ചായമിൽ',
        accountStatus: AccountStatus.approved,
      );

      nameCtrl = TextEditingController(text: testUser.name);
      dobCtrl = TextEditingController(text: '1998-05-15');
      ageCtrl = TextEditingController(text: '28');
      emailCtrl = TextEditingController(text: testUser.email);
      bioCtrl = TextEditingController();
      locationCtrl = TextEditingController();
      educationCtrl = TextEditingController();
      occupationCtrl = TextEditingController();
      phoneCtrl = TextEditingController();
      publicDisplayNumberCtrl = TextEditingController();
    });

    testWidgets('PersonalDetailsSection displays locked Tharavadu and Admin Request option', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonalDetailsSection(
                user: testUser,
                nameController: nameCtrl,
                dobController: dobCtrl,
                ageController: ageCtrl,
                selectedGender: Gender.male,
                selectedFatherClanId: null,
                selectedMotherClanId: null,
                uniqueClans: const [],
                onRefresh: () {},
                emailController: emailCtrl,
                bioController: bioCtrl,
                locationController: locationCtrl,
                educationController: educationCtrl,
                occupationController: occupationCtrl,
                phoneController: phoneCtrl,
                publicDisplayNumberController: publicDisplayNumberCtrl,
                fatherNameController: TextEditingController(),
                motherNameController: TextEditingController(),
                houseNameController: TextEditingController(),
              ),
            ),
          ),
        ),
      );

      // Verify locked Tharavadu / Clan label is displayed
      expect(find.text('Tharavadu / Clan (തറവാട് / കുലം - Locked)'), findsOneWidget);
      expect(find.text('പുച്ചേരി ചായമിൽ'), findsNWidgets(2)); // Primary and Mother's

      // Verify the locked Tharavadu notice is displayed
      expect(
        find.text('തറവാട് മാറ്റം വരുത്തണമെങ്കിൽ അഡ്മിൻ അപ്രൂവൽ (Admin Approval) ആവശ്യമാണ്.'),
        findsOneWidget,
      );

      // Verify the Request Change to Admin button underneath Tharavadu is displayed
      expect(find.text('അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക'), findsOneWidget);
    });

    testWidgets('Family Tree showEditMemberBottomSheet displays locked Tharavadu for non-custodian', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  showEditMemberBottomSheet(
                    ctx,
                    'user_123',
                    {
                      'name': 'മാധവൻ കുറിച്യർ',
                      'tharavadu': 'നെല്ലിയമ്പം',
                      'gender': 'male',
                      'isSelf': true,
                    },
                    isCustodian: false,
                    onSaved: (updated, role, isCust, isWife) {},
                  );
                },
                child: const Text('Open Sheet'),
              ),
            ),
          ),
        ),
      );

      // Tap to open sheet
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      // Verify locked Tharavadu widget with read-only value
      expect(find.text('തറവാട് (Tharavadu / Clan)'), findsOneWidget);
      expect(find.text('നെല്ലിയമ്പം'), findsOneWidget);

      // Verify admin approval notice underneath Tharavadu
      expect(
        find.text('ഇതിൽ മാറ്റം വരുത്തണമെങ്കിൽ അഡ്മിൻ അപ്രൂവൽ (Admin Approval) ആവശ്യമാണ്.'),
        findsWidgets, // Both Tharavadu and Gender have this notice
      );

      // Verify "Request Change to Admin" (അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക) button
      expect(find.text('അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക'), findsOneWidget);

      // Tap the Request Change to Admin button to verify dialog opens
      await tester.tap(find.text('അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക'));
      await tester.pumpAndSettle();

      // Verify dialog is displayed
      expect(find.text('തറവാടിൽ മാറ്റം വരുത്തുക'), findsOneWidget);
      expect(find.text('നിലവിലെ തറവാട്: നെല്ലിയമ്പം'), findsOneWidget);
      expect(find.text('പുതിയ തറവാടിന്റെ പേര് നൽകുക:'), findsOneWidget);
    });
  });
}
