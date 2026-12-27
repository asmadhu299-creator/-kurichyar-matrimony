import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/paywall_membership_store.dart';
import 'package:kurichiyar_matrimony/services/cashfree_payment_service.dart';
import 'package:kurichiyar_matrimony/features/premium_packages/cashfree_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  setUp(() {
    final service = PaymentService.instance;
    service.authTokenProvider = () async => 'mock_firebase_id_token';
    service.projectIdOverride = 'kurichya-matrimony';
    service.authUidOverride = 'user_test_456';
    service.authEmailOverride = 'test@example.com';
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

  group('Centralized Payment Service Tests', () {
    test('PaymentParams correctly initializes with default and custom values', () {
      final params = PaymentParams(
        amount: 99.0,
        purpose: 'Matrimony Gold Plan',
        userId: 'user_123',
        customerName: 'Kavitha Nair',
        customerPhone: '+91 98765 43210',
        customerEmail: 'kavitha@example.com',
        orderIdPrefix: 'SUB_GOLD',
        planTier: 'Gold',
        durationMonths: 6,
        showLoadingModal: true,
        showSuccessDialog: false,
      );

      expect(params.amount, 99.0);
      expect(params.purpose, 'Matrimony Gold Plan');
      expect(params.userId, 'user_123');
      expect(params.customerName, 'Kavitha Nair');
      expect(params.customerPhone, '+91 98765 43210');
      expect(params.customerEmail, 'kavitha@example.com');
      expect(params.orderIdPrefix, 'SUB_GOLD');
      expect(params.planTier, 'Gold');
      expect(params.durationMonths, 6);
      expect(params.showLoadingModal, isTrue);
      expect(params.showSuccessDialog, isFalse);
      expect(params.showFailureSnackbar, isTrue);
    });

    test('PaymentResult factories construct valid success, failure, and cancelled instances', () {
      final successResult = PaymentResult.success(
        orderId: 'ORDER_1001',
        amount: 51.0,
        purpose: 'Family Tree Lifetime Access',
        transactionId: 'TXN_999',
        rawResponse: {'payment_status': 'PAID'},
      );
      expect(successResult.isSuccess, isTrue);
      expect(successResult.orderId, 'ORDER_1001');
      expect(successResult.amount, 51.0);
      expect(successResult.purpose, 'Family Tree Lifetime Access');
      expect(successResult.transactionId, 'TXN_999');
      expect(successResult.errorMessage, isNull);

      final failureResult = PaymentResult.failure(
        orderId: 'ORDER_1002',
        amount: 49.0,
        purpose: 'Contact Details Unlock',
        errorMessage: 'Insufficient account balance',
      );
      expect(failureResult.isSuccess, isFalse);
      expect(failureResult.orderId, 'ORDER_1002');
      expect(failureResult.amount, 49.0);
      expect(failureResult.errorMessage, 'Insufficient account balance');

      final cancelledResult = PaymentResult.cancelled(
        orderId: 'ORDER_1003',
        amount: 200.0,
        purpose: '3D Coin Slot Booking',
      );
      expect(cancelledResult.isSuccess, isFalse);
      expect(cancelledResult.orderId, 'ORDER_1003');
      expect(cancelledResult.errorMessage, contains('cancelled'));
    });

    test('PaymentService is a singleton accessible via .instance or constructor', () {
      final instance1 = PaymentService();
      final instance2 = PaymentService.instance;
      expect(identical(instance1, instance2), isTrue);
    });

    test('resolveProductId maps all checkout products accurately without collisions', () {
      expect(
        PaymentService.resolveProductId(
          planName: '3D Coin FRONT Slot (7 Days)',
          tierName: 'COIN_SLOT',
        ),
        'coin_slot',
      );
      expect(
        PaymentService.resolveProductId(
          planName: 'Community Membership',
          tierName: 'membership',
        ),
        'membership',
      );
      expect(
        PaymentService.resolveProductId(
          planName: '1 Year Ad-Free Guest Pass + Moiety Checker',
          tierName: 'GuestPass99',
        ),
        'guest_pass',
      );
      expect(
        PaymentService.resolveProductId(
          planName: '1 Year Moiety Checker Pass',
          tierName: 'MoietyPass',
        ),
        'compatibility_pass',
      );
      expect(
        PaymentService.resolveProductId(planName: 'Family Tree Lifetime Access'),
        'family_tree',
      );
      expect(
        PaymentService.resolveProductId(planName: 'Kinship Scan Lifetime Access'),
        'kinship_scan',
      );
      expect(
        PaymentService.resolveProductId(planName: 'Till Marriage Plan', tierName: 'platinum'),
        'lifetime',
      );
      expect(
        PaymentService.resolveProductId(planName: 'Kurichiyar Matrimony Registration Fee'),
        'registration_fee',
      );
      expect(
        PaymentService.resolveProductId(planName: 'Contact Unlock (Target: user_2)'),
        'contact_unlock',
      );
    });

    test('PaywallMembershipStore payload uses ₹99 GuestPass99 details', () {
      final payload = PaywallMembershipStore.buildPayload(
        userId: 'uid_1',
        orderId: 'KM_GUEST99_1',
        name: 'Test Member',
        phone: '9876543210',
        normalizedEmail: 'test@example.com',
        paymentStatus: 'INITIATED',
      );
      expect(payload['amount'], 99);
      expect(payload['plan_tier'], 'GuestPass99');
      expect(payload['payment_status'], 'INITIATED');
      expect(payload['webhook_verified'], isFalse);
    });

    test('createOrder calls Firebase createCashfreeOrder with Bearer auth and product_id', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://us-central1-kurichya-matrimony.cloudfunctions.net/createCashfreeOrder',
        );
        expect(request.headers['Authorization'], 'Bearer mock_firebase_id_token');
        final reqBody = jsonDecode(request.body) as Map<String, dynamic>;
        expect(reqBody['product_id'], 'family_tree');
        expect(reqBody['order_amount'], 51.0);
        expect(reqBody.containsKey('secretKey'), isFalse);
        expect(reqBody.containsKey('appId'), isFalse);

        return http.Response(
          jsonEncode({
            'payment_session_id': 'session_mock_123456',
            'order_id': 'KYM_SERVER_001',
            'order_amount': 51.0,
            'enforced_amount': 51.0,
            'order_currency': 'INR',
            'environment': 'SANDBOX',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final orderData = await service.createOrder(
        customerId: 'user_test_456',
        customerPhone: '9876543210',
        orderAmount: 51.0,
        orderId: 'FT_TEST_001',
        planName: 'Family Tree Lifetime Access',
      );

      expect(orderData, isNotNull);
      expect(orderData!['payment_session_id'], 'session_mock_123456');
      expect(orderData['order_id'], 'KYM_SERVER_001');
      expect(orderData['environment'], 'SANDBOX');
      expect(service.lastError, isNull);
    });

    test('createOrder captures error when Firebase function returns failure status', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': 'ORDER_CREATION_FAILED',
            'message': 'Cashfree credentials expired or invalid.',
          }),
          502,
          headers: {'content-type': 'application/json'},
        );
      });

      final orderData = await service.createOrder(
        customerId: 'user_error_test',
        customerPhone: '9876543210',
        orderAmount: 51.0,
        planName: 'Family Tree Lifetime Access',
      );

      expect(orderData, isNull);
      expect(service.lastError, contains('credentials expired or invalid'));
    });

    test('verifyOrderStatus returns true only when server reports PAID and isPaid', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://us-central1-kurichya-matrimony.cloudfunctions.net/verifyCashfreeOrder',
        );
        expect(request.headers['Authorization'], 'Bearer mock_firebase_id_token');
        return http.Response(
          jsonEncode({
            'success': true,
            'isPaid': true,
            'status': 'PAID',
            'order_id': 'KYM_SERVER_001',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final isPaid = await service.verifyOrderStatus('KYM_SERVER_001', 'user_123');
      expect(isPaid, isTrue);
    });

    test('verifyOrderStatus returns false when order is still pending', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'isPaid': false,
            'status': 'PENDING',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final isPaid = await service.verifyOrderStatus('KYM_PENDING_002', 'user_123');
      expect(isPaid, isFalse);
    });

    test('issueRefund calls Firebase refundCashfreeOrder with Bearer auth and no client secrets', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://us-central1-kurichya-matrimony.cloudfunctions.net/refundCashfreeOrder',
        );
        expect(request.headers['Authorization'], 'Bearer mock_firebase_id_token');
        expect(request.headers.containsKey('x-client-secret'), isFalse);
        expect(request.headers.containsKey('x-client-id'), isFalse);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['order_id'], 'KYM_PAID_001');
        expect(body['refund_amount'], 51.0);
        return http.Response(
          jsonEncode({'success': true, 'refund_id': 'refund_KYM_PAID_001'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final refunded = await service.issueRefund(
        orderId: 'KYM_PAID_001',
        refundAmount: 51.0,
        refundNote: 'Test refund',
      );
      expect(refunded, isTrue);
      expect(service.lastError, isNull);
    });

    test('Backward compatibility: CashfreePaymentService delegates to PaymentService', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'isPaid': true,
            'status': 'PAID',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final legacyService = CashfreePaymentService();
      final verified = await legacyService.verifyOrderStatus('LEGACY_ORDER_123');
      expect(verified, isTrue);
    });

    test('Backward compatibility: CashfreeService instance and delegate initialized', () async {
      final legacyCashfree = CashfreeService();
      expect(legacyCashfree, isNotNull);
    });

    testWidgets('startPayment handles order failure and triggers onFailure callback', (tester) async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': 'ORDER_CREATION_FAILED',
            'message': 'Payment service temporarily unavailable',
          }),
          503,
          headers: {'content-type': 'application/json'},
        );
      });

      String? caughtError;
      PaymentResult? capturedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () async {
                    capturedResult = await service.startPayment(
                      context: context,
                      amount: 51.0,
                      purpose: 'Kinship Scan Lifetime Access',
                      userId: 'test_user_777',
                      showLoadingModal: false,
                      showFailureSnackbar: false,
                      onFailure: (err) {
                        caughtError = err;
                      },
                    );
                  },
                  child: const Text('Pay ₹51'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pay ₹51'));
      await tester.pumpAndSettle();

      expect(caughtError, isNotNull);
      expect(caughtError, contains('Payment service temporarily unavailable'));
      expect(capturedResult, isNotNull);
      expect(capturedResult!.isSuccess, isFalse);
      expect(capturedResult!.errorMessage, contains('Payment service temporarily unavailable'));
    });

    test('Security: createOrder respects backend enforced amount to prevent price tampering', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        // Backend overrides client amount 1.0 to 51.0
        return http.Response(
          jsonEncode({
            'payment_session_id': 'session_tamper_prevented',
            'order_id': 'ORD_SECURE_001',
            'enforced_amount': 51.0,
            'order_amount': 51.0,
            'environment': 'SANDBOX',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      // Client attempts to pass amount: 1.0 (tampering)
      final orderData = await service.createOrder(
        customerId: 'user_tamperer',
        customerPhone: '9876543210',
        orderAmount: 1.0,
        planName: 'Family Tree Lifetime Access',
      );

      expect(orderData, isNotNull);
      expect(orderData!['enforced_amount'], 51.0);
      expect(orderData['payment_session_id'], 'session_tamper_prevented');
    });
  });
}
