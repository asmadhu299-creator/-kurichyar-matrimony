import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kurichiyar_matrimony/core/services/cloud_functions_service.dart';
import 'package:kurichiyar_matrimony/core/kinship_validator.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    try {
      await dotenv.load(fileName: ".env");
    } catch (_) {}
  });

  group('CloudFunctionsService Security & Exogamy Tests', () {
    test('Resolves correct Cloud Functions Base URL', () {
      final service = CloudFunctionsService.instance;
      expect(service.baseUrl, isNotEmpty);
      expect(service.baseUrl, startsWith('http'));
    });

    test('Invokes cloud function successfully with 200 response', () async {
      final service = CloudFunctionsService.instance;
      service.httpClient = MockClient((request) async {
        if (request.url.path.contains('validateTharavaduExogamy')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'isValid': true,
              'reason': 'VALID_EXOGAMY',
              'message': 'സാധുവായ കോമ്പിനേഷൻ: വിവാഹബന്ധം അനുവദനീയമാണ്.',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final result = await service.validateTharavaduExogamy(
        fatherCategory: 'Bandhu',
        motherCategory: 'Panthi',
      );

      expect(result['isValid'], isTrue);
      expect(result['reason'], 'VALID_EXOGAMY');
    });

    test('Local fallback strictly blocks same category marriages', () async {
      final service = CloudFunctionsService.instance;
      // Client throws error to trigger local authoritative engine fallback instantly
      service.httpClient = MockClient((request) async {
        throw Exception('Offline simulation');
      });

      final resultSameBandhu = await service.validateTharavaduExogamy(
        fatherCategory: 'Bandhu',
        motherCategory: 'Bandhu',
      );

      expect(resultSameBandhu['isValid'], isFalse);
      expect(resultSameBandhu['reason'], 'BANDHU_BANDHU_RESTRICTED');

      final resultSamePanthi = await service.validateTharavaduExogamy(
        fatherCategory: 'Panthi',
        motherCategory: 'Panthi',
      );

      expect(resultSamePanthi['isValid'], isFalse);
      expect(resultSamePanthi['reason'], 'PANTHI_PANTHI_RESTRICTED');
    });

    test('Local fallback accepts valid cross-moiety marriages', () async {
      final service = CloudFunctionsService.instance;
      service.httpClient = MockClient((request) async {
        throw Exception('Offline simulation');
      });

      final resultCross = await service.validateTharavaduExogamy(
        fatherCategory: 'Bandhu',
        motherCategory: 'Panthi',
      );

      expect(resultCross['isValid'], isTrue);
      expect(resultCross['reason'], 'VALID_EXOGAMY');
    });

    test('Local fallback strictly blocks same mother tharavadu', () async {
      final service = CloudFunctionsService.instance;
      service.httpClient = MockClient((request) async {
        throw Exception('Offline simulation');
      });

      final resultSameTharavadu = await service.validateTharavaduExogamy(
        fatherCategory: 'Bandhu',
        motherCategory: 'Panthi',
        motherTharavaduA: 'Edathana Tharavadu',
        motherTharavaduB: 'edathana tharavadu',
      );

      expect(resultSameTharavadu['isValid'], isFalse);
      expect(resultSameTharavadu['reason'], 'SAME_MOTHER_THARAVADU');
    });

    test('KinshipValidator checkCompatibilitySecure integrates with CloudFunctionsService', () async {
      final profileA = UserProfile(
        id: 'user_a',
        name: 'Groom User',
        gender: Gender.male,
        maritalStatus: MaritalStatus.first,
        age: 28,
        email: 'groom@example.com',
        motherTharavadu: 'Thondarnad Tharavadu',
        motherClanId: 101,
        photoUrl: '',
      );

      final profileB = UserProfile(
        id: 'user_b',
        name: 'Bride User',
        gender: Gender.female,
        maritalStatus: MaritalStatus.first,
        age: 25,
        email: 'bride@example.com',
        motherTharavadu: 'Thondarnad Tharavadu',
        motherClanId: 101,
        photoUrl: '',
      );

      final result = await KinshipValidator.checkCompatibilitySecure(profileA, profileB);
      expect(result, isNotNull);
      expect(result['isValid'], isFalse);
    });

    test('Masked contact fallback correctly masks unauthenticated phones', () async {
      final service = CloudFunctionsService.instance;
      service.httpClient = MockClient((request) async {
        throw Exception('Offline simulation');
      });

      final masked = await service.getMaskedOrUnlockedContact(
        targetUserId: 'target_123',
        fallbackPhone: '+91 8606415174',
      );

      expect(masked, '+91 86*****5174');
    });
  });
}
