import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/services/matching_service.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/matching/controllers/matching_controller.dart';

void main() {
  group('Strict Separation Between Kinship/Family Tree and Matrimony', () {
    test('UserRegistrationResult.isKinshipOnly identifies family tree registration category', () {
      const ftResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.familyTree,
        status: 'approved',
      );
      expect(ftResult.isKinshipOnly, isTrue);
      expect(ftResult.isMatrimonial, isFalse);

      const matrimonyResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
      );
      expect(matrimonyResult.isKinshipOnly, isFalse);
      expect(matrimonyResult.isMatrimonial, isTrue);

      const agentResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.agent,
        status: 'approved',
      );
      expect(agentResult.isKinshipOnly, isFalse);
      expect(agentResult.isAgent, isTrue);
    });

    test('UserRegistrationResult.isKinshipOnly identifies flags in data map', () {
      const dataResult1 = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.none,
        status: 'approved',
        data: {'is_kinship_only': true},
      );
      expect(dataResult1.isKinshipOnly, isTrue);

      const dataResult2 = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.none,
        status: 'approved',
        data: {'registration_type': 'family_tree'},
      );
      expect(dataResult2.isKinshipOnly, isTrue);

      const dataResult3 = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.none,
        status: 'approved',
        data: {'role': 'family_tree'},
      );
      expect(dataResult3.isKinshipOnly, isTrue);
    });

    test('MatchingController.matches returns empty for kinship-only user', () {
      final kinshipUser = UserProfile(
        id: 'ft_user_99',
        name: 'Kinship Member',
        age: 30,
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        fatherClanId: 1,
        motherClanId: 28,
        fatherTharavadu: 'Chennakandan Valadan',
        motherTharavadu: 'Muttil Tharavad',
        email: 'kinship@example.com',
        photoUrl: 'https://example.com/photo.jpg',
        accountStatusDetails: const UserAccountStatus(role: 'family_tree'),
      );

      MockData().updateCurrentUser(kinshipUser);

      final controller = MatchingController();
      // Even if internal matches exist, matches getter strictly returns [] for kinship-only
      expect(controller.matches, isEmpty);
    });

    test('MatchingController.matches returns empty when current user lacks mandatory details', () {
      final incompleteUser = UserProfile(
        id: 'inc_user_1',
        name: '', // missing name
        age: 0,   // missing age
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        email: 'incomplete@example.com',
        photoUrl: '',
      );

      MockData().updateCurrentUser(incompleteUser);

      final controller = MatchingController();
      expect(controller.matches, isEmpty);
    });
  });
}

