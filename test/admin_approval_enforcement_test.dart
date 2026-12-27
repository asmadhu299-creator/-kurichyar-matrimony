import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/config/admin_config.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/verification_pending_screen.dart';

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _MockHttpClient();
  }
}

class _MockHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _MockHttpClientRequest();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _MockHttpClientRequest();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientRequest implements HttpClientRequest {
  @override
  HttpHeaders get headers => _MockHttpHeaders();
  @override
  Future<HttpClientResponse> close() async => _MockHttpClientResponse();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  int get contentLength => _kTransparentImage.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_kTransparentImage).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final Uint8List _kTransparentImage = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x74, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HttpOverrides.global = _TestHttpOverrides();
    SharedPreferences.setMockInitialValues({
      'pending_user_id': 'test_pending_uid_123',
    });
  });

  group('Strict Admin Approval Enforcement Tests', () {
    test('UserRegistrationResult correctly enforces approval flags', () {
      // Pending user
      const pendingResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
      );
      expect(pendingResult.isApproved, isFalse);
      expect(pendingResult.isPending, isTrue);
      expect(pendingResult.isRejected, isFalse);

      // Admin review user
      const reviewResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'adminreview',
      );
      expect(reviewResult.isApproved, isFalse);
      expect(reviewResult.isPending, isTrue);

      // Approved user
      const approvedResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
      );
      expect(approvedResult.isApproved, isTrue);
      expect(approvedResult.isPending, isFalse);

      // Live user
      const liveResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'live',
      );
      expect(liveResult.isApproved, isTrue);

      // Verified user
      const verifiedResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'verified',
      );
      expect(verifiedResult.isApproved, isTrue);

      // Rejected user
      const rejectedResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'rejected',
      );
      expect(rejectedResult.isApproved, isFalse);
      expect(rejectedResult.isRejected, isTrue);
    });

    test('Completed registration without admin approval is NOT approved', () {
      // A user who finished form steps ('complete') is NOT admin-approved
      const formFinishedResult = UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        data: {'status': 'complete', 'registration_status': 'complete'},
      );
      expect(formFinishedResult.isApproved, isFalse);
      expect(formFinishedResult.isPending, isTrue);
    });

    test('Super admin identification remains strict and secure', () {
      expect(AdminConfig.isSuperAdmin(phone: '+918129057934'), isTrue);
      expect(AdminConfig.isSuperAdmin(phone: '8129057934'), isTrue);
      expect(AdminConfig.isSuperAdmin(email: 'kurichar8@gmail.com'), isTrue);

      // Regular user cannot claim super admin
      expect(AdminConfig.isSuperAdmin(phone: '+919999999999'), isFalse);
      expect(AdminConfig.isSuperAdmin(email: 'user@example.com'), isFalse);
    });

    testWidgets('VerificationPendingScreen renders awaiting approval text and retains pending UI', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: VerificationPendingScreen(),
        ),
      );

      // Allow initial pump
      await tester.pump(const Duration(milliseconds: 100));

      // Check that pending status text or waiting indicator is present
      expect(find.byType(VerificationPendingScreen), findsOneWidget);
      expect(
        find.textContaining('അംഗീകാരത്തിനായി കാത്തിരിക്കുന്നു')
            .evaluate()
            .isNotEmpty ||
        find.textContaining('അഡ്മിൻ')
            .evaluate()
            .isNotEmpty ||
        find.textContaining('പരിശോധനയിലാണ്')
            .evaluate()
            .isNotEmpty ||
        find.textContaining('Awaiting Admin Approval')
            .evaluate()
            .isNotEmpty,
        isTrue,
      );

      // Unmount the widget so that its repeating AnimationController is disposed cleanly
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
