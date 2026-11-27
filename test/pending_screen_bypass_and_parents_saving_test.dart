import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/features/family_tree/services/family_user_data_mapper.dart';
import 'package:kurichiyar_matrimony/features/family_tree/services/family_matrimony_prefill_service.dart';
import 'package:kurichiyar_matrimony/features/family_tree/controllers/family_tree_controller.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/widgets/permission_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Critical Fix 2: Father and Mother Name Mapping and Extraction Tests', () {
    test('FamilyUserDataMapper extracts father and mother names correctly from String fields', () {
      final nameCtrl = TextEditingController();
      final nickCtrl = TextEditingController();
      final emailCtrl = TextEditingController();
      final phoneCtrl = TextEditingController();
      final houseCtrl = TextEditingController();
      final fatherCtrl = TextEditingController();
      final motherCtrl = TextEditingController();
      final wifeNameCtrl = TextEditingController();
      final wifePhoneCtrl = TextEditingController();

      bool fatherDeceased = false;
      bool motherDeceased = false;

      final testData = <String, dynamic>{
        'full_name': 'അനൂപ്',
        'father_name': 'ശങ്കരൻ',
        'father_is_deceased': true,
        'mother_name': 'ജാനകി',
        'mother_is_deceased': false,
      };

      FamilyUserDataMapper.applyUserDataToControllers(
        data: testData,
        nameController: nameCtrl,
        nicknameController: nickCtrl,
        emailController: emailCtrl,
        phoneController: phoneCtrl,
        houseController: houseCtrl,
        fatherNameController: fatherCtrl,
        motherNameController: motherCtrl,
        wifeNameController: wifeNameCtrl,
        wifePhoneController: wifePhoneCtrl,
        callbacks: FamilyPrefillCallbacks(
          onFatherDeceasedChanged: (v) => fatherDeceased = v,
          onMotherDeceasedChanged: (v) => motherDeceased = v,
        ),
      );

      expect(fatherCtrl.text, 'ശങ്കരൻ');
      expect(motherCtrl.text, 'ജാനകി');
      expect(fatherDeceased, isTrue);
      expect(motherDeceased, isFalse);
    });

    test('FamilyUserDataMapper extracts father and mother names correctly when passed as Map without corruption', () {
      final nameCtrl = TextEditingController();
      final nickCtrl = TextEditingController();
      final emailCtrl = TextEditingController();
      final phoneCtrl = TextEditingController();
      final houseCtrl = TextEditingController();
      final fatherCtrl = TextEditingController();
      final motherCtrl = TextEditingController();
      final wifeNameCtrl = TextEditingController();
      final wifePhoneCtrl = TextEditingController();

      bool fatherDeceased = false;
      bool motherDeceased = false;

      // When father and mother are structured maps
      final testData = <String, dynamic>{
        'full_name': 'അനൂപ്',
        'father': {
          'name': 'ബാലകൃഷ്ണൻ',
          'tharavadu': 'പാലക്കൽ',
          'is_deceased': false,
        },
        'mother': {
          'full_name': 'ദേവകി',
          'tharavadu': 'എടച്ചേന',
          'is_deceased': true,
        },
      };

      FamilyUserDataMapper.applyUserDataToControllers(
        data: testData,
        nameController: nameCtrl,
        nicknameController: nickCtrl,
        emailController: emailCtrl,
        phoneController: phoneCtrl,
        houseController: houseCtrl,
        fatherNameController: fatherCtrl,
        motherNameController: motherCtrl,
        wifeNameController: wifeNameCtrl,
        wifePhoneController: wifePhoneCtrl,
        callbacks: FamilyPrefillCallbacks(
          onFatherDeceasedChanged: (v) => fatherDeceased = v,
          onMotherDeceasedChanged: (v) => motherDeceased = v,
        ),
      );

      // Verify that the Map was NOT stringified into "{name: ബാലകൃഷ്ണൻ...}"
      expect(fatherCtrl.text, 'ബാലകൃഷ്ണൻ');
      expect(motherCtrl.text, 'ദേവകി');
      expect(fatherDeceased, isFalse);
      expect(motherDeceased, isTrue);
    });

    test('FamilyTreeController resolves father and mother names with camelCase and snake_case variants', () {
      final tree = <String, dynamic>{};
      final user = <String, dynamic>{
        'fatherName': 'മാധവൻ',
        'motherName': 'ലക്ഷ്മി',
      };

      final fatherData = FamilyTreeController.resolveFatherData(tree, user);
      final motherData = FamilyTreeController.resolveMotherData(tree, user);

      expect(fatherData['name'], 'മാധവൻ');
      expect(motherData['name'], 'ലക്ഷ്മി');
    });

    test('FamilyTreeController resolves father and mother names from nested father/mother maps', () {
      final tree = <String, dynamic>{};
      final user = <String, dynamic>{
        'father': {'name': 'വേലായുധൻ', 'tharavadu': 'നെല്ലിയമ്പം'},
        'mother': {'name': 'കല്യാണി', 'tharavadu': 'പുത്തൻപുര'},
      };

      final fatherData = FamilyTreeController.resolveFatherData(tree, user);
      final motherData = FamilyTreeController.resolveMotherData(tree, user);

      expect(fatherData['name'], 'വേലായുധൻ');
      expect(motherData['name'], 'കല്യാണി');
    });
  });

  group('Critical Fix 1: Pending Screen Bypass for Agent and Family Tree', () {
    test('PermissionRouter.getInitialRoute sends Family Tree users to /family_tree directly', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_user_id', 'test_ft_user_123');
      await prefs.setBool('ft_is_registered', true);
      await prefs.setString('registered_category', 'familyTree');
      await prefs.setString('approval_status', 'approved');

      final initialRoute = await PermissionRouter.getInitialRoute();
      expect(initialRoute, '/family_tree');
    });

    test('PermissionRouter.getInitialRoute sends Agent users to /agent_dashboard directly', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_user_id', 'test_agent_user_123');
      await prefs.setString('registered_category', 'agent');
      await prefs.setString('approval_status', 'approved');

      final initialRoute = await PermissionRouter.getInitialRoute();
      expect(initialRoute, '/agent_dashboard');
    });
  });
}
