import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/services/matching_service.dart';
import 'package:kurichiyar_matrimony/core/services/clan_matching_engine.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/matching/controllers/matching_controller.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';

void main() {
  setUp(() {
    TharavaduService.instance; // Ensure clans baseline initialized
  });

  group('Kurichiyar Clan Moiety Resolution Tests', () {
    test('Panthi clans (IDs 1-27) correctly resolve to panthi', () {
      expect(MatchingService.getMoietyGroup('', clanId: 1), 'panthi');
      expect(MatchingService.getMoietyGroup('', clanId: 2), 'panthi');
      expect(MatchingService.getMoietyGroup('', clanId: 23), 'panthi');
      expect(MatchingService.getMoietyGroup('', clanId: 27), 'panthi');

      expect(ClanMatchingEngine.instance.getMoietyForClan(1), 'PANDI');
      expect(ClanMatchingEngine.instance.getMoietyForClan(2), 'PANDI');
      expect(ClanMatchingEngine.instance.getMoietyForClan(27), 'PANDI');
    });

    test('Bandhu clans (IDs 28-57) correctly resolve to bandhu', () {
      expect(MatchingService.getMoietyGroup('', clanId: 28), 'bandhu');
      expect(MatchingService.getMoietyGroup('', clanId: 29), 'bandhu');
      expect(MatchingService.getMoietyGroup('', clanId: 30), 'bandhu');
      expect(MatchingService.getMoietyGroup('', clanId: 57), 'bandhu');

      expect(ClanMatchingEngine.instance.getMoietyForClan(28), 'BANDHU');
      expect(ClanMatchingEngine.instance.getMoietyForClan(29), 'BANDHU');
      expect(ClanMatchingEngine.instance.getMoietyForClan(57), 'BANDHU');
    });

    test('Moiety resolution works for UserProfile by motherClanId or motherTharavadu', () {
      final panthiUser = UserProfile(
        id: 'u_panthi',
        email: 'p@test.com',
        name: 'Panthi User',
        age: 26,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.male,
        motherClanId: 23, // Puchiyeri Chayamal (Panthi)
        motherTharavadu: 'പുച്ചേരി ചായമിൽ',
      );

      final bandhuUser = UserProfile(
        id: 'u_bandhu',
        email: 'b@test.com',
        name: 'Bandhu User',
        age: 24,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.female,
        motherClanId: 28, // Karkodan Thalakkara (Bandhu)
        motherTharavadu: 'കാർക്കോടൻ തലക്കറ',
      );

      expect(MatchingService.resolveUserMoiety(panthiUser), 'panthi');
      expect(MatchingService.resolveUserMoiety(bandhuUser), 'bandhu');
    });
  });

  group('Lineage Compatibility & Clan Rules', () {
    final panthiMale = UserProfile(
      id: 'panthi_male',
      email: 'panthi_m@example.com',
      name: 'Panthi Boy',
      age: 28,
      photoUrl: '',
      maritalStatus: MaritalStatus.first,
      gender: Gender.male,
      motherClanId: 23, // Panthi
      motherTharavadu: 'പുച്ചേരി ചായമിൽ',
      accountStatus: AccountStatus.approved,
    );

    final bandhuFemale = UserProfile(
      id: 'bandhu_female',
      email: 'bandhu_f@example.com',
      name: 'Bandhu Girl',
      age: 25,
      photoUrl: '',
      maritalStatus: MaritalStatus.first,
      gender: Gender.female,
      motherClanId: 28, // Bandhu
      motherTharavadu: 'കാർക്കോടൻ തലക്കറ',
      accountStatus: AccountStatus.approved,
    );

    final panthiFemale = UserProfile(
      id: 'panthi_female',
      email: 'panthi_f@example.com',
      name: 'Panthi Girl',
      age: 24,
      photoUrl: '',
      maritalStatus: MaritalStatus.first,
      gender: Gender.female,
      motherClanId: 24, // Panthi (Edappadi)
      motherTharavadu: 'എടപ്പടി എടപ്പടി',
      accountStatus: AccountStatus.approved,
    );

    final bandhuMale = UserProfile(
      id: 'bandhu_male',
      email: 'bandhu_m@example.com',
      name: 'Bandhu Boy',
      age: 29,
      photoUrl: '',
      maritalStatus: MaritalStatus.first,
      gender: Gender.male,
      motherClanId: 29, // Bandhu
      motherTharavadu: 'പപ്പളി',
      accountStatus: AccountStatus.approved,
    );

    final sameMotherPanthiFemale = UserProfile(
      id: 'same_mother_female',
      email: 'same_m@example.com',
      name: 'Same Mother Panthi Girl',
      age: 24,
      photoUrl: '',
      maritalStatus: MaritalStatus.first,
      gender: Gender.female,
      motherClanId: 23, // Exact same mother tharavadu as panthiMale
      motherTharavadu: 'പുച്ചേരി ചായമിൽ',
      accountStatus: AccountStatus.approved,
    );

    test('Cross-group combination (Panthi with Bandhu) is a VALID match', () {
      final isEligible = MatchingService.isMatchEligible(panthiMale, bandhuFemale);
      expect(isEligible, isTrue, reason: 'Panthi male with Bandhu female should be valid');

      final engineResult = ClanMatchingEngine.instance.checkCompatibility(
        groomProfile: panthiMale,
        brideProfile: bandhuFemale,
      );
      expect(engineResult.isCompatible, isTrue);
      expect(engineResult.code, 'COMPATIBLE');
    });

    test('Cross-group combination (Bandhu with Panthi) is a VALID match', () {
      final isEligible = MatchingService.isMatchEligible(bandhuMale, panthiFemale);
      expect(isEligible, isTrue, reason: 'Bandhu male with Panthi female should be valid');

      final engineResult = ClanMatchingEngine.instance.checkCompatibility(
        groomProfile: bandhuMale,
        brideProfile: panthiFemale,
      );
      expect(engineResult.isCompatible, isTrue);
      expect(engineResult.code, 'COMPATIBLE');
    });

    test('Same-group combination (Panthi with Panthi) MUST be excluded', () {
      final isEligible = MatchingService.isMatchEligible(panthiMale, panthiFemale);
      expect(isEligible, isFalse, reason: 'Panthi with Panthi must be excluded');

      final engineResult = ClanMatchingEngine.instance.checkCompatibility(
        groomProfile: panthiMale,
        brideProfile: panthiFemale,
      );
      expect(engineResult.isCompatible, isFalse);
      expect(engineResult.code, 'SAME_MOIETY');
    });

    test('Same-group combination (Bandhu with Bandhu) MUST be excluded', () {
      final isEligible = MatchingService.isMatchEligible(bandhuMale, bandhuFemale);
      expect(isEligible, isFalse, reason: 'Bandhu with Bandhu must be excluded');

      final engineResult = ClanMatchingEngine.instance.checkCompatibility(
        groomProfile: bandhuMale,
        brideProfile: bandhuFemale,
      );
      expect(engineResult.isCompatible, isFalse);
      expect(engineResult.code, 'SAME_MOIETY');
    });

    test('Same mother tharavadu MUST be excluded', () {
      final isEligible = MatchingService.isMatchEligible(panthiMale, sameMotherPanthiFemale);
      expect(isEligible, isFalse, reason: 'Same mother clan must be excluded');
    });

    test('Same gender MUST be excluded', () {
      expect(MatchingService.isMatchEligible(panthiMale, bandhuMale), isFalse);
      expect(MatchingService.isMatchEligible(panthiFemale, bandhuFemale), isFalse);
    });

    test('Self match MUST be excluded', () {
      expect(MatchingService.isMatchEligible(panthiMale, panthiMale), isFalse);
    });
  });

  group('MatchingController Flow & UI Query Integration', () {
    test('MatchingController filters and displays valid cross-group matches', () async {
      final loggedInPanthiMale = UserProfile(
        id: 'me_panthi_user',
        email: 'me@kurichiyar.com',
        name: 'Logged-in Panthi User',
        age: 27,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.male,
        motherClanId: 23, // Panthi
        motherTharavadu: 'പുച്ചേരി ചായമിൽ',
        accountStatus: AccountStatus.approved,
      );

      final validBandhuFemale = UserProfile(
        id: 'candidate_bandhu_1',
        email: 'cand1@kurichiyar.com',
        name: 'Bandhu Candidate 1',
        age: 24,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.female,
        motherClanId: 28, // Bandhu
        motherTharavadu: 'കാർക്കോടൻ തലക്കറ',
        accountStatus: AccountStatus.approved,
      );

      final invalidPanthiFemale = UserProfile(
        id: 'candidate_panthi_2',
        email: 'cand2@kurichiyar.com',
        name: 'Panthi Candidate 2',
        age: 23,
        photoUrl: '',
        maritalStatus: MaritalStatus.first,
        gender: Gender.female,
        motherClanId: 24, // Panthi (same group as me!)
        motherTharavadu: 'എടപ്പടി എടപ്പടി',
        accountStatus: AccountStatus.approved,
      );

      MockData().updateCurrentUser(loggedInPanthiMale);
      MockData().syncProfileData(loggedInPanthiMale);
      MockData().syncProfileData(validBandhuFemale);
      MockData().syncProfileData(invalidPanthiFemale);

      final controller = MatchingController();
      await controller.refreshMatches();

      final matches = controller.matches;
      // Valid Bandhu match must be present
      expect(matches.any((p) => p.id == validBandhuFemale.id), isTrue,
          reason: 'Valid cross-group Bandhu candidate must be present in matches');

      // Invalid same-group Panthi candidate must NOT be present
      expect(matches.any((p) => p.id == invalidPanthiFemale.id), isFalse,
          reason: 'Same-group Panthi candidate must NOT be present in matches');

      // Self must NOT be in matches
      expect(matches.any((p) => p.id == loggedInPanthiMale.id), isFalse,
          reason: 'Self must NOT be present in matches');
    });
  });
}
