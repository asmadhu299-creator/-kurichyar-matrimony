import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FirebaseAuthService E.164 Formatting Tests', () {
    test('Formats 10-digit Indian numbers with +91', () {
      expect(FirebaseAuthService.formatE164('9876543210'), '+919876543210');
      expect(FirebaseAuthService.formatE164(' 98765 43210 '), '+919876543210');
      expect(FirebaseAuthService.formatE164('9876-543-210'), '+919876543210');
    });

    test('Strips leading zero from numbers before prepending +91', () {
      expect(FirebaseAuthService.formatE164('09876543210'), '+919876543210');
    });

    test('Preserves already prefixed +91 numbers without duplicating', () {
      expect(FirebaseAuthService.formatE164('+919876543210'), '+919876543210');
      expect(FirebaseAuthService.formatE164('+91 9876543210'), '+919876543210');
    });

    test('Handles 12-digit numbers starting with 91', () {
      expect(FirebaseAuthService.formatE164('919876543210'), '+919876543210');
    });

    test('Handles other international numbers starting with +', () {
      expect(FirebaseAuthService.formatE164('+12025550123'), '+12025550123');
      expect(FirebaseAuthService.formatE164('+447911123456'), '+447911123456');
    });
  });

  group('FirebaseAuthService Error Code Translation Tests', () {
    test('Maps error codes to clear messages', () {
      expect(
        FirebaseAuthService.getReadableErrorMessage(
          ArgumentError('Generic error'),
        ),
        contains('Generic error'),
      );
    });
  });
}
