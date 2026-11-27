import 'package:flutter/material.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import '../../core/services/payment_service.dart';

export '../../core/services/payment_service.dart';

class CashfreePaymentHandler {
  final BuildContext context;
  final Function(String orderId) onPaymentSuccess;
  final Function(String errorMessage) onPaymentFailure;

  CashfreePaymentHandler({
    required this.context,
    required this.onPaymentSuccess,
    required this.onPaymentFailure,
  });

  /// Cashfree Session ID വെച്ച് പേയ്മെന്റ് വിൻഡോ ഓപ്പൺ ചെയ്യുന്നു
  void initiateCashfreePayment({
    required String orderId,
    required String paymentSessionId,
    CFEnvironment? environment,
  }) {
    PaymentService.instance.openCheckout(
      orderId: orderId,
      paymentSessionId: paymentSessionId,
      onVerify: onPaymentSuccess,
      onError: (err) => onPaymentFailure(err.toString()),
    );
  }
}
