import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/services/app_check_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppCheckService Security Tests', () {
    test('AppCheckService singleton instance initializes cleanly', () {
      final instance1 = AppCheckService();
      final instance2 = AppCheckService();
      expect(identical(instance1, instance2), isTrue);
    });

    test('AppCheckService.initialize does not crash when Firebase is not initialized', () async {
      // In unit test environment without active Firebase, initialize should handle gracefully
      await expectLater(AppCheckService.initialize(), completes);
    });

    test('getToken returns null when App Check is not activated in unit test environment', () async {
      final token = await AppCheckService.getToken();
      expect(token, isNull);
    });
  });
}
