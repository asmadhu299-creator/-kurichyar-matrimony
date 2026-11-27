import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/models/person_model.dart';
import 'package:kurichiyar_matrimony/core/services/kinship_service.dart';
import 'package:kurichiyar_matrimony/screens/scan_result_screen.dart';
import 'package:kurichiyar_matrimony/features/dashboard/widgets/edit_profile/admin_request_dialog.dart';

void main() {
  group('Gender Change Admin Request & Kinship Rules', () {
    test('Gender request_type determination handles English and Malayalam terms', () {
      expect(AdminRequestDialog.getRequestType('Gender'), equals('gender_change'));
      expect(AdminRequestDialog.getRequestType('ലിംഗം (Gender)'), equals('gender_change'));
      expect(AdminRequestDialog.getRequestType('ലിംഗം'), equals('gender_change'));
      expect(AdminRequestDialog.getRequestType('Tharavadu / Clan'), equals('tharavadu_change'));
      expect(AdminRequestDialog.getRequestType('തറവാട് (Tharavadu)'), equals('tharavadu_change'));
      expect(AdminRequestDialog.getRequestType('Full Name'), equals('field_change'));
    });

    test('Bidirectional Traditional Kinship: User A (Male) and Relative (Female)', () {
      final maleUserA = PersonModel(
        id: 'user_a',
        name: 'രാജേഷ്',
        gender: 'male',
        tharavadu: 'പലോടൻ',
        moiety: 'പന്തി',
        birthYear: 1996,
      );

      final olderFemaleRelative = PersonModel(
        id: 'rel_older_f',
        name: 'മാലതി',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
        birthYear: 1993,
      );

      final youngerFemaleRelative = PersonModel(
        id: 'rel_younger_f',
        name: 'കവിത',
        gender: 'female',
        tharavadu: 'തൊണ്ടിയിൽ',
        moiety: 'ബന്ധു',
        birthYear: 1999,
      );

      // 1. When female relative is older:
      // From User A's perspective -> address as "ഏടത്തി"
      // From Relative's perspective (viewing User A) -> User A is younger -> address as "മുറിച്ചെറുക്കൻ"
      final olderResult = KinshipResolver.resolveKinship(
        user: maleUserA,
        target: olderFemaleRelative,
      );
      expect(olderResult['callTargetAs'], equals('ഏടത്തി'));
      expect(olderResult['targetCallsUserAs'], equals('മുറിച്ചെറുക്കൻ'));

      // 2. When female relative is younger:
      // From User A's perspective -> address as "മുറപ്പെണ്ണ്"
      // From Relative's perspective (viewing User A) -> User A is older -> address as "ചേട്ടൻ"
      final youngerResult = KinshipResolver.resolveKinship(
        user: maleUserA,
        target: youngerFemaleRelative,
      );
      expect(youngerResult['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(youngerResult['targetCallsUserAs'], equals('ചേട്ടൻ'));

      // 3. ScanResultScreen fallback also produces exact same bidirectional terms
      final scanFallbackOlder = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: olderFemaleRelative,
        currentUser: maleUserA,
      );
      expect(scanFallbackOlder['callTargetAs'], equals('ഏടത്തി'));
      expect(scanFallbackOlder['targetCallsUserAs'], equals('മുറിച്ചെറുക്കൻ'));

      final scanFallbackYounger = ScanResultScreen.resolveScannedGenderAddress(
        scannedPerson: youngerFemaleRelative,
        currentUser: maleUserA,
      );
      expect(scanFallbackYounger['callTargetAs'], equals('മുറപ്പെണ്ണ്'));
      expect(scanFallbackYounger['targetCallsUserAs'], equals('ചേട്ടൻ'));
    });
  });
}

