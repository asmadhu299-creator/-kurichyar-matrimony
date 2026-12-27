import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kurichiyar_matrimony/core/services/cloud_functions_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('notification requests require an authenticated user', () async {
    var sent = false;
    final service = CloudFunctionsService.instance;
    service.httpClient = MockClient((request) async {
      sent = true;
      return http.Response('{}', 200);
    });
    addTearDown(() => service.httpClient = null);
    await expectLater(
      service.sendMemberNotification(type: 'interest', targetId: 'recipient'),
      throwsStateError,
    );
    expect(sent, isFalse);
  });
}
