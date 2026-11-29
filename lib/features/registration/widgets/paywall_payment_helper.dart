import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../premium_packages/cashfree_service.dart';
import 'paywall_membership_store.dart';

/// Handles Cashfree ₹29 payment execution and Firestore persistence.
class PaywallPaymentHelper {
  static Future<String> resolveNormalizedEmail(String phone, User? user) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = user?.email ??
        prefs.getString('pending_user_email') ??
        prefs.getString('auth_user_email');
    final clean = ProfileEmailLookupHelper.normalizeEmail(raw);
    if (clean.isNotEmpty) return clean;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return '${digits.isNotEmpty ? digits : phone.trim()}@kurichiyarmatrimony.in'
        .toLowerCase()
        .trim();
  }

  static Map<String, dynamic> buildMembershipPayload({
    required String userId,
    required String orderId,
    required String name,
    required String phone,
    required String normalizedEmail,
    required String paymentStatus,
    String? failureReason,
  }) =>
      PaywallMembershipStore.buildPayload(
        userId: userId,
        orderId: orderId,
        name: name,
        phone: phone,
        normalizedEmail: normalizedEmail,
        paymentStatus: paymentStatus,
        failureReason: failureReason,
      );

  static Future<void> processPayment({
    required String name,
    required String phone,
    required VoidCallback onSuccess,
    required ValueChanged<String> onFailure,
  }) async {
    final orderId = 'KM_LIFETIME_${DateTime.now().millisecondsSinceEpoch}';
    final user = FirebaseAuth.instance.currentUser;
    final userId = user?.uid ?? 'user_${DateTime.now().millisecondsSinceEpoch}';
    final email = await resolveNormalizedEmail(phone, user);

    try {
      await PaywallMembershipStore.saveRecord(userId, orderId, buildMembershipPayload(
        userId: userId, orderId: orderId, name: name, phone: phone,
        normalizedEmail: email, paymentStatus: 'INITIATED',
      ));
    } catch (e) {
      debugPrint('Initial membership save notice: $e');
    }

    await CashfreeService().startPayment(
      orderId: orderId, orderAmount: 29.0, customerId: userId,
      customerPhone: phone, customerName: name, customerEmail: email,
      planName: 'Lifetime Membership Fee', tierName: 'Lifetime', durationMonths: 999,
      onSuccess: () async {
        try {
          await PaywallMembershipStore.saveRecord(userId, orderId, buildMembershipPayload(
            userId: userId, orderId: orderId, name: name, phone: phone,
            normalizedEmail: email, paymentStatus: 'PAID',
          ));
        } catch (e) {
          debugPrint('Error saving paid membership record: $e');
        }
        onSuccess();
      },
      onFailure: (err) async {
        try {
          await PaywallMembershipStore.saveRecord(userId, orderId, buildMembershipPayload(
            userId: userId, orderId: orderId, name: name, phone: phone,
            normalizedEmail: email, paymentStatus: 'FAILED', failureReason: err,
          ));
        } catch (_) {}
        onFailure(err);
      },
    );
  }
}
