import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kurichiyar_matrimony/services/cashfree_payment_service.dart';
import 'package:kurichiyar_matrimony/features/premium_packages/cashfree_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: ".env");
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

    test('createOrder handles successful proxy API response', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        if (request.url.path.contains('create-cashfree-order')) {
          final reqBody = jsonDecode(request.body) as Map<String, dynamic>;
          expect(reqBody['amount'], 51.0);
          expect(reqBody['userId'], 'user_test_456');

          return http.Response(
            jsonEncode({
              'payment_session_id': 'session_mock_123456',
              'order_id': reqBody['orderId'],
              'order_status': 'ACTIVE',
              'payment_link': 'https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=session_mock_123456',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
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
      expect(orderData['order_id'], 'FT_TEST_001');
      expect(orderData['checkout_url'], isNotEmpty);
      expect(service.lastError, isNull);
    });

    test('createOrder captures error when server returns failure status', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': 'Cashfree credentials expired or invalid.',
          }),
          400,
          headers: {'content-type': 'application/json'},
        );
      });

      final orderData = await service.createOrder(
        customerId: 'user_error_test',
        customerPhone: '9876543210',
        orderAmount: 100.0,
      );

      expect(orderData, isNull);
      expect(service.lastError, contains('credentials expired or invalid'));
    });

    test('verifyOrderStatus returns true when status is PAID or SUCCESS', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        if (request.url.path.contains('verify-cashfree-order')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'isPaid': true,
              'order_status': 'PAID',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{"order_status": "PAID"}', 200);
      });

      final isPaid = await service.verifyOrderStatus('FT_TEST_001', 'user_123');
      expect(isPaid, isTrue);
    });

    test('verifyOrderStatus returns false when order is not paid', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        if (request.url.path.contains('verify-cashfree-order')) {
          return http.Response(
            jsonEncode({
              'success': false,
              'isPaid': false,
              'message': 'Order status is ACTIVE',
            }),
            400,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{"order_status": "ACTIVE"}', 200);
      });

      final isPaid = await service.verifyOrderStatus('FT_TEST_002', 'user_123');
      expect(isPaid, isFalse);
    });

    test('Backward compatibility: CashfreePaymentService delegates to PaymentService', () async {
      final service = PaymentService.instance;
      service.httpClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'isPaid': true,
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
          jsonEncode({'error': 'Payment service temporarily unavailable'}),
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
                      purpose: 'Kinship Scanner Access',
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
        if (request.url.path.contains('create-cashfree-order')) {
          // Backend overrides client amount 1.0 to 51.0
          return http.Response(
            jsonEncode({
              'payment_session_id': 'session_tamper_prevented',
              'order_id': 'ORD_SECURE_001',
              'order_status': 'ACTIVE',
              'enforced_amount': 51.0,
              'order_amount': 51.0,
              'plan_name': 'Family Tree Lifetime Access',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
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
