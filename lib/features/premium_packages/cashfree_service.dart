import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/services/cashfree_payment_helper.dart';
import '../../core/services/payment_service.dart';

export '../../core/services/payment_service.dart';

/// Legacy facade / bridge for [CashfreeService] that delegates all operations to [PaymentService].
class CashfreeService {
  static final CashfreeService _instance = CashfreeService._internal();
  factory CashfreeService() => _instance;
  CashfreeService._internal();

  final PaymentService _paymentService = PaymentService.instance;
  bool _checkoutInFlight = false;

  /// Open checkout with pre-existing session token.
  void openCheckout({
    required String orderId,
    required String paymentSessionId,
    required Function(String) onVerify,
    required Function(dynamic) onError,
  }) {
    _paymentService.openCheckout(
      orderId: orderId,
      paymentSessionId: paymentSessionId,
      onVerify: onVerify,
      onError: onError,
    );
  }

  /// Main method to start subscription checkout (Drop Checkout / Centralized flow).
  Future<void> startPayment({
    required String orderId,
    required double orderAmount,
    required String customerId,
    required String customerPhone,
    required String customerName,
    required String customerEmail,
    required String planName,
    required String tierName,
    required int durationMonths,
    required Function() onSuccess,
    required Function(String) onFailure,
    BuildContext? context,
    bool showSuccessDialog = true,
  }) async {
    if (_checkoutInFlight) {
      onFailure('A payment is already in progress.');
      return;
    }
    _checkoutInFlight = true;
    try {
      await _startPayment(
        orderId: orderId,
        orderAmount: orderAmount,
        customerId: customerId,
        customerPhone: customerPhone,
        customerName: customerName,
        customerEmail: customerEmail,
        planName: planName,
        tierName: tierName,
        durationMonths: durationMonths,
        onSuccess: onSuccess,
        onFailure: onFailure,
        context: context,
        showSuccessDialog: showSuccessDialog,
      );
    } finally {
      _checkoutInFlight = false;
    }
  }

  Future<void> _startPayment({
    required String orderId,
    required double orderAmount,
    required String customerId,
    required String customerPhone,
    required String customerName,
    required String customerEmail,
    required String planName,
    required String tierName,
    required int durationMonths,
    required Function() onSuccess,
    required Function(String) onFailure,
    BuildContext? context,
    bool showSuccessDialog = true,
  }) async {
    // If context is available, leverage the full UI lifecycle of PaymentService
    if (context != null) {
      await _paymentService.processPayment(
        context,
        PaymentParams(
          amount: orderAmount,
          purpose: planName,
          userId: customerId,
          customerName: customerName,
          customerPhone: customerPhone,
          customerEmail: customerEmail,
          orderId: orderId,
          planTier: tierName,
          durationMonths: durationMonths,
          showSuccessDialog: showSuccessDialog,
          onSuccess: (result) => onSuccess(),
          onFailure: (errMsg) => onFailure(errMsg),
          onCancel: () => onFailure('Payment was cancelled.'),
        ),
      );
      return;
    }

    // Direct background order generation & checkout invocation
    try {
      final orderData = await _paymentService.createOrder(
        customerId: customerId,
        customerPhone: customerPhone,
        customerName: customerName,
        customerEmail: customerEmail,
        orderAmount: orderAmount,
        orderId: orderId,
        planName: planName,
        tierName: tierName,
        durationMonths: durationMonths,
      );

      if (orderData == null) {
        onFailure(_paymentService.lastError ?? 'Failed to initialize payment session with server.');
        return;
      }

      final sessionId = (orderData['payment_session_id'] ??
              orderData['paymentSessionId'] ??
              orderData['data']?['payment_session_id'])
          ?.toString()
          .trim();

      if (sessionId == null || sessionId.isEmpty || sessionId == 'null') {
        onFailure('Invalid payment session received from server.');
        return;
      }

      final serverOrderId = (orderData['order_id'] ?? orderId).toString();

      _paymentService.openCheckout(
        orderId: serverOrderId,
        paymentSessionId: sessionId,
        isProduction: CashfreePaymentHelper.resolveOrderIsProduction(orderData),
        onVerify: (verifiedOrderId) async {
          final isPaid = await _paymentService.verifyOrderStatus(serverOrderId, customerId, tierName);
          if (isPaid) {
            await _paymentService.handleDatabaseUpdate(
              customerId,
              serverOrderId,
              planTier: tierName,
              amount: orderAmount,
              purpose: planName,
            );
            onSuccess();
          } else {
            onFailure('Payment completed but verification was unsuccessful.');
          }
        },
        onError: (err) {
          final msg = err.toString();
          onFailure(msg.contains('cancel') ? 'Payment was cancelled.' : msg);
        },
      );
    } catch (e) {
      onFailure('Error initiating payment: $e');
    }
  }

  /// Card Payment method.
  Future<void> startCardPayment({
    required String orderId,
    required double orderAmount,
    required String customerId,
    required String customerPhone,
    required String customerName,
    required String customerEmail,
    required String cardNumber,
    required String cardHolderName,
    required String cardExpiryMonth,
    required String cardExpiryYear,
    required String cardCvv,
    required String planName,
    required String tierName,
    required int durationMonths,
    required Function() onSuccess,
    required Function(String) onFailure,
    BuildContext? context,
    bool showSuccessDialog = true,
  }) async {
    return startPayment(
      orderId: orderId,
      orderAmount: orderAmount,
      customerId: customerId,
      customerPhone: customerPhone,
      customerName: customerName,
      customerEmail: customerEmail,
      planName: planName,
      tierName: tierName,
      durationMonths: durationMonths,
      onSuccess: onSuccess,
      onFailure: onFailure,
      context: context,
      showSuccessDialog: showSuccessDialog,
    );
  }

  /// UPI Payment method.
  Future<void> startUpiPayment({
    required String orderId,
    required double orderAmount,
    required String customerId,
    required String customerPhone,
    required String customerName,
    required String customerEmail,
    required String appName,
    required String planName,
    required String tierName,
    required int durationMonths,
    required Function() onSuccess,
    required Function(String) onFailure,
    BuildContext? context,
    bool showSuccessDialog = true,
  }) async {
    return startPayment(
      orderId: orderId,
      orderAmount: orderAmount,
      customerId: customerId,
      customerPhone: customerPhone,
      customerName: customerName,
      customerEmail: customerEmail,
      planName: planName,
      tierName: tierName,
      durationMonths: durationMonths,
      onSuccess: onSuccess,
      onFailure: onFailure,
      context: context,
      showSuccessDialog: showSuccessDialog,
    );
  }

  /// Refund helper method.
  Future<bool> issueRefund({
    required String orderId,
    required double refundAmount,
    String? refundNote,
  }) async {
    return _paymentService.issueRefund(
      orderId: orderId,
      refundAmount: refundAmount,
      refundNote: refundNote,
    );
  }
}
