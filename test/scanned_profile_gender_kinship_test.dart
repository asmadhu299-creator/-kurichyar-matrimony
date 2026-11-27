import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';
import 'package:kurichiyar_matrimony/screens/scan_result_screen.dart';
import 'package:kurichiyar_matrimony/core/services/kinship_service.dart';
import 'package:kurichiyar_matrimony/core/services/kinship_match_resolver.dart';
import 'package:kurichiyar_matrimony/widgets/profile/kinship_result_card_widget.dart';

void main() {
  group('Scanned Profile Gender Check & Kinship Address Rules', () {
    test('ഘട്ടം 1 & 2: സ്കാൻ ചെയ്ത പ്രൊഫൈൽ പെൺകുട്ടി (Female) ആണെങ്കിൽ മുറപ്പെണ്ണ് എന്ന് ഔട്ട്പുട്ട് നൽകുന്നു', () {
      final scannedFemale = PersonModel(
        id: 'scanned_f_1',
        name: 'കവിത',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
      );

      final maleUser = PersonModel(
        id: 'user_m_1',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedFemale,
        currentUser: maleUser,
      );

      // ഘട്ടം 2 ഉറപ്പുവരുത്തുന്നു
      expect(result['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(result['youCallTarget'], equals('മുറപ്പെണ്ണ്'));
    });

    test('ഘട്ടം 1 & 2: സ്കാൻ ചെയ്ത പ്രൊഫൈൽ ആൺകുട്ടി (Male) ആണെങ്കിൽ അളിയൻ എന്ന് ഔട്ട്പുട്ട് നൽകുന്നു', () {
      final scannedMale = PersonModel(
        id: 'scanned_m_1',
        name: 'വിപിൻ',
        gender: 'male',
        tharavadu: 'നെല്ലിയമ്പം',
        moiety: 'ബന്ധു',
      );

      final maleUser = PersonModel(
        id: 'user_m_1',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedMale,
        currentUser: maleUser,
      );

      // ഘട്ടം 2 ഉറപ്പുവരുത്തുന്നു
      expect(result['callTargetAs'], equals('അളിയൻ'));
      expect(result['youCallTarget'], equals('അളിയൻ'));
    });

    test('ഘട്ടം 3 (Reverse Display): പെൺകുട്ടി യൂസർ പെൺകുട്ടിയെ സ്കാൻ ചെയ്യുമ്പോൾ തിരിച്ച് വിളിപ്പേര് നാത്തൂൻ ആകുന്നു', () {
      final scannedFemale = PersonModel(
        id: 'scanned_f_2',
        name: 'അശ്വതി',
        gender: 'female',
        tharavadu: 'കണിയാമ്പറ്റ',
        moiety: 'ബന്ധു',
      );

      final femaleUser = PersonModel(
        id: 'user_f_1',
        name: 'രമ്യ',
        gender: 'female',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedFemale,
        currentUser: femaleUser,
      );

      // ഞങ്ങൾ വിളിക്കേണ്ടത്: മുറപ്പെണ്ണ്
      expect(result['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      // അവർ തിരിച്ച് വിളിക്കേണ്ടത്: നാത്തൂൻ (പെൺകുട്ടിയാണെങ്കിൽ 'നാത്തൂൻ')
      expect(result['targetCallsUserAs'], equals('നാത്തൂൻ'));
      expect(result['targetCallsYou'], equals('നാത്തൂൻ'));
    });

    test('ഘട്ടം 3 (Reverse Display): പെൺകുട്ടി യൂസർ ആൺകുട്ടിയെ സ്കാൻ ചെയ്യുമ്പോൾ തിരിച്ച് വിളിപ്പേര് മുറപ്പെണ്ണ് ആകുന്നു', () {
      final scannedMale = PersonModel(
        id: 'scanned_m_2',
        name: 'മനോജ്',
        gender: 'male',
        tharavadu: 'നെല്ലിയമ്പം',
        moiety: 'ബന്ധു',
      );

      final femaleUser = PersonModel(
        id: 'user_f_1',
        name: 'രമ്യ',
        gender: 'female',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedMale,
        currentUser: femaleUser,
      );

      // ഞങ്ങൾ വിളിക്കേണ്ടത്: അളിയൻ
      expect(result['callTargetAs'], equals('അളിയൻ'));
      // ആൺകുട്ടി പെൺകുട്ടി യൂസറെ തിരിച്ച് വിളിക്കേണ്ടത്: മുറപ്പെണ്ണ്
      expect(result['targetCallsUserAs'], equals('മുറപ്പെണ്ണ്'));
    });

    test('ഘട്ടം 3 (Reverse Display): ആൺകുട്ടി യൂസർ പെൺകുട്ടിയെ സ്കാൻ ചെയ്യുമ്പോൾ പ്രായ സീനിയോറിറ്റി അനുസരിച്ച് ചേട്ടൻ ആകുന്നു', () {
      final scannedFemale = PersonModel(
        id: 'scanned_f_3',
        name: 'ശ്രുതി',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
        birthYear: 2000,
      );

      final maleUser = PersonModel(
        id: 'user_m_2',
        name: 'കിരൺ',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
        birthYear: 1996,
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedFemale,
        currentUser: maleUser,
      );

      // ഞങ്ങൾ വിളിക്കേണ്ടത്: മുറപ്പെണ്ണ്
      expect(result['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      // പെൺകുട്ടി മുതിർന്ന ആൺകുട്ടി യൂസറെ തിരിച്ച് വിളിക്കേണ്ടത്: ചേട്ടൻ
      expect(result['targetCallsUserAs'], equals('ചേട്ടൻ'));
    });

    test('ഇരുവശ കിൻഷിപ്പ് നിയമം (Bidirectional): പെൺകുട്ടി മുതിർന്നതാണെങ്കിൽ ഏടത്തി എന്നും തിരിച്ച് മുറിച്ചെറുക്കൻ എന്നും വിളിക്കുന്നു', () {
      final olderFemale = PersonModel(
        id: 'scanned_f_older',
        name: 'കവിത',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
        birthYear: 1994,
      );

      final youngerMaleUser = PersonModel(
        id: 'user_m_younger',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
        birthYear: 1998,
      );

      // 1. ആൺകുട്ടി പ്രൊഫൈൽ കാണുമ്പോൾ (Male viewing older female)
      final maleViewingOlderFemale = KinshipResolver.resolveKinship(
        user: youngerMaleUser,
        target: olderFemale,
      );
      expect(maleViewingOlderFemale['callTargetAs'], equals('ഏടത്തി'));
      expect(maleViewingOlderFemale['targetCallsUserAs'], equals('മുറിച്ചെറുക്കൻ'));

      // 2. പെൺകുട്ടി തിരിച്ച് പ്രൊഫൈൽ കാണുമ്പോൾ (Older female viewing younger male)
      final femaleViewingYoungerMale = KinshipResolver.resolveKinship(
        user: olderFemale,
        target: youngerMaleUser,
      );
      expect(femaleViewingYoungerMale['callTargetAs'], equals('മുറിച്ചെറുക്കൻ'));
      expect(femaleViewingYoungerMale['targetCallsUserAs'], equals('ഏടത്തി'));
    });

    test('ഇരുവശ കിൻഷിപ്പ് നിയമം (Bidirectional): ആൺകുട്ടി മുതിർന്നതാണെങ്കിൽ മുറപ്പെണ്ണ് എന്നും തിരിച്ച് ചേട്ടൻ എന്നും വിളിക്കുന്നു', () {
      final youngerFemale = PersonModel(
        id: 'scanned_f_younger',
        name: 'അശ്വതി',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
        birthYear: 2001,
      );

      final olderMaleUser = PersonModel(
        id: 'user_m_older',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
        birthYear: 1995,
      );

      // 1. മുതിർന്ന ആൺകുട്ടി ഇളയ പെൺകുട്ടിയെ കാണുമ്പോൾ
      final maleViewingYoungerFemale = KinshipResolver.resolveKinship(
        user: olderMaleUser,
        target: youngerFemale,
      );
      expect(maleViewingYoungerFemale['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(maleViewingYoungerFemale['targetCallsUserAs'], equals('ചേട്ടൻ'));

      // 2. ഇളയ പെൺകുട്ടി മുതിർന്ന ആൺകുട്ടിയെ തിരിച്ച് കാണുമ്പോൾ
      final femaleViewingOlderMale = KinshipResolver.resolveKinship(
        user: youngerFemale,
        target: olderMaleUser,
      );
      expect(femaleViewingOlderMale['callTargetAs'], equals('ചേട്ടൻ'));
      expect(femaleViewingOlderMale['targetCallsUserAs'], equals('മുറപ്പെണ്ണ്'));
    });

    test('ഘട്ടം 3 (Reverse Display): ആൺകുട്ടി യൂസർ ആൺകുട്ടിയെ സ്കാൻ ചെയ്യുമ്പോൾ തിരിച്ച് വിളിപ്പേര് അളിയൻ ആകുന്നു', () {
      final scannedMale = PersonModel(
        id: 'scanned_m_3',
        name: 'അനൂപ്',
        gender: 'male',
        tharavadu: 'നെല്ലിയമ്പം',
        moiety: 'ബന്ധു',
      );

      final maleUser = PersonModel(
        id: 'user_m_3',
        name: 'കിരൺ',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final result = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: scannedMale,
        currentUser: maleUser,
      );

      // ഞങ്ങൾ വിളിക്കേണ്ടത്: അളിയൻ
      expect(result['callTargetAs'], equals('അളിയൻ'));
      // ആൺകുട്ടി ആൺകുട്ടി യൂസറെ തിരിച്ച് വിളിക്കേണ്ടത്: അളിയൻ
      expect(result['targetCallsUserAs'], equals('അളിയൻ'));
    });

    test('KinshipResolver ബാന്ധവ തറവാട് ഇണക്കങ്ങളിലും മുറപ്പെണ്ണ് & അളിയൻ കൃത്യമായി തിരിച്ചുനൽകുന്നു', () {
      final maleUser = PersonModel(
        id: 'user_m_1',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final scannedFemale = PersonModel(
        id: 'scanned_f_1',
        name: 'കവിത',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
      );

      final result = KinshipResolver.resolveKinship(
        user: maleUser,
        target: scannedFemale,
      );

      expect(result['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(result['targetCallsUserAs'], equals('ചേട്ടൻ'));

      final femaleUser = PersonModel(
        id: 'user_f_1',
        name: 'രമ്യ',
        gender: 'female',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
      );

      final femaleResult = KinshipResolver.resolveKinship(
        user: femaleUser,
        target: scannedFemale,
      );

      expect(femaleResult['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(femaleResult['targetCallsUserAs'], equals('നാത്തൂൻ'));
    });

    test('KinshipMatchResolver Cross-Cousin / Bandhu Match ആചാരപരമായ വിളിപ്പേരുകൾ നൽകുന്നു', () {
      // 1. Male User -> Female Target (ഇളയ പെൺകുട്ടി, പേര് നൽകുമ്പോൾ)
      final maleToYoungerFemale = KinshipMatchResolver.resolveKinship(
        userGender: 'male',
        targetGender: 'female',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
        targetName: 'മായ',
      );

      expect(maleToYoungerFemale.relationshipMalayalam, equals('മായ'));
      expect(maleToYoungerFemale.isCrossCousinMatch, isTrue);
      expect(maleToYoungerFemale.description, equals('രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി (മായ).'));

      // 2. Male User -> Older Female Target (മൂത്തതാണെങ്കിൽ ഏടത്തി)
      final maleToOlderFemale = KinshipMatchResolver.resolveKinship(
        userGender: 'male',
        targetGender: 'female',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
        userAge: 24,
        targetAge: 27,
      );

      expect(maleToOlderFemale.relationshipMalayalam, equals('ഏടത്തി'));
      expect(maleToOlderFemale.isCrossCousinMatch, isTrue);
      expect(maleToOlderFemale.description, equals('രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി (ഏടത്തി).'));

      // 3. Male User -> Female Target (പേരില്ലാത്തപ്പോൾ 'പേര് വിളിക്കാം')
      final maleToFemaleNoName = KinshipMatchResolver.resolveKinship(
        userGender: 'male',
        targetGender: 'female',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
      );

      expect(maleToFemaleNoName.relationshipMalayalam, equals('പേര് വിളിക്കാം'));
      expect(maleToFemaleNoName.isCrossCousinMatch, isTrue);

      // 4. Female User -> Female Target (Cross-Cousin / Bandhu)
      final femaleToFemale = KinshipMatchResolver.resolveKinship(
        userGender: 'female',
        targetGender: 'female',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
        targetName: 'അശ്വതി',
      );

      expect(femaleToFemale.relationshipMalayalam, equals('അശ്വതി'));
      expect(femaleToFemale.isCrossCousinMatch, isFalse);

      // 5. Female User -> Male Target (Cross-Cousin / Bandhu)
      final femaleToMale = KinshipMatchResolver.resolveKinship(
        userGender: 'female',
        targetGender: 'male',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
        userAge: 22,
        targetAge: 26,
      );

      expect(femaleToMale.relationshipMalayalam, equals('ചേട്ടൻ (മുറച്ചെറുക്കൻ)'));
      expect(femaleToMale.subTitleMalayalam, equals('മുറച്ചെറുക്കൻ'));
      expect(femaleToMale.isCrossCousinMatch, isTrue);

      // 6. Male User -> Male Target (Cross-Cousin / Bandhu - അളിയൻ)
      final maleToMale = KinshipMatchResolver.resolveKinship(
        userGender: 'male',
        targetGender: 'male',
        userMaternalClan: 'പലോടൻ',
        targetMaternalClan: 'തൊണ്ടിയിൽ',
        userPaternalClan: 'തൊണ്ടിയിൽ',
        targetPaternalClan: 'പലോടൻ',
        isCommunityMember: true,
        isExtendedBloodRelation: true,
      );

      expect(maleToMale.relationshipMalayalam, equals('അളിയൻ'));
      expect(maleToMale.isCrossCousinMatch, isFalse);
      expect(maleToMale.isExogamyValid, isTrue);
      expect(maleToMale.description, equals('രക്തബന്ധത്തിലുള്ള അളിയൻ.'));
    });

    testWidgets('buildProfileCard പ്രായം UI-ൽ കാണിക്കാതെ പേരും തറവാടും വിളിപ്പേരും മാത്രം റെൻഡർ ചെയ്യുന്നു', (tester) async {
      final cardWidget = ScanResultScreen.buildProfileCard(
        name: 'മായ',
        clan: 'തൊണ്ടിയിൽ',
        relationTitle: 'മുറപ്പെണ്ണ്',
        age: 24, // ബാക്ക്ഗ്രൗണ്ട് ലോജിക്കിന് മാത്രം നൽകിയ പ്രായം
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: cardWidget,
          ),
        ),
      );

      // പേരും തറവാടും വിളിപ്പേരും കൃത്യമായി കാണിക്കുന്നു
      expect(find.text('മായ'), findsOneWidget);
      expect(find.text('തൊണ്ടിയിൽ'), findsOneWidget);
      expect(find.text('വിളിപ്പേര്: മുറപ്പെണ്ണ്'), findsOneWidget);

      // പ്രായമോ ജനനവർഷമോ കാർഡിൽ ഇല്ല എന്ന് ഉറപ്പുവരുത്തുന്നു
      expect(find.textContaining('24'), findsNothing);
      expect(find.textContaining('വയസ്സ്'), findsNothing);
      expect(find.textContaining('ജനനം'), findsNothing);
    });

    testWidgets('KinshipResultCardWidget യൂസർ vs ടാർഗറ്റ് താരതമ്യവും വിളിപ്പേരും പ്രായമില്ലാതെ ഭംഗിയായി കാണിക്കുന്നു', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: KinshipResultCardWidget(
              userName: 'മധുസൂദനൻ',
              userClan: 'പലോടൻ',
              userGender: 'male',
              targetName: 'മായ',
              targetClan: 'തൊണ്ടിയിൽ',
              targetGender: 'female',
              relationshipTitle: 'മുറപ്പെണ്ണ്',
              description: 'രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി (മായ).',
              badgeColor: Colors.green,
            ),
          ),
        ),
      );

      // ടാർഗറ്റ് & യൂസർ വിവരങ്ങൾ
      expect(find.text('മായ'), findsOneWidget);
      expect(find.text('തൊണ്ടിയിൽ'), findsOneWidget);
      expect(find.text('മധുസൂദനൻ'), findsOneWidget);
      expect(find.text('പലോടൻ'), findsOneWidget);

      // വിളിപ്പേരും വിവരണവും
      expect(find.text('വിളിപ്പേര്: മുറപ്പെണ്ണ്'), findsOneWidget);
      expect(find.text('രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി (മായ).'), findsOneWidget);

      // പ്രായം ഒരിടത്തും ഇല്ലെന്ന് ഉറപ്പാക്കുന്നു
      expect(find.textContaining('വയസ്സ്'), findsNothing);
      expect(find.textContaining('ജനനം'), findsNothing);
    });
  });
}

