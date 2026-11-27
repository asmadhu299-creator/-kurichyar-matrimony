import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/models/status_post.dart';
import 'package:kurichiyar_matrimony/core/services/matching_service.dart';

void main() {
  group('Mandatory Profile Details Filter Tests', () {
    final validProfile = UserProfile(
      id: 'valid_user_1',
      name: 'Rineesh Kurichiyan',
      age: 28,
      gender: Gender.male,
      maritalStatus: MaritalStatus.first,
      fatherClanId: 1,
      motherClanId: 28,
      fatherTharavadu: 'Chennakandan Valadan',
      motherTharavadu: 'Muttil Tharavad',
      email: 'rineesh@example.com',
      photoUrl: 'https://example.com/photo.jpg',
    );

    final missingNameProfile = UserProfile(
      id: 'invalid_user_no_name',
      name: '',
      age: 25,
      gender: Gender.female,
      maritalStatus: MaritalStatus.first,
      fatherClanId: 1,
      motherClanId: 28,
      fatherTharavadu: 'Chennakandan Valadan',
      motherTharavadu: 'Muttil Tharavad',
      email: 'noname@example.com',
      photoUrl: 'https://example.com/photo.jpg',
    );

    final missingAgeProfile = UserProfile(
      id: 'invalid_user_no_age',
      name: 'Anu Kurichiya',
      age: 0,
      gender: Gender.female,
      maritalStatus: MaritalStatus.first,
      fatherClanId: 1,
      motherClanId: 28,
      fatherTharavadu: 'Chennakandan Valadan',
      motherTharavadu: 'Muttil Tharavad',
      email: 'noage@example.com',
      photoUrl: 'https://example.com/photo.jpg',
    );

    final missingTharavaduProfile = UserProfile(
      id: 'invalid_user_no_tharavadu',
      name: 'Manu Kurichiyan',
      age: 26,
      gender: Gender.female,
      maritalStatus: MaritalStatus.first,
      fatherClanId: 0,
      motherClanId: 0,
      fatherTharavadu: null,
      motherTharavadu: null,
      email: 'notharavadu@example.com',
      photoUrl: 'https://example.com/photo.jpg',
    );

    test('UserProfile.hasMandatoryDetails validates Name, Age >= 18, and Tharavadu', () {
      expect(validProfile.hasMandatoryDetails, isTrue);
      expect(missingNameProfile.hasMandatoryDetails, isFalse);
      expect(missingAgeProfile.hasMandatoryDetails, isFalse);
      expect(missingTharavaduProfile.hasMandatoryDetails, isFalse);
    });

    test('MatchingService.isMatchEligible strictly filters out incomplete profiles', () {
      final femaleCandidate = UserProfile(
        id: 'cand_female_1',
        name: 'Devika Kurichiya',
        age: 24,
        gender: Gender.female,
        maritalStatus: MaritalStatus.first,
        fatherClanId: 2,
        motherClanId: 3, // Panthi with Bandhu (cross-moiety eligible)
        fatherTharavadu: 'Kundara',
        motherTharavadu: 'Palodan',
        email: 'devika@example.com',
        photoUrl: 'https://example.com/photo.jpg',
      );

      // Valid opposite-gender match
      expect(MatchingService.isMatchEligible(validProfile, femaleCandidate), isTrue);

      // Incomplete profiles are rejected
      expect(MatchingService.isMatchEligible(validProfile, missingNameProfile), isFalse);
      expect(MatchingService.isMatchEligible(validProfile, missingAgeProfile), isFalse);
      expect(MatchingService.isMatchEligible(validProfile, missingTharavaduProfile), isFalse);
    });
  });

  group('Public Status Post & Interactive Widget Tests', () {
    test('StatusPost supports isPublic flag and broadcast visibility', () {
      final publicStatus = StatusPost(
        id: 'status_pub_1',
        creatorId: 'user_100',
        clanId: 0,
        content: 'കുറിച്ച്യർ തറവാട് സംഗമം 2026',
        createdAt: DateTime.now(),
        isPublic: true,
        poll: {
          'question': 'പങ്കെടുക്കുമോ?',
          'option1': 'തീർച്ചയായും',
          'option2': 'ഇല്ല',
        },
        location: 'മാനന്തവാടി, വയനാട്',
        countdownTitle: 'സംഗമം ആരംഭം',
        countdownEnd: DateTime.now().add(const Duration(days: 5)),
      );

      expect(publicStatus.isPublic, isTrue);
      expect(publicStatus.clanId, 0);
      expect(publicStatus.poll?['question'], 'പങ്കെടുക്കുമോ?');
      expect(publicStatus.location, 'മാനന്തവാടി, വയനാട്');
      expect(publicStatus.countdownTitle, 'സംഗമം ആരംഭം');
      expect(publicStatus.countdownEnd, isNotNull);

      // Serialization round-trip
      final map = publicStatus.toMap();
      expect(map['is_public'], isTrue);
      expect(map['visibility'], 'public');
      expect(map['location'], 'മാനന്തവാടി, വയനാട്');

      final deserialized = StatusPost.fromMap(map);
      expect(deserialized.isPublic, isTrue);
      expect(deserialized.location, 'മാനന്തവാടി, വയനാട്');
    });
  });
}

