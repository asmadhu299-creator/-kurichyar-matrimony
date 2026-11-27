import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/data/tharavadu_data.dart';
import 'package:kurichiyar_matrimony/core/widgets/clan_display_widget.dart';
import 'package:kurichiyar_matrimony/core/widgets/universal_profile_card.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';
import 'package:kurichiyar_matrimony/features/family_tree/services/family_link_service.dart';
import 'package:kurichiyar_matrimony/core/services/kinship_service.dart';
import 'package:kurichiyar_matrimony/features/family_tree/family_tree_constants.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/models/profile/user_profile_serialization.dart';
import 'package:kurichiyar_matrimony/features/profile_detail/widgets/profile_family_widget.dart';
import 'package:kurichiyar_matrimony/features/profile_detail/widgets/profile_header_widget.dart';

String getCategory(Map<String, dynamic>? item) {
  if (item == null) return '';

  // 1. Direct ID check (canonical authority: 1-27 Panthi, 28-57 Bandhu in Kurichiyar lineage)
  final idVal = int.tryParse(item['id']?.toString() ?? '');
  if (idVal != null) {
    if (idVal >= 28 && idVal <= 57) return 'Bandhu';
    if (idVal >= 1 && idVal <= 27) return 'Panthi';
  }

  // 2. Direct map fields check on the item dictionary
  final rawTokens = [
    item['category'],
    item['group_type'],
    item['type'],
    item['clanGroup'],
    item['clan_group'],
    item['group_name'],
    item['gothram'],
    item['moiety'],
  ].where((e) => e != null).map((e) => e.toString().trim()).join(' ');

  final lower = rawTokens.toLowerCase();
  if (lower.contains('bandhu') || rawTokens.contains('ബന്ധു')) {
    return 'Bandhu';
  }
  if (lower.contains('panthi') || lower.contains('pandi') || rawTokens.contains('പന്തി')) {
    return 'Panthi';
  }

  // 3. Model level check using Clan.fromMap
  try {
    final clan = Clan.fromMap(item);
    return clan.isBandhu ? 'Bandhu' : 'Panthi';
  } catch (_) {}

  return '';
}

Map<String, dynamic> validateParentsCategory(String fatherCategory, String motherCategory) {
  final f = fatherCategory.trim().toLowerCase();
  final m = motherCategory.trim().toLowerCase();

  final bool isFatherBandhu = f == 'bandhu' ||
      (f.contains('bandhu') && !f.contains('panthi')) ||
      (fatherCategory.contains('ബന്ധു') && !fatherCategory.contains('പന്തി'));
  final bool isFatherPanthi = f == 'panthi' ||
      f == 'pandi' ||
      ((f.contains('panthi') || f.contains('pandi')) && !f.contains('bandhu')) ||
      (fatherCategory.contains('പന്തി') && !fatherCategory.contains('ബന്ധു'));

  final bool isMotherBandhu = m == 'bandhu' ||
      (m.contains('bandhu') && !m.contains('panthi')) ||
      (motherCategory.contains('ബന്ധു') && !motherCategory.contains('പന്തി'));
  final bool isMotherPanthi = m == 'panthi' ||
      m == 'pandi' ||
      ((m.contains('panthi') || m.contains('pandi')) && !m.contains('bandhu')) ||
      (motherCategory.contains('പന്തി') && !motherCategory.contains('ബന്ധു'));

  // 1. ബന്ധു-പന്തി അല്ലെങ്കിൽ പന്തി-ബന്ധു വന്നാൽ (Cross combination) എപ്പോഴും അനുവദിക്കുക (VALID)
  if ((isFatherBandhu && isMotherPanthi) || (isFatherPanthi && isMotherBandhu)) {
    return {
      'isValid': true,
      'message': 'സാധുവായ കോമ്പിനേഷൻ: വിവാഹബന്ധം അനുവദനീയമാണ്.',
    };
  }

  // 2. രണ്ടും ബന്ധു-ബന്ധു ആണെങ്കിൽ തടയുക (INVALID)
  if (isFatherBandhu && isMotherBandhu) {
    return {
      'isValid': false,
      'message': 'അനുവദനീയമല്ല: ബന്ധു-ബന്ധു വരാൻ പാടില്ല.',
    };
  }

  // 3. രണ്ടും പന്തി-പന്തി ആണെങ്കിൽ തടയുക (INVALID)
  if (isFatherPanthi && isMotherPanthi) {
    return {
      'isValid': false,
      'message': 'അനുവദനീയമല്ല: പന്തി-പന്തി വരാൻ പാടില്ല.',
    };
  }

  return {
    'isValid': true,
    'message': 'സാധുവാണ്',
  };
}

void main() {
  test('Test validateParentsCategory rules', () {
    // Cross-combinations (VALID)
    expect(validateParentsCategory('Bandhu', 'Panthi')['isValid'], true);
    expect(validateParentsCategory('Panthi', 'Bandhu')['isValid'], true);
    expect(validateParentsCategory('ബന്ധു', 'പന്തി')['isValid'], true);
    expect(validateParentsCategory('പന്തി', 'ബന്ധു')['isValid'], true);

    // Same category (INVALID)
    expect(validateParentsCategory('Bandhu', 'Bandhu')['isValid'], false);
    expect(validateParentsCategory('Panthi', 'Panthi')['isValid'], false);
    expect(validateParentsCategory('ബന്ധു', 'ബന്ധു')['isValid'], false);
    expect(validateParentsCategory('പന്തി', 'പന്തി')['isValid'], false);
  });

  test('Test all 57 baseline clans categorized accurately without false mismatches', () {
    final rawList = TharavaduData.baselineList;
    expect(rawList.length, 57);

    for (final raw in rawList) {
      final id = raw['id'] as int;
      final expected = id <= 27 ? 'Panthi' : 'Bandhu';
      final actual = getCategory(raw);
      expect(actual, expected, reason: 'Failed for Clan $id: ${raw['name_ml']}');
    }
  });

  test('Test cross combinations between all Panthi and Bandhu clans', () {
    final rawList = TharavaduData.baselineList;
    final panthiClans = rawList.where((c) => (c['id'] as int) <= 27).toList();
    final bandhuClans = rawList.where((c) => (c['id'] as int) >= 28).toList();

    // Check Father=Panthi & Mother=Bandhu
    for (final p in panthiClans) {
      final pCat = getCategory(p);
      for (final b in bandhuClans) {
        final bCat = getCategory(b);
        final res = validateParentsCategory(pCat, bCat);
        expect(res['isValid'], true, reason: 'Panthi ${p['id']} + Bandhu ${b['id']} should be valid');
      }
    }

    // Check Father=Bandhu & Mother=Panthi
    for (final b in bandhuClans) {
      final bCat = getCategory(b);
      for (final p in panthiClans) {
        final pCat = getCategory(p);
        final res = validateParentsCategory(bCat, pCat);
        expect(res['isValid'], true, reason: 'Bandhu ${b['id']} + Panthi ${p['id']} should be valid');
      }
    }
  });

  group('FamilyLinkService strict sibling lineage matching tests', () {
    test('Genuine siblings with matching parents and Tharavadus must match', () {
      final p1 = {
        'uid': 'user_a',
        'name': 'ശാരദ',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };
      final p2 = {
        'uid': 'user_b',
        'name': 'രാമൻ',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };

      expect(FamilyLinkService.areProfilesStrictSiblings(p1, p2), true);
    });

    test('Completely different profiles with different parents must be UNRELATED (false)', () {
      final p1 = {
        'uid': 'user_a',
        'name': 'രാഘവൻ',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };
      final p2 = {
        'uid': 'user_c',
        'name': 'മനോജ്',
        'father_name': 'ചന്തു',
        'mother_name': 'കല്യാണി',
        'father_tharavadu_id': '2',
        'mother_tharavadu_id': '30',
      };

      expect(FamilyLinkService.areProfilesStrictSiblings(p1, p2), false);
    });

    test('Profiles sharing same Tharavadu combination but DIFFERENT parent names must be UNRELATED', () {
      final p1 = {
        'uid': 'user_x',
        'name': 'സുരേഷ്',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '5',
        'mother_tharavadu_id': '32',
      };
      final p2 = {
        'uid': 'user_y',
        'name': 'രാജേഷ്',
        'father_name': 'ബാലൻ',
        'mother_name': 'മാധവി',
        'father_tharavadu_id': '5',
        'mother_tharavadu_id': '32',
      };

      // In the buggy version, this produced a false sibling popup solely due to matching Tharavadu IDs!
      expect(FamilyLinkService.areProfilesStrictSiblings(p1, p2), false);
    });

    test('Profiles with same father but different mother must be UNRELATED', () {
      final p1 = {
        'uid': 'user_1',
        'name': 'അരുൺ',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };
      final p2 = {
        'uid': 'user_2',
        'name': 'ബിജു',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ദേവകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };

      expect(FamilyLinkService.areProfilesStrictSiblings(p1, p2), false);
    });

    test('Demo/placeholder accounts with "അച്ഛൻ", "അമ്മ" or empty parents must be UNRELATED', () {
      final demo1 = {
        'uid': 'demo_1',
        'name': 'കുടുംബാംഗം',
        'father_name': 'അച്ഛൻ',
        'mother_name': 'അമ്മ',
        'father_tharavadu_id': '',
        'mother_tharavadu_id': '',
      };
      final demo2 = {
        'uid': 'demo_2',
        'name': 'കുടുംബാംഗം',
        'father_name': 'അച്ഛൻ',
        'mother_name': 'അമ്മ',
        'father_tharavadu_id': '',
        'mother_tharavadu_id': '',
      };

      expect(FamilyLinkService.areProfilesStrictSiblings(demo1, demo2), false);
    });

    test('Same account cannot be linked as sibling to itself', () {
      final p1 = {
        'uid': 'same_user',
        'name': 'ശാരദ',
        'father_name': 'കുഞ്ഞിരാമൻ',
        'mother_name': 'ജാനകി',
        'father_tharavadu_id': '1',
        'mother_tharavadu_id': '28',
      };

      expect(FamilyLinkService.areProfilesStrictSiblings(p1, p1), false);
    });

    test('Dummy phone identification', () {
      expect(FamilyLinkService.isDummyPhone('0000000000'), true);
      expect(FamilyLinkService.isDummyPhone('9999999999'), true);
      expect(FamilyLinkService.isDummyPhone('1111111111'), true);
      expect(FamilyLinkService.isDummyPhone('1234567890'), true);
      expect(FamilyLinkService.isDummyPhone('12345'), true);
      expect(FamilyLinkService.isDummyPhone(''), true);
      expect(FamilyLinkService.isDummyPhone(null), true);
      expect(FamilyLinkService.isDummyPhone('9847123456'), false);
    });

    test('formatMemberId returns empty string if no valid source exists (no random KM-9402 fallback)', () {
      expect(FamilyLinkService.formatMemberId(null), '');
      expect(FamilyLinkService.formatMemberId(''), '');
      expect(FamilyLinkService.formatMemberId('KM-1234'), 'KM-1234');
      expect(FamilyLinkService.formatMemberId(null, phone: '9847123456'), 'KM-3456');
    });
  });

  group('KinshipResolver QR family relationship and mutual address tests', () {
    test('Same maternal Tharavadu: elder male relative is addressed as ചേട്ടൻ and reciprocal is അനിയൻ', () {
      final user = PersonModel(
        id: 'u1',
        name: 'വിനു',
        gender: 'male',
        age: 25,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final target = PersonModel(
        id: 'u2',
        name: 'രാജേഷ്',
        gender: 'male',
        age: 30,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = KinshipResolver.resolveKinship(user: user, target: target);
      expect(result['callTargetAs'], 'ചേട്ടൻ');
      expect(result['targetCallsUserAs'], 'അനിയൻ');
      expect(result['relationshipTitle'], contains('മുതിർന്ന സഹോദരൻ'));
      expect(result['relationshipTitle'], contains('ചേട്ടൻ'));
      expect(result['clanRelationType'], 'same_tharavadu');
    });

    test('Same maternal Tharavadu: younger male relative is addressed as അനിയൻ and reciprocal is ചേട്ടൻ', () {
      final user = PersonModel(
        id: 'u1',
        name: 'രാജേഷ്',
        gender: 'male',
        age: 30,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final target = PersonModel(
        id: 'u2',
        name: 'വിനു',
        gender: 'male',
        age: 22,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = KinshipResolver.resolveKinship(user: user, target: target);
      expect(result['callTargetAs'], 'അനിയൻ');
      expect(result['targetCallsUserAs'], 'ചേട്ടൻ');
      expect(result['relationshipTitle'], contains('ഇളയ സഹോദരൻ'));
      expect(result['relationshipTitle'], contains('അനിയൻ'));
      expect(result['clanRelationType'], 'same_tharavadu');
    });

    test('Same maternal Tharavadu: elder female relative is addressed as ചേച്ചി and younger as അനിയത്തി', () {
      final user = PersonModel(
        id: 'u1',
        name: 'മനോജ്',
        gender: 'male',
        age: 26,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final elderSister = PersonModel(
        id: 'u2',
        name: 'ഗീത',
        gender: 'female',
        age: 32,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final elderResult = KinshipResolver.resolveKinship(user: user, target: elderSister);
      expect(elderResult['callTargetAs'], 'ചേച്ചി');
      expect(elderResult['targetCallsUserAs'], 'അനിയൻ');
      expect(elderResult['relationshipTitle'], contains('മുതിർന്ന സഹോദരി'));

      final youngerSister = PersonModel(
        id: 'u3',
        name: 'അഞ്ജു',
        gender: 'female',
        age: 20,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final youngerResult = KinshipResolver.resolveKinship(user: user, target: youngerSister);
      expect(youngerResult['callTargetAs'], 'അനിയത്തി');
      expect(youngerResult['targetCallsUserAs'], 'ചേട്ടൻ');
      expect(youngerResult['relationshipTitle'], contains('ഇളയ സഹോദരി'));
    });

    test('Opposite moiety peers (Panthi x Bandhu males) are addressed as അളിയൻ', () {
      final user = PersonModel(
        id: 'u1',
        name: 'വിനു',
        gender: 'male',
        age: 28,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final crossTarget = PersonModel(
        id: 'u2',
        name: 'സതീശൻ',
        gender: 'male',
        age: 29,
        tharavadu: 'പാറക്കൽ',
        moiety: 'ബന്ധു',
      );

      final result = KinshipResolver.resolveKinship(user: user, target: crossTarget);
      expect(result['callTargetAs'], 'അളിയൻ');
      expect(result['targetCallsUserAs'], 'അളിയൻ');
      expect(result['relationshipTitle'], contains('അളിയൻ'));
      expect(result['clanRelationType'], 'opposite_moiety');
    });

    test('Parental generation elder from opposite moiety is addressed as മാമൻ (maternal uncle)', () {
      final user = PersonModel(
        id: 'u1',
        name: 'വിനു',
        gender: 'male',
        age: 25,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final uncle = PersonModel(
        id: 'u2',
        name: 'കണ്ണൻ മാമൻ',
        gender: 'male',
        age: 52,
        tharavadu: 'പാറക്കൽ',
        moiety: 'ബന്ധു',
      );

      final result = KinshipResolver.resolveKinship(user: user, target: uncle);
      expect(result['callTargetAs'], 'മാമൻ');
      expect(result['targetCallsUserAs'], 'മരുമകൻ');
      expect(result['relationshipTitle'], contains('മാമൻ'));
    });

    test('Grandparent and patriarch generations are addressed as അച്ചാച്ചൻ and പൂപ്പൻ', () {
      final user = PersonModel(
        id: 'u1',
        name: 'വിനു',
        gender: 'male',
        age: 20,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final grandFather = PersonModel(
        id: 'u2',
        name: 'രാമൻ കാരണവർ',
        gender: 'male',
        age: 68,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final grandResult = KinshipResolver.resolveKinship(user: user, target: grandFather);
      expect(grandResult['callTargetAs'], isIn(['തടിയച്ചൻ', 'അച്ചാച്ചൻ']));
      final grandMother = PersonModel(
        id: 'u3',
        name: 'മാതു മുത്തശ്ശി',
        gender: 'female',
        age: 65,
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final grandMotherResult = KinshipResolver.resolveKinship(user: user, target: grandMother);
      expect(grandMotherResult['callTargetAs'], isIn(['തടിയമ്മ', 'അച്ചമ്മ']));
      expect(grandMotherResult['relationshipTitle'], contains('അച്ചമ്മ'));

      final patriarchNode = PersonNode(
        id: 'p1',
        name: 'മുതു കാരണവർ',
        gender: Gender.male,
        dateOfBirth: DateTime(1920, 1, 1),
        lineage: LineageGroup.panthi,
        generationLevel: -1, // user is default 2, genDiff <= -3
      );
      final patriarchResult = KinshipResolver.resolveKinship(user: user, target: patriarchNode);
      expect(patriarchResult['callTargetAs'], 'പൂപ്പൻ');
    });

    test('Dynamic kinship and terms of address assignment via exact date of birth comparison', () {
      final user = PersonModel(
        id: 'u1',
        name: 'ബിപിൻ',
        gender: 'male',
        dateOfBirth: DateTime(1996, 8, 20),
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final elderPeer = PersonModel(
        id: 'u2',
        name: 'ഷിജു',
        gender: 'male',
        dateOfBirth: DateTime(1994, 3, 10),
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final youngerPeer = PersonModel(
        id: 'u3',
        name: 'അഖിൽ',
        gender: 'male',
        dateOfBirth: DateTime(1999, 11, 5),
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final elderRes = KinshipResolver.resolveKinship(user: user, target: elderPeer);
      expect(elderRes['callTargetAs'], 'ചേട്ടൻ');
      expect(elderRes['targetCallsUserAs'], 'അനിയൻ');
      expect(elderRes['relationshipTitle'], contains('മുതിർന്ന സഹോദരൻ (ചേട്ടൻ)'));
      expect(elderRes['relationshipNote'], contains('മുതിർന്നയാളാണ്'));
      expect(elderRes['isTargetOlder'], 'true');

      final youngerRes = KinshipResolver.resolveKinship(user: user, target: youngerPeer);
      expect(youngerRes['callTargetAs'], 'അനിയൻ');
      expect(youngerRes['targetCallsUserAs'], 'ചേട്ടൻ');
      expect(youngerRes['relationshipTitle'], contains('ഇളയ സഹോദരൻ (അനിയൻ)'));
      expect(youngerRes['isTargetOlder'], 'false');
    });

    test('Dynamic kinship assignment via birth year and effectiveAge fallback', () {
      final user = PersonModel(
        id: 'u1',
        name: 'സുരേഷ്',
        gender: 'male',
        birthYear: '1995',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );
      final target = PersonModel(
        id: 'u2',
        name: 'രമേഷ്',
        gender: 'male',
        birthYear: '1990',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final res = KinshipResolver.resolveKinship(user: user, target: target);
      expect(res['callTargetAs'], 'ചേട്ടൻ');
      expect(res['targetCallsUserAs'], 'അനിയൻ');
      expect(res['isTargetOlder'], 'true');
      expect(res['ageComparisonNote'], contains('1990'));
    });

    test('getMoietyForTharavadu resolves Bandhu and Panthi accurately', () {
      // Bandhu main names & aliases
      expect(getMoietyForTharavadu('കരിമ്പിച്ചി'), 'BANDHU');
      expect(getMoietyForTharavadu('കുടങ്ങേല'), 'BANDHU');
      expect(getMoietyForTharavadu('കൊടങ്ങേല'), 'BANDHU');
      expect(getMoietyForTharavadu('കരിമ്പിച്ചി (കൊടങ്ങേല)'), 'BANDHU');
      expect(getMoietyForTharavadu('കരിമ്പിച്ചി (കുടങ്ങേല)'), 'BANDHU');
      expect(getMoietyForTharavadu('മട്ടലം കരിമ്പിച്ചി'), 'BANDHU');
      expect(getMoietyForTharavadu('കല്ലറ കരിമ്പിച്ചി'), 'BANDHU');
      expect(getMoietyForTharavadu('തോട്ടായി'), 'BANDHU');
      expect(getMoietyForTharavadu('എടമന'), 'BANDHU');
      expect(getMoietyForTharavadu('കാർക്കോടൻ തലക്കറ'), 'BANDHU');
      expect(getMoietyForTharavadu('കാർക്കേട്ടിൽ'), 'BANDHU');
      expect(getMoietyForTharavadu('പെരിഞ്ചോല പെരിഞ്ചോല'), 'BANDHU');

      // Panthi main names
      expect(getMoietyForTharavadu('പലോടൻ'), 'PANTHI');
      expect(getMoietyForTharavadu('കുണ്ടറ'), 'PANTHI');
      expect(getMoietyForTharavadu('ചെന്നകണ്ടൻ വാളാടൻ'), 'PANTHI');
      expect(getMoietyForTharavadu('കാവ് പലോടൻ'), 'PANTHI');
      expect(getMoietyForTharavadu('കരിമ്പിലിച്ചി'), 'PANTHI'); // Notice Karimblichy is Panthi!
    });

    test('TharavaduData and TharavaduService typo fixes and combined full names', () {
      // 1. Typos fixed: no ASCII english letters in Malayalam fields of baseline list
      for (final m in TharavaduData.baselineList) {
        final ml = '${m['name_ml']} ${m['sub_name']}';
        expect(RegExp(r'[a-zA-Z]').hasMatch(ml), isFalse,
            reason: 'Clan ${m['id']} should not contain ASCII characters in Malayalam field: $ml');
      }

      // Verify Clan 31 (Kakkili) and Clan 56 (Ayiniyadan) specific typo fixes
      final clan31 = TharavaduService.getClanById(31);
      expect(clan31, isNotNull);
      expect(clan31!.subName, 'ഓടുടുമ്പിൽ');
      expect(clan31.name, contains('ഓടുടുമ്പിൽ'));

      final clan56 = TharavaduService.getClanById(56);
      expect(clan56, isNotNull);
      expect(clan56!.subName, 'ചെന്നൊമ്പാടി');
      expect(clan56.name, contains('ചെന്നൊമ്പാടി'));

      // 2. Uniform full name display combining name_ml and sub_name
      final clan23 = TharavaduService.getClanById(23);
      expect(clan23, isNotNull);
      expect(clan23!.name, 'പുച്ചേരി ചായമിൽ');

      final clan34 = TharavaduService.getClanById(34);
      expect(clan34, isNotNull);
      expect(clan34!.name, 'കരിമ്പിച്ചി കൊടങ്ങേല');
      expect(TharavaduService.getClanByName('കരിമ്പിഞ്ചി കൊടങ്ങേല')?.id, 34);
      expect(TharavaduService.getClanByName('കരിമ്പിച്ചി കൊടങ്ങേല')?.id, 34);
      expect(TharavaduService.getClanByName('കൊടങ്ങേല')?.id, 34);
      expect(TharavaduService.getClanByName('കൊടങ്ങേല')?.id, 34);

      // 3. Identical names preserved without truncation or excessive multiplication
      final clan24 = TharavaduService.getClanById(24);
      expect(clan24, isNotNull);
      expect(clan24!.name, 'എടപ്പടി എടപ്പടി');
      expect(TharavaduService.getClanByName('എടപ്പടി')?.id, 24);
      expect(TharavaduService.getClanByName('എടപ്പടി എടപ്പടി')?.id, 24);
      expect(TharavaduService.getClanByName('എടപ്പിടി')?.id, 24);
      expect(TharavaduService.getClanByName('എടപ്പിടി എടപ്പിടി')?.id, 24);

      final clan57 = TharavaduService.getClanById(57);
      expect(clan57, isNotNull);
      expect(clan57!.name, 'പെരിഞ്ചോല പെരിഞ്ചോല');
      expect(TharavaduService.getClanByName('പെരിഞ്ചോല')?.id, 57);
      expect(TharavaduService.getClanByName('പെരിഞ്ചോല പെരിഞ്ചോല')?.id, 57);

      final clan37 = TharavaduService.getClanById(37);
      expect(clan37, isNotNull);
      expect(clan37!.name, 'എടമന എടമന');

      final clan8 = TharavaduService.getClanById(8);
      expect(clan8, isNotNull);
      expect(clan8!.name, 'എടത്തന എടത്തന');

      final clan25 = TharavaduService.getClanById(25);
      expect(clan25, isNotNull);
      expect(clan25!.name, 'വെണ്ണിയോറ വെണ്ണിയോറ');
    });

    testWidgets('ClanDisplayWidget.fromUserData and fromUserDataColumn render correctly', (tester) async {
      final userData = {
        'taravad': 'പുച്ചേരി',
        'sub_taravad': 'ചായമിൽ',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ClanDisplayWidget.fromUserData(userData),
                ClanDisplayWidget.fromUserDataColumn(userData),
              ],
            ),
          ),
        ),
      );

      expect(find.text('തറവാട്: പുച്ചേരി ചായമിൽ'), findsOneWidget);
      expect(find.text('തറവാട്: പുച്ചേരി'), findsOneWidget);
      expect(find.text('സബ് തറവാട്: ചായമിൽ'), findsOneWidget);

      // Test fallback when values are null
      final emptyUserData = <String, dynamic>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClanDisplayWidget.fromUserDataColumn(emptyUserData),
          ),
        ),
      );

      expect(find.text('തറവാട്: ലഭ്യമല്ല'), findsOneWidget);
      expect(find.text('സബ് തറവാട്: ലഭ്യമല്ല'), findsOneWidget);

      // Test formatWithSubTharavad and clan.subTharavadName
      final clan = TharavaduService.getClanById(23); // പുച്ചേരി (ചായമിൽ)
      expect(clan, isNotNull);
      expect(clan!.subTharavadName, 'ചായമിൽ');
      expect(clan.tharavadName, contains('പുച്ചേരി'));

      // Test String interpolation snippet:
      final formattedString =
          '${clan.tharavadName}${clan.subTharavadName != null ? ' (${clan.subTharavadName})' : ''}';
      expect(formattedString, contains('ചായമിൽ'));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClanDisplayWidget.formatWithSubTharavad(clan),
          ),
        ),
      );
      expect(find.byType(Text), findsOneWidget);

      // Test explicit subName resolution
      final resolvedWithSub = ClanDisplayWidget.resolveClanName(
        rawName: 'പുച്ചേരി',
        subName: 'ചായമിൽ',
      );
      expect(resolvedWithSub, 'പുച്ചേരി ചായമിൽ');

      // Test identical subName does not duplicate incorrectly
      final identicalResolved = ClanDisplayWidget.resolveClanName(
        rawName: 'എടപ്പടി എടപ്പടി',
        subName: 'എടപ്പടി',
      );
      expect(identicalResolved, 'എടപ്പടി എടപ്പടി');

      // Test UniversalProfileCard renders sub-name alongside Tharavad
      final cardRawData = {
        'id': 'test-card-1',
        'full_name': 'മനു',
        'age': 28,
        'taravad': 'പുച്ചേരി',
        'sub_name': 'ചായമിൽ',
        'district': 'Wayanad',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UniversalProfileCard(
                rawProfileData: cardRawData,
              ),
            ),
          ),
        ),
      );

      // Verify combined Tharavadu and sub-name are rendered in subtitle
      expect(find.textContaining('പുച്ചേരി ചായമിൽ'), findsOneWidget);

      // Test UniversalProfileCard with sub_tharavad in rawProfileData
      final cardRawData2 = {
        'id': 'test-card-2',
        'full_name': 'അനന്തു',
        'age': 26,
        'taravad': 'പുച്ചേരി',
        'sub_tharavad': 'ചായമിൽ',
        'district': 'Wayanad',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UniversalProfileCard(
                rawProfileData: cardRawData2,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('പുച്ചേരി ചായമിൽ'), findsOneWidget);

      // Test UniversalProfileCard with UserProfile model and subName / subTharavad
      final profileObj = UserProfileSerialization.fromMap({
        'id': 'test-card-3',
        'full_name': 'ശ്രീജിത്ത്',
        'age': 27,
        'mother_tharavadu': 'പുച്ചേരി',
        'sub_name': 'ചായമിൽ',
        'region': 'Wayanad',
        'verification_status': 'approved',
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UniversalProfileCard(
                profile: profileObj,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('പുച്ചേരി ചായമിൽ'), findsOneWidget);

      // Verify UserLineageDetails stores and exposes motherSubTharavad & fatherSubTharavad cleanly
      final lineageMap = {
        'mother_tharavadu': 'പുച്ചേരി',
        'sub_name': 'ചായമിൽ',
        'father_tharavadu': 'നെല്ലേരി',
        'father_sub_tharavad': 'മറാടി',
        'house_name': 'alakkamuttam',
      };
      final lineage = UserLineageDetails.fromMap(lineageMap);
      expect(lineage.motherSubTharavad, 'ചായമിൽ');
      expect(lineage.fatherSubTharavad, 'മറാടി');
      expect(lineage.motherTharavadu, equals('പുച്ചേരി'));
      expect(lineage.fatherTharavadu, equals('നെല്ലേരി'));
      expect(lineage.motherTharavadu, isNot(contains('alakkamuttam')));

      // Test ProfileFamilyWidget displays Main Tharavadu and sub-names
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileFamilyWidget(
                profile: profileObj,
                isGuest: false,
                isUnlocked: true,
                onWatchAdToUnlock: () {},
                onUpgrade: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('പുച്ചേരി ചായമിൽ'), findsWidgets);

      // Verify ClanDisplayWidget.resolveClanName automatically resolves canonical subName
      final resolvedClan = ClanDisplayWidget.resolveClanName(rawName: 'പുച്ചേരി');
      expect(resolvedClan, equals('പുച്ചേരി ചായമിൽ'));

      // Verify ProfileHeaderWidget does not display Tharavad in the header
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileHeaderWidget(
                profile: profileObj,
                me: null,
                isShortlisted: false,
                onToggleShortlist: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('പുച്ചേരി ചായമിൽ'), findsNothing);
      expect(find.textContaining('ശാഖ:'), findsNothing);
    });
  });
}

