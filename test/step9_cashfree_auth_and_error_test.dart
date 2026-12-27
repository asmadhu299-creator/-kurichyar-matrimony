import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kurichiyar_matrimony/core/services/cashfree_payment_helper.dart';
import 'package:kurichiyar_matrimony/core/services/payment_service.dart';
import 'package:kurichiyar_matrimony/features/registration/registration_paywall_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  setUp(() {
    final service = PaymentService.instance;
    service.authTokenProvider = () async => 'mock_firebase_id_token';
    service.projectIdOverride = 'kurichya-matrimony';
    service.authUidOverride = 'reg_user_001';
    service.authEmailOverride = 'reg@example.com';
    service.lastError = null;
    service.lastDebugDetail = null;
  });

  tearDown(() {
    final service = PaymentService.instance;
    service.httpClient = null;
    service.authTokenProvider = null;
    service.projectIdOverride = null;
    service.authUidOverride = null;
    service.authEmailOverride = null;
    service.lastError = null;
    service.lastDebugDetail = null;
  });

  group('CashfreePaymentHelper & Firebase Function Error Tests', () {
    test('resolveIsProduction detects TEST vs PROD prefix mismatches safely', () {
      expect(
        CashfreePaymentHelper.resolveIsProduction(
          envSetting: 'PRODUCTION',
          appId: 'TEST123456',
          secretKey: 'cfsk_ma_test_abc',
        ),
        isFalse,
      );
      expect(
        CashfreePaymentHelper.resolveIsProduction(
          envSetting: 'test',
          appId: '999888777',
          secretKey: 'cfsk_ma_prod_xyz',
        ),
        isTrue,
      );
      expect(
        CashfreePaymentHelper.resolveIsProduction(
          explicitIsProduction: true,
          envSetting: 'test',
          appId: 'TEST123456',
          secretKey: 'cfsk_ma_test_abc',
        ),
        isTrue,
      );
    });

    test('redactConfigDiagnostic never exposes secret keys or full app IDs', () {
      final redacted = CashfreePaymentHelper.redactConfigDiagnostic(
        envSetting: 'test',
        appId: 'TEST_SECRET_APP_ID_VALUE',
        secretKey: 'cfsk_ma_test_super_secret_key_value',
        isProd: false,
      );
      expect(redacted, contains('stage=SANDBOX'));
      expect(redacted, isNot(contains('TEST_SECRET_APP_ID_VALUE')));
      expect(redacted, isNot(contains('cfsk_ma_test_super_secret_key_value')));
    });

    test('resolveOrderIsProduction honors backend order environment first', () {
      expect(
        CashfreePaymentHelper.resolveOrderIsProduction(
          {'environment': 'PRODUCTION'},
          fallbackIsProduction: false,
        ),
        isTrue,
      );
      expect(
        CashfreePaymentHelper.resolveOrderIsProduction(
          {'environment': 'SANDBOX'},
          fallbackIsProduction: true,
        ),
        isFalse,
      );
    });

    test('toMalayalamErrorMessage stays user-friendly with zero technical debug clutter', () {
      final msg = CashfreePaymentHelper.toMalayalamErrorMessage(
        'authentication Failed',
        debugDetail: 'Proxy | HTTP 200 ; Direct SANDBOX | HTTP 401',
      );
      expect(msg, contains('ഓൺലൈൻ പേയ്‌മെന്റ് സേവനം ഇപ്പോൾ ലഭ്യമല്ല'));
      expect(msg, contains('സൗജന്യ രജിസ്ട്രേഷൻ തുടരാവുന്നതാണ്'));
      expect(msg, isNot(contains('[Debug:')));
      expect(msg, isNot(contains('HTTP 401')));
      expect(msg.toLowerCase(), isNot(contains('authentication failed')));
    });

    test('createOrder keeps secretKey/appId out of Firebase function payload & never falls back client-side', () async {
      final service = PaymentService.instance;
      Map<String, dynamic>? sentBody;
      int callCount = 0;

      service.httpClient = MockClient((request) async {
        callCount++;
        expect(
          request.url.toString(),
          'https://us-central1-kurichya-matrimony.cloudfunctions.net/createCashfreeOrder',
        );
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'error': 'ORDER_CREATION_FAILED',
            'status_code': 401,
            'message': 'authentication Failed',
          }),
          502,
          headers: {'content-type': 'application/json'},
        );
      });

      final res = await service.createOrder(
        customerId: 'reg_user_001',
        customerPhone: '9876543210',
        orderAmount: 100.0,
        orderId: 'REG_FEE_TEST',
        planName: 'Kurichiyar Matrimony Registration Fee',
      );

      expect(res, isNull);
      expect(callCount, 1);
      expect(sentBody, isNotNull);
      expect(sentBody!['product_id'], 'registration_fee');
      expect(sentBody!.containsKey('secretKey'), isFalse);
      expect(sentBody!.containsKey('appId'), isFalse);
      expect(sentBody!.containsKey('environment'), isFalse);
      expect(service.lastError, contains('authentication Failed'));
      expect(service.lastDebugDetail, contains('HTTP 502'));
    });

    test('createOrder reports PAYMENTS_NOT_CONFIGURED clearly', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'PAYMENTS_NOT_CONFIGURED'}),
          503,
          headers: {'content-type': 'application/json'},
        );
      });

      final res = await service.createOrder(
        customerId: 'reg_user_001',
        customerPhone: '9876543210',
        orderAmount: 100.0,
        planName: 'Kurichiyar Matrimony Registration Fee',
      );

      expect(res, isNull);
      expect(service.lastError, contains('API Keys missing on backend'));
    });

    testWidgets('startPayment shows clean Malayalam user banner without [Debug: ...] or raw HTTP codes', (tester) async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': 'ORDER_CREATION_FAILED',
            'message': 'authentication Failed',
          }),
          502,
          headers: {'content-type': 'application/json'},
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  await service.startPayment(
                    context: context,
                    amount: 100.0,
                    purpose: 'Registration Privacy Fee',
                    userId: 'reg_user_001',
                    showLoadingModal: false,
                    showFailureSnackbar: true,
                  );
                },
                child: const Text('Pay ₹100'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pay ₹100'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('ഓൺലൈൻ പേയ്‌മെന്റ് സേവനം ഇപ്പോൾ ലഭ്യമല്ല'), findsOneWidget);
      expect(find.textContaining('[Debug:'), findsNothing);
      expect(find.textContaining('authentication_error'), findsNothing);
      expect(find.textContaining('HTTP 502'), findsNothing);
      expect(find.text('authentication Failed'), findsNothing);
    });

    testWidgets('RegistrationPaywallSheet renders without overflow on 320px screen', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RegistrationPaywallSheet(onPaymentVerified: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('കുറിച്ച്യർ മാട്രിമോണി ലൈഫ് ടൈം രജിസ്ട്രേഷൻ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
