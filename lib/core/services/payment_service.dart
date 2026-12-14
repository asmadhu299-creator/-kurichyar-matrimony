import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfdropcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../providers/unlocked_contacts_provider.dart';
import '../../features/premium_packages/payment_celebration_dialog.dart';
import '../utils/mock_data.dart';
import 'cashfree_payment_helper.dart';
import 'support_contact_service.dart';

/// Result object returned by [PaymentService] containing transaction status & metadata.
class PaymentResult {
  final bool isSuccess;
  final String orderId;
  final String? transactionId;
  final double amount;
  final String purpose;
  final String? errorMessage;
  final Map<String, dynamic>? rawResponse;
  final DateTime timestamp;

  PaymentResult({
    required this.isSuccess,
    required this.orderId,
    this.transactionId,
    required this.amount,
    required this.purpose,
    this.errorMessage,
    this.rawResponse,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  factory PaymentResult.success({
    required String orderId,
    required double amount,
    required String purpose,
    String? transactionId,
    Map<String, dynamic>? rawResponse,
  }) =>
      PaymentResult(
        isSuccess: true,
        orderId: orderId,
        amount: amount,
        purpose: purpose,
        transactionId: transactionId,
        rawResponse: rawResponse,
      );

  factory PaymentResult.failure({
    required String orderId,
    required double amount,
    required String purpose,
    required String errorMessage,
    Map<String, dynamic>? rawResponse,
  }) =>
      PaymentResult(
        isSuccess: false,
        orderId: orderId,
        amount: amount,
        purpose: purpose,
        errorMessage: errorMessage,
        rawResponse: rawResponse,
      );

  factory PaymentResult.cancelled({
    required String orderId,
    required double amount,
    required String purpose,
  }) =>
      PaymentResult(
        isSuccess: false,
        orderId: orderId,
        amount: amount,
        purpose: purpose,
        errorMessage: 'Payment was cancelled by the user.',
      );
}

/// Dynamic parameters for initiating payments across any screen or module in the application.
class PaymentParams {
  /// Payment amount in INR (e.g. 51.0, 49.0, 200.0).
  final double amount;

  /// Purpose or feature name (e.g., 'Lifetime Access', 'Contact Unlock', 'Gold Subscription', '3D Coin Slot').
  final String purpose;

  /// User ID initiating the payment. If null, automatically resolves to current authenticated user.
  final String? userId;

  /// Customer display name.
  final String? customerName;

  /// Customer phone number (10-digit).
  final String? customerPhone;

  /// Customer email address.
  final String? customerEmail;

  /// Optional specific Order ID. If omitted, a unique ID is auto-generated using [orderIdPrefix].
  final String? orderId;

  /// Prefix for generated order ID (e.g. 'PAY', 'FT', 'SUB', 'UNLOCK', 'COIN', 'REG').
  final String orderIdPrefix;

  /// Subscription/package tier name (e.g. 'Gold', 'Diamond', 'Platinum', 'Lifetime').
  final String? planTier;

  /// Duration in months (if applicable).
  final int durationMonths;

  /// Custom metadata map to persist with the transaction.
  final Map<String, dynamic>? metadata;

  /// Whether to display a standardized branded loading modal while creating the order and opening gateway.
  final bool showLoadingModal;

  /// Whether to display the standardized celebration dialog upon payment success.
  final bool showSuccessDialog;

  /// Custom title for the success celebration dialog.
  final String? successTitle;

  /// Custom subtitle for the success celebration dialog.
  final String? successSubtitle;

  /// Whether to display a standardized error snackbar on failure or cancellation.
  final bool showFailureSnackbar;

  /// Optional custom return/redirect URL.
  final String? returnUrl;

  /// Callback executed when payment is successfully confirmed.
  final FutureOr<void> Function(PaymentResult result)? onSuccess;

  /// Callback executed when payment fails.
  final void Function(String errorMessage)? onFailure;

  /// Callback executed when the user dismisses or cancels payment checkout.
  final VoidCallback? onCancel;

  /// Callback for navigation or screen transition after success dialog is dismissed.
  final VoidCallback? onSuccessNavigation;

  PaymentParams({
    required this.amount,
    required this.purpose,
    this.userId,
    this.customerName,
    this.customerPhone,
    this.customerEmail,
    this.orderId,
    this.orderIdPrefix = 'PAY',
    this.planTier,
    this.durationMonths = 0,
    this.metadata,
    this.showLoadingModal = true,
    this.showSuccessDialog = true,
    this.successTitle,
    this.successSubtitle,
    this.showFailureSnackbar = true,
    this.returnUrl,
    this.onSuccess,
    this.onFailure,
    this.onCancel,
    this.onSuccessNavigation,
  });
}

/// Centralized and reusable Payment Service (Cashfree integration) for the entire app.
///
/// Handles:
/// 1. Order generation via Supabase Edge Function (CORS-safe for Web) and direct PG API (Mobile).
/// 2. Launching native Mobile Drop Checkout and Web Hosted Checkout.
/// 3. Strict server-side payment verification.
/// 4. Uniform branded loading overlays, error messaging, and celebratory success dialogs.
/// 5. Automatic database synchronization across user profiles and payment records.
class PaymentService {
  static final PaymentService _instance = PaymentService._internal();
  factory PaymentService() => _instance;
  static PaymentService get instance => _instance;
  PaymentService._internal();

  final CFPaymentGatewayService _cfPaymentGatewayService =
      CFPaymentGatewayService();

  /// Optional test HTTP client for unit tests.
  @visibleForTesting
  http.Client? httpClient;

  /// Stores the most recent error message for troubleshooting.
  String? lastError;

  /// Secret-free diagnostic detail (stage, HTTP status, error code/type/message).
  String? lastDebugDetail;

  final List<String> _debugTraces = <String>[];

  void _recordDebugDiagnostic(String trace) {
    _debugTraces.add(trace);
    lastDebugDetail = _debugTraces.join(' ; ');
    debugPrint('[PaymentService] $trace');
  }

  /// Safely retrieves an environment variable without throwing if dotenv is uninitialized.
  String? _getEnv(String key) => CashfreePaymentHelper.safeGetEnv(key);

  // Active transaction state
  Completer<PaymentResult>? _activePaymentCompleter;
  PaymentParams? _activeParams;
  String? _activeOrderId;

  /// Exposes active parameters for inspection/monitoring
  PaymentParams? get activeParams => _activeParams;

  /// Exposes active order ID for inspection/monitoring
  String? get activeOrderId => _activeOrderId;

  /// Main entry point to process a payment with dynamic [PaymentParams].
  Future<PaymentResult> processPayment(
    BuildContext context,
    PaymentParams params,
  ) async {
    lastError = null;
    _activeParams = params;

    // 1. Resolve and sanitize user details
    final resolvedUser = (Firebase.apps.isNotEmpty)
        ? FirebaseAuth.instance.currentUser
        : null;
    final resolvedUserId = (params.userId != null && params.userId!.trim().isNotEmpty)
        ? params.userId!.trim()
        : (resolvedUser?.uid ?? 'user_${DateTime.now().millisecondsSinceEpoch}');

    final cleanId = resolvedUserId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final shortId = cleanId.length > 12 ? cleanId.substring(0, 12) : (cleanId.isNotEmpty ? cleanId : 'cust');

    final generatedOrderId = (params.orderId != null && params.orderId!.trim().isNotEmpty)
        ? params.orderId!.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        : '${params.orderIdPrefix}_${shortId}_${DateTime.now().millisecondsSinceEpoch}';
    _activeOrderId = generatedOrderId;

    String cleanPhone = (params.customerPhone ?? resolvedUser?.phoneNumber ?? '9876543210')
        .replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length > 10) cleanPhone = cleanPhone.substring(cleanPhone.length - 10);
    if (cleanPhone.length < 10) cleanPhone = '9876543210';

    final resolvedCustomerName = (params.customerName != null && params.customerName!.trim().isNotEmpty)
        ? params.customerName!.trim()
        : (resolvedUser?.displayName ?? 'Community Member');

    final resolvedCustomerEmail = (params.customerEmail != null && params.customerEmail!.trim().isNotEmpty)
        ? params.customerEmail!.trim()
        : (resolvedUser?.email ?? '$cleanId@kurichiyarmatrimony.in');

    final validAmount = double.parse((params.amount <= 0 ? 1.0 : params.amount).toStringAsFixed(2));

    debugPrint('=== [PaymentService] Initiating Payment ===');
    debugPrint('Order ID: $generatedOrderId, Amount: ₹$validAmount, Purpose: ${params.purpose}');

    // 2. Display uniform loading state if requested
    if (params.showLoadingModal && context.mounted) {
      _showLoadingModal(
        context,
        message: 'Connecting to Cashfree Gateway...',
        amount: validAmount,
        purpose: params.purpose,
      );
    }

    try {
      // 3. Create Cashfree order
      final orderData = await createOrder(
        customerId: cleanId,
        customerPhone: cleanPhone,
        customerName: resolvedCustomerName,
        customerEmail: resolvedCustomerEmail,
        orderAmount: validAmount,
        orderId: generatedOrderId,
        planName: params.purpose,
        tierName: params.planTier,
        durationMonths: params.durationMonths,
        returnUrl: params.returnUrl,
      );

      // Dismiss loading modal once order response is obtained
      if (params.showLoadingModal && context.mounted) {
        _dismissLoadingModal(context);
      }

      if (orderData == null) {
        final errorMsg = lastError ?? 'Failed to initialize payment order with server.';
        if (context.mounted) {
          _handleFailure(context, params, generatedOrderId, validAmount, errorMsg);
        } else {
          params.onFailure?.call(errorMsg);
        }
        return PaymentResult.failure(
          orderId: generatedOrderId,
          amount: validAmount,
          purpose: params.purpose,
          errorMessage: errorMsg,
        );
      }

      // Use the authoritative server-enforced amount from the backend order response
      final serverEnforcedAmount = double.tryParse(
            (orderData['enforced_amount'] ?? orderData['order_amount'] ?? validAmount).toString(),
          ) ??
          validAmount;

      final sessionId = (orderData['payment_session_id'] ??
              orderData['paymentSessionId'] ??
              orderData['data']?['payment_session_id'])
          ?.toString()
          .trim();

      if (sessionId == null || sessionId.isEmpty || sessionId == 'null') {
        final errorMsg = orderData['error'] ?? lastError ?? 'Payment session ID is invalid or empty.';
        if (context.mounted) {
          _handleFailure(context, params, generatedOrderId, serverEnforcedAmount, errorMsg);
        } else {
          params.onFailure?.call(errorMsg);
        }
        return PaymentResult.failure(
          orderId: generatedOrderId,
          amount: serverEnforcedAmount,
          purpose: params.purpose,
          errorMessage: errorMsg,
        );
      }

      // 4. Launch Gateway Checkout (honor backend order environment first)
      final bool isProd = CashfreePaymentHelper.resolveOrderIsProduction(orderData);
      final cfEnv = isProd ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX;

      final dynamicLink = (orderData['payment_link'] ?? orderData['payments']?['url'])?.toString();
      final checkoutUrl = (dynamicLink != null && dynamicLink.isNotEmpty && !dynamicLink.contains('/pg/view/sessions/'))
          ? dynamicLink
          : (orderData['checkout_url'] != null &&
                  orderData['checkout_url'].toString().isNotEmpty &&
                  !orderData['checkout_url'].toString().contains('/pg/view/sessions/'))
              ? orderData['checkout_url'].toString()
              : (isProd
                  ? 'https://payments.cashfree.com/order/#/payment-session?payment_session_id=$sessionId'
                  : 'https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=$sessionId');

      // Web platform handling
      if (kIsWeb) {
        debugPrint('[PaymentService] Opening Web Checkout: $checkoutUrl');
        final uri = Uri.parse(checkoutUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
        }

        // On Web, show pending verification dialog allowing the user to confirm completion
        if (context.mounted) {
          final isVerified = await _showWebVerificationDialog(
            context,
            orderId: generatedOrderId,
            userId: cleanId,
            amount: serverEnforcedAmount,
            purpose: params.purpose,
          );

          if (isVerified && context.mounted) {
            return await _handleSuccess(
              context,
              params,
              generatedOrderId,
              serverEnforcedAmount,
              cleanId,
              orderData,
            );
          } else if (isVerified) {
            return PaymentResult.success(
              orderId: generatedOrderId,
              amount: serverEnforcedAmount,
              purpose: params.purpose,
              rawResponse: orderData,
            );
          } else {
            return PaymentResult.cancelled(
              orderId: generatedOrderId,
              amount: serverEnforcedAmount,
              purpose: params.purpose,
            );
          }
        }

        return PaymentResult.failure(
          orderId: generatedOrderId,
          amount: serverEnforcedAmount,
          purpose: params.purpose,
          errorMessage: 'Web checkout opened, but server verification was not completed.',
        );
      }

      // Mobile platform handling (Drop Checkout)
      _activePaymentCompleter = Completer<PaymentResult>();

      _cfPaymentGatewayService.setCallback(
        // Success SDK return
        (String returnOrderId) async {
          debugPrint('[PaymentService] SDK Return for order $returnOrderId. Verifying on server...');
          final isVerified = await verifyOrderStatus(returnOrderId, cleanId);
          if (isVerified) {
            final result = context.mounted
                ? await _handleSuccess(
                    context,
                    params,
                    returnOrderId,
                    serverEnforcedAmount,
                    cleanId,
                    orderData,
                  )
                : PaymentResult.success(
                    orderId: returnOrderId,
                    amount: serverEnforcedAmount,
                    purpose: params.purpose,
                    rawResponse: orderData,
                  );
            if (!_activePaymentCompleter!.isCompleted) {
              _activePaymentCompleter!.complete(result);
            }
          } else {
            final msg = 'Payment could not be verified on the server. Transaction status pending or failed.';
            if (context.mounted) {
              _handleFailure(context, params, returnOrderId, serverEnforcedAmount, msg);
            } else {
              params.onFailure?.call(msg);
            }
            if (!_activePaymentCompleter!.isCompleted) {
              _activePaymentCompleter!.complete(
                PaymentResult.failure(
                  orderId: returnOrderId,
                  amount: serverEnforcedAmount,
                  purpose: params.purpose,
                  errorMessage: msg,
                ),
              );
            }
          }
        },
        // Error / Cancel SDK return
        (CFErrorResponse errorResponse, String errorOrderId) {
          final errorMsg = errorResponse.getMessage() ?? 'Payment was cancelled or failed.';
          final code = (errorResponse.getCode() ?? '').toLowerCase();
          final isCancelled = code.contains('cancelled') ||
              code.contains('user_cancelled') ||
              errorMsg.toLowerCase().contains('cancelled') ||
              errorMsg.toLowerCase().contains('user_dropped');

          debugPrint('[PaymentService] SDK Callback Error: $errorMsg (code: $code, cancelled: $isCancelled)');

          if (isCancelled) {
            params.onCancel?.call();
            if (!_activePaymentCompleter!.isCompleted) {
              _activePaymentCompleter!.complete(
                PaymentResult.cancelled(
                  orderId: errorOrderId.isNotEmpty ? errorOrderId : generatedOrderId,
                  amount: serverEnforcedAmount,
                  purpose: params.purpose,
                ),
              );
            }
          } else {
            if (context.mounted) {
              _handleFailure(context, params, errorOrderId, serverEnforcedAmount, errorMsg);
            } else {
              params.onFailure?.call(errorMsg);
            }
            if (!_activePaymentCompleter!.isCompleted) {
              _activePaymentCompleter!.complete(
                PaymentResult.failure(
                  orderId: errorOrderId.isNotEmpty ? errorOrderId : generatedOrderId,
                  amount: serverEnforcedAmount,
                  purpose: params.purpose,
                  errorMessage: errorMsg,
                ),
              );
            }
          }
        },
      );

      final session = CFSessionBuilder()
          .setEnvironment(cfEnv)
          .setOrderId(generatedOrderId)
          .setPaymentSessionId(sessionId)
          .build();

      final theme = CFThemeBuilder()
          .setNavigationBarBackgroundColorColor('#0B2046')
          .setPrimaryFont('Roboto')
          .build();

      // ignore: deprecated_member_use
      final dropCheckout = CFDropCheckoutPaymentBuilder()
          .setSession(session)
          .setTheme(theme)
          .build();

      _cfPaymentGatewayService.doPayment(dropCheckout);
      return await _activePaymentCompleter!.future;
    } on CFException catch (cfe) {
      debugPrint('[PaymentService] CFException: ${cfe.message}');
      if (params.showLoadingModal && context.mounted) {
        _dismissLoadingModal(context);
      }
      if (context.mounted) {
        _handleFailure(context, params, generatedOrderId, validAmount, cfe.message);
      } else {
        params.onFailure?.call(cfe.message);
      }
      return PaymentResult.failure(
        orderId: generatedOrderId,
        amount: validAmount,
        purpose: params.purpose,
        errorMessage: cfe.message,
      );
    } catch (e, stack) {
      debugPrint('[PaymentService] Exception during checkout: $e\n$stack');
      if (params.showLoadingModal && context.mounted) {
        _dismissLoadingModal(context);
      }
      final errorMsg = 'Payment initiation error: $e';
      if (context.mounted) {
        _handleFailure(context, params, generatedOrderId, validAmount, errorMsg);
      } else {
        params.onFailure?.call(errorMsg);
      }
      return PaymentResult.failure(
        orderId: generatedOrderId,
        amount: validAmount,
        purpose: params.purpose,
        errorMessage: errorMsg,
      );
    }
  }

  /// Convenience shorthand method to trigger payments with named parameters.
  Future<PaymentResult> startPayment({
    required BuildContext context,
    required double amount,
    required String purpose,
    String? userId,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? orderId,
    String orderIdPrefix = 'PAY',
    String? planTier,
    int durationMonths = 0,
    Map<String, dynamic>? metadata,
    bool showLoadingModal = true,
    bool showSuccessDialog = true,
    String? successTitle,
    String? successSubtitle,
    bool showFailureSnackbar = true,
    String? returnUrl,
    FutureOr<void> Function(PaymentResult result)? onSuccess,
    void Function(String errorMessage)? onFailure,
    VoidCallback? onCancel,
    VoidCallback? onSuccessNavigation,
  }) {
    return processPayment(
      context,
      PaymentParams(
        amount: amount,
        purpose: purpose,
        userId: userId,
        customerName: customerName,
        customerPhone: customerPhone,
        customerEmail: customerEmail,
        orderId: orderId,
        orderIdPrefix: orderIdPrefix,
        planTier: planTier,
        durationMonths: durationMonths,
        metadata: metadata,
        showLoadingModal: showLoadingModal,
        showSuccessDialog: showSuccessDialog,
        successTitle: successTitle,
        successSubtitle: successSubtitle,
        showFailureSnackbar: showFailureSnackbar,
        returnUrl: returnUrl,
        onSuccess: onSuccess,
        onFailure: onFailure,
        onCancel: onCancel,
        onSuccessNavigation: onSuccessNavigation,
      ),
    );
  }

  /// Creates a Cashfree order via Backend Proxy (CORS-safe for Web) or direct Cashfree API (Mobile).
  Future<Map<String, dynamic>?> createOrder({
    required String customerId,
    required String customerPhone,
    double orderAmount = 51.00,
    String? orderId,
    String? customerName,
    String? customerEmail,
    String? planName,
    String? tierName,
    int durationMonths = 0,
    String? returnUrl,
    bool? isProduction,
  }) async {
    lastError = null;
    lastDebugDetail = null;
    _debugTraces.clear();
    await CashfreePaymentHelper.ensureEnvLoaded();
    final client = httpClient ?? http.Client();

    final envSetting = (_getEnv('CASHFREE_ENVIRONMENT') ?? 'SANDBOX').trim();
    final appId = (_getEnv('CASHFREE_APP_ID') ?? '').trim();
    final secretKey = (_getEnv('CASHFREE_SECRET_KEY') ?? '').trim();
    final bool isProd = CashfreePaymentHelper.resolveIsProduction(
      explicitIsProduction: isProduction,
      envSetting: envSetting,
      appId: appId,
      secretKey: secretKey,
    );
    debugPrint(
      '[PaymentService] Config: ${CashfreePaymentHelper.redactConfigDiagnostic(envSetting: envSetting, appId: appId, secretKey: secretKey, isProd: isProd)}',
    );

    final cleanId = CashfreePaymentHelper.sanitizeOrderId(customerId, 'cust');
    final shortId = cleanId.length > 14 ? cleanId.substring(0, 14) : cleanId;
    final generatedOrderId = CashfreePaymentHelper.sanitizeOrderId(
      orderId,
      'ORD_${shortId}_${DateTime.now().millisecondsSinceEpoch}',
    );

    String cleanPhone = customerPhone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length > 10) cleanPhone = cleanPhone.substring(cleanPhone.length - 10);
    if (cleanPhone.length < 10) cleanPhone = '9876543210';

    final validAmount = double.parse((orderAmount <= 0 ? 1.0 : orderAmount).toStringAsFixed(2));
    final resolvedCustomerName = (customerName != null && customerName.trim().isNotEmpty) ? customerName.trim() : 'Customer';
    final resolvedCustomerEmail = CashfreePaymentHelper.sanitizeCustomerEmail(
      customerEmail,
      cleanId,
    );
    final resolvedPlanName = (planName != null && planName.trim().isNotEmpty) ? planName.trim() : 'Payment Order';

    final supabaseUrl = (_getEnv('SUPABASE_URL') ?? 'https://noidreeslytswkmsnmcn.supabase.co').trim();
    final supabaseAnonKey = (_getEnv('SUPABASE_ANON_KEY') ?? '').trim();

    // Strategy 1: Supabase Backend Proxy Function (Primary for Web, keeps secrets server-side)
    if (supabaseUrl.isNotEmpty) {
      try {
        final proxyUrl = '${supabaseUrl.replaceAll(RegExp(r'/+$'), '')}/functions/v1/create-cashfree-order';
        debugPrint('[PaymentService] Calling Supabase Proxy: $proxyUrl');

        final proxyPayload = <String, dynamic>{
          'amount': validAmount,
          'orderAmount': validAmount,
          'order_amount': validAmount,
          'userId': cleanId,
          'customerId': cleanId,
          'customer_id': cleanId,
          'userName': resolvedCustomerName,
          'customerName': resolvedCustomerName,
          'userEmail': resolvedCustomerEmail,
          'customerEmail': resolvedCustomerEmail,
          'userPhone': cleanPhone,
          'customerPhone': cleanPhone,
          'orderId': generatedOrderId,
          'order_id': generatedOrderId,
          'planName': resolvedPlanName,
          'tierName': tierName,
          'durationMonths': durationMonths,
          if (returnUrl != null && returnUrl.trim().isNotEmpty) 'returnUrl': returnUrl.trim(),
          if (isProduction != null) 'isProduction': isProduction,
          if (isProduction != null) 'environment': isProduction ? 'PRODUCTION' : 'SANDBOX',
        };

        final response = await client.post(
          Uri.parse(proxyUrl),
          headers: {
            'Content-Type': 'application/json',
            if (supabaseAnonKey.isNotEmpty) 'apikey': supabaseAnonKey,
            if (supabaseAnonKey.isNotEmpty) 'Authorization': 'Bearer $supabaseAnonKey',
          },
          body: jsonEncode(proxyPayload),
        ).timeout(const Duration(seconds: 15));

        dynamic resData;
        try {
          resData = jsonDecode(response.body);
        } catch (_) {
          resData = null;
        }

        if ((response.statusCode == 200 || response.statusCode == 201) && resData is Map) {
          final map = Map<String, dynamic>.from(resData);
          final sessionId = (map['payment_session_id'] ?? map['paymentSessionId'] ?? map['data']?['payment_session_id'])?.toString();
          if (sessionId != null && sessionId.trim().isNotEmpty && sessionId != 'null') {
            final resolvedProd = CashfreePaymentHelper.resolveOrderIsProduction(
              map,
              fallbackIsProduction: isProd,
            );
            map['payment_session_id'] = sessionId.trim();
            map['order_id'] = map['order_id'] ?? generatedOrderId;
            map['environment'] = resolvedProd ? 'PRODUCTION' : 'SANDBOX';
            final dynamicLink = (map['payment_link'] ?? map['payments']?['url'])?.toString();
            map['payment_link'] = (dynamicLink != null && !dynamicLink.contains('/pg/view/sessions/')) ? dynamicLink : null;
            map['checkout_url'] = (dynamicLink != null && dynamicLink.isNotEmpty && !dynamicLink.contains('/pg/view/sessions/'))
                ? dynamicLink
                : (resolvedProd
                    ? 'https://payments.cashfree.com/order/#/payment-session?payment_session_id=$sessionId'
                    : 'https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=$sessionId');
            return map;
          }
          lastError = CashfreePaymentHelper.extractErrorFromBody(resData) ??
              lastError ??
              'Payment proxy did not return a payment session.';
          _recordDebugDiagnostic(
            CashfreePaymentHelper.buildDebugDiagnostic(
              stage: 'Proxy',
              statusCode: response.statusCode,
              decoded: resData,
              fallbackMessage: lastError,
            ),
          );
        } else {
          lastError = CashfreePaymentHelper.extractErrorFromBody(resData) ??
              'Payment proxy returned HTTP ${response.statusCode}';
          _recordDebugDiagnostic(
            CashfreePaymentHelper.buildDebugDiagnostic(
              stage: 'Proxy',
              statusCode: response.statusCode,
              decoded: resData,
              fallbackMessage: lastError,
            ),
          );
        }
      } on http.ClientException catch (ce) {
        lastError = 'Network error communicating with payment server: ${ce.message}';
        _recordDebugDiagnostic('Proxy | ClientException | ${ce.message}');
      } on TimeoutException {
        lastError = 'Payment server request timed out. Please try again.';
        _recordDebugDiagnostic('Proxy | TimeoutException');
      } catch (e) {
        lastError = e.toString();
        _recordDebugDiagnostic('Proxy | Exception | $e');
      }
    }

    // Strategy 2: Direct Cashfree API (Mobile only, !kIsWeb) when local keys are present
    if (!kIsWeb && appId.isNotEmpty && secretKey.isNotEmpty) {
      try {
        final envLabel = isProd ? 'PRODUCTION' : 'SANDBOX';
        final baseUrl = isProd
            ? 'https://api.cashfree.com/pg/orders'
            : 'https://sandbox.cashfree.com/pg/orders';

        final response = await client.post(
          Uri.parse(baseUrl),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'x-client-id': appId,
            'x-client-secret': secretKey,
            'x-api-version': '2023-08-01',
          },
          body: jsonEncode({
            'order_id': generatedOrderId,
            'order_amount': validAmount,
            'order_currency': 'INR',
            'order_note': resolvedPlanName,
            'customer_details': {
              'customer_id': cleanId,
              'customer_phone': cleanPhone,
              'customer_email': resolvedCustomerEmail,
              'customer_name': resolvedCustomerName,
            },
            'order_meta': {
              'return_url': returnUrl ??
                  SupportContactService.instance.current.buildUrl(
                    '/#/payment-status?order_id={order_id}',
                  ),
            },
          }),
        ).timeout(const Duration(seconds: 15));

        dynamic responseBody;
        try {
          responseBody = jsonDecode(response.body);
        } catch (_) {
          responseBody = null;
        }
        if ((response.statusCode == 200 || response.statusCode == 201) && responseBody is Map) {
          final map = Map<String, dynamic>.from(responseBody);
          final sessionId = map['payment_session_id']?.toString().trim();
          if (sessionId != null && sessionId.isNotEmpty && sessionId != 'null') {
            final dynamicLink = (map['payment_link'] ?? map['payments']?['url'])?.toString();
            map['payment_link'] = dynamicLink;
            map['order_id'] = generatedOrderId;
            map['environment'] = envLabel;
            map['checkout_url'] = (dynamicLink != null && dynamicLink.isNotEmpty)
                ? dynamicLink
                : (isProd
                    ? 'https://payments.cashfree.com/order/#/payment-session?payment_session_id=$sessionId'
                    : 'https://payments-test.cashfree.com/order/#/payment-session?payment_session_id=$sessionId');
            lastError = null;
            lastDebugDetail = null;
            _debugTraces.clear();
            return map;
          }
          lastError = CashfreePaymentHelper.extractErrorFromBody(responseBody) ?? lastError;
          _recordDebugDiagnostic(
            CashfreePaymentHelper.buildDebugDiagnostic(
              stage: 'Direct $envLabel',
              statusCode: response.statusCode,
              decoded: responseBody,
              fallbackMessage: lastError,
            ),
          );
        } else {
          lastError = CashfreePaymentHelper.extractErrorFromBody(responseBody) ??
              'Cashfree API rejected request (${response.statusCode})';
          _recordDebugDiagnostic(
            CashfreePaymentHelper.buildDebugDiagnostic(
              stage: 'Direct $envLabel',
              statusCode: response.statusCode,
              decoded: responseBody,
              fallbackMessage: lastError,
            ),
          );
        }
      } catch (e) {
        lastError ??= e.toString();
        _recordDebugDiagnostic('Direct API | Exception | $e');
      }
    } else {
      if (!kIsWeb && (appId.isEmpty || secretKey.isEmpty)) {
        _recordDebugDiagnostic('Direct API skipped | missing CASHFREE_APP_ID or CASHFREE_SECRET_KEY in .env');
      }
      lastError ??= 'Unable to reach payment gateway. Please check payment configuration.';
    }

    return null;
  }

  /// Strictly verifies order payment status with backend/Cashfree servers.
  Future<bool> verifyOrderStatus(String orderId, [String? userId, String? planType]) async {
    final cleanOrderId = orderId.trim();
    if (cleanOrderId.isEmpty) return false;

    final client = httpClient ?? http.Client();
    final envSetting = (_getEnv('CASHFREE_ENVIRONMENT') ?? 'SANDBOX').trim();
    final appId = (_getEnv('CASHFREE_APP_ID') ?? '').trim();
    final secretKey = (_getEnv('CASHFREE_SECRET_KEY') ?? '').trim();
    final bool isProd = CashfreePaymentHelper.resolveIsProduction(
      envSetting: envSetting,
      appId: appId,
      secretKey: secretKey,
    );

    final supabaseUrl = (_getEnv('SUPABASE_URL') ?? 'https://noidreeslytswkmsnmcn.supabase.co').trim();
    final supabaseAnonKey = (_getEnv('SUPABASE_ANON_KEY') ?? '').trim();

    // 1. Backend Proxy Verification (keeps Cashfree secrets server-side)
    if (supabaseUrl.isNotEmpty) {
      try {
        final verifyEndpoint = '${supabaseUrl.replaceAll(RegExp(r'/+$'), '')}/functions/v1/verify-cashfree-order';
        final verifyRes = await client.post(
          Uri.parse(verifyEndpoint),
          headers: {
            'Content-Type': 'application/json',
            if (supabaseAnonKey.isNotEmpty) 'apikey': supabaseAnonKey,
            if (supabaseAnonKey.isNotEmpty) 'Authorization': 'Bearer $supabaseAnonKey',
          },
          body: jsonEncode({
            'orderId': cleanOrderId,
            'userId': userId ?? '',
            'planType': planType ?? 'Payment Order',
          }),
        ).timeout(const Duration(seconds: 12));

        if (verifyRes.statusCode == 200) {
          final resBody = jsonDecode(verifyRes.body);
          if (resBody is Map && (resBody['success'] == true || resBody['isPaid'] == true)) {
            return true;
          }
        }
      } catch (e) {
        debugPrint('[PaymentService] Backend verification error: $e');
      }
    }

    // 2. Direct PG API Verification (Mobile only)
    if (!kIsWeb && appId.isNotEmpty && secretKey.isNotEmpty) {
      try {
        final baseUrl = isProd
            ? 'https://api.cashfree.com/pg/orders/$cleanOrderId'
            : 'https://sandbox.cashfree.com/pg/orders/$cleanOrderId';

        final response = await client.get(
          Uri.parse(baseUrl),
          headers: {
            'Content-Type': 'application/json',
            'x-client-id': appId,
            'x-client-secret': secretKey,
            'x-api-version': '2023-08-01',
          },
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final body = jsonDecode(response.body);
          if (body is Map) {
            final status = (body['order_status'] ?? '').toString().toUpperCase();
            if (status == 'PAID' || status == 'SUCCESS') {
              return true;
            }
          }
        }
      } catch (e) {
        debugPrint('[PaymentService] Direct verification exception: $e');
      }
    }

    return false;
  }

  /// Internal handler when payment is successfully confirmed.
  Future<PaymentResult> _handleSuccess(
    BuildContext context,
    PaymentParams params,
    String orderId,
    double amount,
    String userId,
    Map<String, dynamic>? rawResponse,
  ) async {
    debugPrint('[PaymentService] Payment Success confirmed for order: $orderId');

    // 1. Update database records
    await handleDatabaseUpdate(
      userId,
      orderId,
      planTier: params.planTier,
      amount: amount,
      purpose: params.purpose,
    );

    final result = PaymentResult.success(
      orderId: orderId,
      amount: amount,
      purpose: params.purpose,
      rawResponse: rawResponse,
    );

    // 2. Trigger caller success callback
    try {
      await params.onSuccess?.call(result);
    } catch (e) {
      debugPrint('[PaymentService] onSuccess callback exception: $e');
    }

    // 3. Show celebration dialog if enabled
    if (params.showSuccessDialog && context.mounted) {
      await _showSuccessFeedback(
        context,
        purpose: params.purpose,
        amount: amount,
        successTitle: params.successTitle,
        successSubtitle: params.successSubtitle,
        onDone: params.onSuccessNavigation,
      );
    }

    return result;
  }

  /// Internal handler when payment fails.
  void _handleFailure(
    BuildContext context,
    PaymentParams params,
    String orderId,
    double amount,
    String errorMsg,
  ) {
    debugPrint('[PaymentService] Payment Failure: $errorMsg (Order: $orderId)');
    params.onFailure?.call(errorMsg);

    if (params.showFailureSnackbar && context.mounted) {
      _showErrorFeedback(context, errorMsg);
    }
  }

  /// Safely updates Firestore records and local state upon payment completion.
  Future<void> handleDatabaseUpdate(
    String userId,
    String orderId, {
    String? planTier,
    double? amount,
    String? purpose,
  }) async {
    if (Firebase.apps.isEmpty) return;

    final nowIso = DateTime.now().toIso8601String();
    final tier = planTier ?? 'Premium';

    try {
      // 1. Record transaction in user_payments
      await FirebaseFirestore.instance.collection('user_payments').doc(orderId).set({
        'user_id': userId,
        'order_id': orderId,
        'amount': amount ?? 0.0,
        'purpose': purpose ?? 'Payment',
        'plan_tier': tier,
        'payment_status': 'PAID',
        'gateway': 'CASHFREE',
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 2. Update users document
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'is_lifetime_paid': true,
        'is_premium': true,
        'premium_tier': tier,
        'payment_order_id': orderId,
        'paid_at': nowIso,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 3. Update kurichiyar_profiles document
      await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(userId).set({
        'is_lifetime_paid': true,
        'is_premium': true,
        'premium_tier': tier,
        'payment_order_id': orderId,
        'paid_at': nowIso,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 4. Update users_core document
      await FirebaseFirestore.instance.collection('users_core').doc(userId).set({
        'is_lifetime_paid': true,
        'payment_id': orderId,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 5. Sync to Supabase user_payments and profiles
      final supabaseUrl = (_getEnv('SUPABASE_URL') ??
              'https://noidreeslytswkmsnmcn.supabase.co')
          .replaceAll(RegExp(r'/+$'), '');
      final supabaseAnonKey = (_getEnv('SUPABASE_ANON_KEY') ?? '').trim();
      if (supabaseAnonKey.isNotEmpty) {
        try {
          await http.post(
            Uri.parse('$supabaseUrl/rest/v1/user_payments'),
            headers: {
              'apikey': supabaseAnonKey,
              'Authorization': 'Bearer $supabaseAnonKey',
              'Content-Type': 'application/json',
              'Prefer': 'resolution=merge-duplicates',
            },
            body: jsonEncode({
              'order_id': orderId,
              'user_id': userId,
              'amount': amount ?? 0.0,
              'purpose': purpose ?? 'Payment',
              'payment_status': 'PAID',
              'gateway': 'CASHFREE',
              'created_at': nowIso,
            }),
          ).timeout(const Duration(seconds: 4));

          await http.patch(
            Uri.parse('$supabaseUrl/rest/v1/profiles?id=eq.$userId'),
            headers: {
              'apikey': supabaseAnonKey,
              'Authorization': 'Bearer $supabaseAnonKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'is_lifetime_paid': true,
              'is_premium': true,
              'premium_tier': tier,
              'updated_at': nowIso,
            }),
          ).timeout(const Duration(seconds: 4));
        } catch (e) {
          debugPrint('[PaymentService] Supabase sync notice: $e');
        }
      }

      await MockData().refreshCurrentUserProfile();
    } catch (e) {
      debugPrint('[PaymentService] Database sync error: $e');
    }
  }

  /// Standardized branded loading dialog.
  void _showLoadingModal(
    BuildContext context, {
    required String message,
    required double amount,
    required String purpose,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return PopScope(
          canPop: false,
          child: Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            backgroundColor: Colors.white,
            elevation: 10,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F2B5C).withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox(
                      width: 38,
                      height: 38,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0F2B5C)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F1E36),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: Text(
                      '$purpose • ₹${amount.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'Secured by Cashfree Payments',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Safely dismisses loading dialog.
  void _dismissLoadingModal(BuildContext context) {
    if (context.mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  /// Standardized branded error feedback snackbar in clear Malayalam.
  void _showErrorFeedback(BuildContext context, String message) {
    if (!context.mounted) return;
    final displayMsg = CashfreePaymentHelper.toMalayalamErrorMessage(message);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                displayMsg,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// Standardized celebration dialog on payment success.
  Future<void> _showSuccessFeedback(
    BuildContext context, {
    required String purpose,
    required double amount,
    String? successTitle,
    String? successSubtitle,
    VoidCallback? onDone,
  }) async {
    if (!context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => PaymentCelebrationDialog(
        title: successTitle ?? 'അഭിനന്ദനങ്ങൾ! 🎉',
        customSubtitle: successSubtitle ??
            '₹${amount.toStringAsFixed(0)} വിജയകരമായി അടച്ചു. $purpose ആക്റ്റീവ് ആയിരിക്കുന്നു.',
        badgeText: '$purpose അൺലോക്ക് ആയി',
        buttonText: 'തുടങ്ങാം',
        onDone: () {
          if (dialogCtx.mounted && Navigator.canPop(dialogCtx)) {
            Navigator.pop(dialogCtx);
          }
          onDone?.call();
        },
      ),
    );
  }

  /// Web verification dialog giving the user an interactive prompt to confirm transaction status.
  Future<bool> _showWebVerificationDialog(
    BuildContext context, {
    required String orderId,
    required String userId,
    required double amount,
    required String purpose,
  }) async {
    bool isVerifying = false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.payment_rounded, color: Color(0xFF0F2B5C)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'പേയ്‌മെന്റ് പരിശോധന',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ക്യാഷ്ഫ്രീ പേയ്‌മെന്റ് വിൻഡോയിൽ ഇടപാട് പൂർത്തിയാക്കിയ ശേഷം താഴെ ഉള്ള ബട്ടൺ അമർത്തുക.',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade800, height: 1.4),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA5D6A7)),
                  ),
                  child: Text(
                    '$purpose: ₹${amount.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                  ),
                ),
                if (isVerifying) ...[
                  const SizedBox(height: 16),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 12),
                      Text('സെർവറിൽ പരിശോധിക്കുന്നു...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: isVerifying ? null : () => Navigator.pop(ctx, false),
                child: const Text('റദ്ദാക്കുക', style: TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: isVerifying
                    ? null
                    : () async {
                        setDialogState(() => isVerifying = true);
                        final verified = await verifyOrderStatus(orderId, userId);
                        if (ctx.mounted) {
                          setDialogState(() => isVerifying = false);
                          if (verified) {
                            Navigator.pop(ctx, true);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('പേയ്‌മെന്റ് ഇതുവരെ പൂർത്തിയായിട്ടില്ല. ദയവായി അല്പം കഴിഞ്ഞ് ശ്രമിക്കുക.'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                        }
                      },
                child: const Text('പരിശോധിച്ച് അൺലോക്ക് ചെയ്യുക'),
              ),
            ],
          );
        },
      ),
    );
    return result == true;
  }

  // ---------------------------------------------------------------------------
  // Backward-Compatible Convenience APIs
  // ---------------------------------------------------------------------------

  /// Initiates contact unlock workflow with Cashfree gateway checkout for ₹49.
  /// Strictly verifies payment status and updates [UnlockedContactsProvider] upon success.
  Future<bool> unlockContact({
    required BuildContext context,
    required String targetUserId,
    String? targetPhoneNumber,
    double amount = 49.0,
  }) async {
    final currentAuthUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;

    if (currentAuthUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in to unlock contact numbers.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return false;
    }

    final currentUserId = currentAuthUser.uid;
    final unlockedProvider = Provider.of<UnlockedContactsProvider>(
      context,
      listen: false,
    );

    // 1. Prevent duplicate unlock charges
    if (unlockedProvider.isUnlocked(targetUserId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contact is already unlocked!'),
          backgroundColor: Colors.green,
        ),
      );
      return true;
    }

    // 2. Show confirmation dialog
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.phone_locked, color: Color(0xFF000080)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Unlock Contact Details',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unlock direct phone number & contact access for this profile permanently.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Contact Unlock Fee:', style: TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      '₹${amount.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF000080)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '• One-time payment per profile\n• Instant full access with direct Call & Copy',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            icon: const Icon(Icons.payment, size: 18),
            label: Text('Pay ₹${amount.toStringAsFixed(0)} Now'),
          ),
        ],
      ),
    );

    if (proceed != true) return false;
    if (!context.mounted) return false;

    // 3. Trigger unified payment workflow
    final result = await processPayment(
      context,
      PaymentParams(
        amount: amount,
        purpose: 'Contact Unlock (Target: $targetUserId)',
        userId: currentUserId,
        orderIdPrefix: 'UNLOCK',
        planTier: 'contact_unlock',
        showSuccessDialog: true,
        successTitle: 'Contact Unlocked!',
        successSubtitle: 'Payment verified successfully. Full contact details are now unlocked permanently!',
        onSuccess: (res) async {
          await unlockedProvider.unlockContact(
            currentUserId: currentUserId,
            targetUserId: targetUserId,
            amount: amount,
            paymentId: res.orderId,
          );
        },
      ),
    );

    return result.isSuccess;
  }

  /// Opens drop checkout with an existing session ID.
  void openCheckout({
    required String orderId,
    required String paymentSessionId,
    required Function(String) onVerify,
    required Function(dynamic) onError,
    bool? isProduction,
  }) {
    try {
      if (paymentSessionId.trim().isEmpty || paymentSessionId == 'null') {
        onError('Payment Session ID is missing or invalid.');
        return;
      }

      _cfPaymentGatewayService.setCallback(
        (verifiedOrderId) => onVerify(verifiedOrderId),
        (errorResponse, failedOrderId) => onError(errorResponse),
      );

      final isProd = CashfreePaymentHelper.resolveIsProduction(
        explicitIsProduction: isProduction,
      );
      final cfEnv = isProd ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX;

      final session = CFSessionBuilder()
          .setEnvironment(cfEnv)
          .setOrderId(orderId)
          .setPaymentSessionId(paymentSessionId.trim())
          .build();

      // ignore: deprecated_member_use
      final dropCheckout = CFDropCheckoutPaymentBuilder().setSession(session).build();
      _cfPaymentGatewayService.doPayment(dropCheckout);
    } catch (e) {
      onError(e.toString());
    }
  }

  /// Initiates a refund for an existing order via Cashfree API.
  Future<bool> issueRefund({
    required String orderId,
    required double refundAmount,
    String? refundNote,
  }) async {
    final appId = (_getEnv('CASHFREE_APP_ID') ?? '').trim();
    final secretKey = (_getEnv('CASHFREE_SECRET_KEY') ?? '').trim();
    final environment = _getEnv('CASHFREE_ENVIRONMENT') ?? 'SANDBOX';

    if (appId.isEmpty || secretKey.isEmpty) {
      debugPrint('[PaymentService] Cashfree credentials not found in .env for refund');
      return false;
    }

    final isProd = CashfreePaymentHelper.resolveIsProduction(
      envSetting: environment,
      appId: appId,
      secretKey: secretKey,
    );
    final baseUrl = isProd
        ? 'https://api.cashfree.com/pg/orders/$orderId/refunds'
        : 'https://sandbox.cashfree.com/pg/orders/$orderId/refunds';

    final refundId = 'refund_${orderId}_${DateTime.now().millisecondsSinceEpoch}';

    try {
      final client = httpClient ?? http.Client();
      final response = await client.post(
        Uri.parse(baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'x-client-id': appId,
          'x-client-secret': secretKey,
          'x-api-version': '2023-08-01',
        },
        body: jsonEncode({
          'refund_amount': refundAmount,
          'refund_id': refundId,
          'refund_note': refundNote ?? 'Admin requested refund',
        }),
      ).timeout(const Duration(seconds: 15));

      return (response.statusCode == 200 || response.statusCode == 201);
    } catch (e) {
      debugPrint('[PaymentService] Refund error: $e');
      return false;
    }
  }
}
