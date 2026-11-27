import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfdropcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../core/services/payment_service.dart';

export '../core/services/payment_service.dart';

/// 💳 ക്യാഷ്ഫ്രീ പേയ്മെന്റ് സർവീസ് (Cashfree Payment Service Facade)
/// [PaymentService] കേന്ദ്രീകൃത സർവീസുമായി സംയോജിപ്പിച്ച് പ്രവർത്തിക്കുന്നു.
class CashfreePaymentService {
  final PaymentService _paymentService = PaymentService.instance;
  final CFPaymentGatewayService _cfPaymentGatewayService = CFPaymentGatewayService();

  String? get lastError => _paymentService.lastError;

  // Cashfree കോൾബാക്കുകൾ സെറ്റ് ചെയ്യുന്നു
  void initialize({
    required BuildContext context,
    required String currentUserId,
    required VoidCallback onPaymentSuccessUI,
    Function(String errorMsg)? onPaymentFailure,
  }) {
    _cfPaymentGatewayService.setCallback(
      // പേയ്മെന്റ് പൂർത്തിയായി SDK മടങ്ങുമ്പോൾ (Strict Server Verification)
      (String orderId) async {
        debugPrint("[CashfreePaymentService] SDK return callback for order $orderId. Verifying on server...");
        final isConfirmed = await verifyOrderStatus(orderId, currentUserId);
        if (isConfirmed) {
          debugPrint("[CashfreePaymentService] Order $orderId VERIFIED PAID! Updating database.");
          await handleDatabaseUpdate(currentUserId, orderId);
          onPaymentSuccessUI();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("🎉 വിജയകരമായി പണം അടച്ചു! എല്ലാ സേവനങ്ങളും അൺലോക്ക് ആയി."),
                backgroundColor: Color(0xFF1B5E20),
                duration: Duration(seconds: 4),
              ),
            );
          }
        } else {
          debugPrint("[CashfreePaymentService] Order $orderId is NOT verified as PAID. Access remains locked.");
          final msg = "പേയ്മെന്റ് സ്ഥിരീകരിക്കാൻ സാധിച്ചില്ല. ഇടപാട് പൂർത്തിയായിട്ടില്ല (Status: Pending or Failed).";
          if (onPaymentFailure != null) {
            onPaymentFailure(msg);
          } else if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(msg),
                backgroundColor: Colors.orange.shade800,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      },
      // പേയ്മെന്റിൽ എന്തെങ്കിലും പിഴവ് വന്നാൽ
      (CFErrorResponse errorResponse, String orderId) {
        final errorMsg = errorResponse.getMessage() ?? "പേയ്മെന്റ് റദ്ദാക്കി അല്ലെങ്കിൽ പരാജയപ്പെട്ടു";
        debugPrint("[CashfreePaymentService] Payment error: $errorMsg (code: ${errorResponse.getCode()})");
        if (onPaymentFailure != null) {
          onPaymentFailure(errorMsg);
        } else if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("പേയ്മെന്റ് പരാജയപ്പെട്ടു അല്ലെങ്കിൽ റദ്ദാക്കി: $errorMsg"),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }

  /// 🔍 ക്യാഷ്ഫ്രീ സെർവറുമായി പരിശോധിച്ച് ഓർഡർ 'PAID' / 'SUCCESS' ആണോ എന്ന് ഉറപ്പുവരുത്തുന്നു
  Future<bool> verifyOrderStatus(String orderId, [String? userId]) async {
    return _paymentService.verifyOrderStatus(orderId, userId);
  }

  /// ക്യാഷ്ഫ്രീ ചെക്ക്ഔട്ട് തുറക്കുന്നു (Web & Mobile സപ്പോർട്ട്)
  Future<void> startLifetimePayment({
    required String orderId,
    required String paymentSessionId,
    String? paymentLink,
    bool? isProduction,
  }) async {
    String envSetting = 'SANDBOX';
    try {
      if (dotenv.isInitialized) {
        envSetting = (dotenv.env['CASHFREE_ENVIRONMENT'] ?? 'SANDBOX').trim().toUpperCase();
      }
    } catch (_) {}
    final bool isProd = isProduction ?? (envSetting == 'PROD' || envSetting == 'PRODUCTION');
    final cfEnv = isProd ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX;

    // 1. Web handling: Open hosted payment session link directly
    if (kIsWeb) {
      final validUrl = (paymentLink != null &&
              paymentLink.isNotEmpty &&
              !paymentLink.contains('/pg/view/sessions/'))
          ? paymentLink
          : (isProd
              ? "https://payments.cashfree.com/order/#/payment-session?payment_session_id=$paymentSessionId"
              : "https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=$paymentSessionId");
      debugPrint("[CashfreePaymentService] Opening Web checkout URL: $validUrl (Stage: ${isProd ? 'PRODUCTION' : 'SANDBOX'})");
      final uri = Uri.parse(validUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
      return;
    }

    // 2. Mobile handling: Drop checkout
    try {
      var session = CFSessionBuilder()
          .setEnvironment(cfEnv)
          .setOrderId(orderId)
          .setPaymentSessionId(paymentSessionId)
          .build();

      var theme = CFThemeBuilder()
          .setNavigationBarBackgroundColorColor("#0B2046")
          .setPrimaryFont("Roboto")
          .build();

      // ignore: deprecated_member_use
      var cfDropCheckoutPayment = CFDropCheckoutPaymentBuilder()
          .setSession(session)
          .setTheme(theme)
          .build();

      _cfPaymentGatewayService.doPayment(cfDropCheckoutPayment);
    } on CFException catch (e) {
      debugPrint("Cashfree Error: ${e.message}");
    } catch (e) {
      debugPrint("Cashfree Unexpected Error: $e");
    }
  }

  /// 🌐 ക്യാഷ്ഫ്രീ API വഴി ഓർഡർ ക്രിയേറ്റ് ചെയ്യുകയും payment_session_id എടുക്കുകയും ചെയ്യുന്നു
  Future<Map<String, dynamic>?> createOrder({
    required String customerId,
    required String customerPhone,
    double orderAmount = 51.00,
    String? orderId,
    String? returnUrl,
    bool? isProduction,
    String? customerName,
    String? customerEmail,
    String? planName,
  }) async {
    return _paymentService.createOrder(
      customerId: customerId,
      customerPhone: customerPhone,
      orderAmount: orderAmount,
      orderId: orderId,
      returnUrl: returnUrl,
      isProduction: isProduction,
      customerName: customerName,
      customerEmail: customerEmail,
      planName: planName,
    );
  }

  /// 🚀 ഓർഡർ ഉണ്ടാക്കി ഉടൻ തന്നെ പേയ്മെന്റ് ഗേറ്റ്‌വേ തുറക്കുന്ന ഒറ്റ ഫംഗ്ഷൻ
  Future<bool> createOrderAndStartPayment({
    required String customerId,
    required String customerPhone,
    double orderAmount = 51.00,
    String? orderId,
    String? returnUrl,
    bool? isProduction,
  }) async {
    final orderData = await createOrder(
      customerId: customerId,
      customerPhone: customerPhone,
      orderAmount: orderAmount,
      orderId: orderId,
      returnUrl: returnUrl,
      isProduction: isProduction,
    );

    if (orderData != null) {
      final sessionId = orderData['payment_session_id']?.toString();
      final validOrderId = orderData['order_id']?.toString() ?? orderId ?? '';

      if (sessionId != null && sessionId.isNotEmpty) {
        final envSetting = dotenv.env['CASHFREE_ENVIRONMENT'] ?? 'test';
        final bool isProd = isProduction ??
            (envSetting.toLowerCase() == 'prod' || envSetting.toLowerCase() == 'production');

        startLifetimePayment(
          orderId: validOrderId,
          paymentSessionId: sessionId,
          paymentLink: orderData['payment_link']?.toString(),
          isProduction: isProd,
        );
        return true;
      }
    }
    return false;
  }

  /// ഡാറ്റാബേസിൽ യൂസറെ അൺലോക്ക് ആക്കുന്ന മെത്തേഡ്
  Future<void> handleDatabaseUpdate(String userId, String orderId) async {
    await _paymentService.handleDatabaseUpdate(userId, orderId);
  }
}
