import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../premium_packages/cashfree_service.dart';
import 'paywall_membership_store.dart';

/// Handles Cashfree ₹99 (1 Year Ad-Free Guest Pass + Moiety Checker) payment execution and Firestore persistence.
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
    required BuildContext context,
    required String name,
    required String phone,
    required VoidCallback onSuccess,
    required ValueChanged<String> onFailure,
  }) async {
    final orderId = 'KM_GUEST99_${DateTime.now().millisecondsSinceEpoch}';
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
      context: context,
      orderId: orderId, orderAmount: 99.0, customerId: userId,
      customerPhone: phone, customerName: name, customerEmail: email,
      planName: '1 Year Ad-Free Guest Pass + Moiety Checker', tierName: 'GuestPass99', durationMonths: 12,
      onSuccess: () async {
        try {
          final passUntilIso = DateTime.now().add(const Duration(days: 365)).toIso8601String();
          final passData = {
            'guest_ad_free': true,
            'guest_pass_until': passUntilIso,
            'moiety_pass_active': true,
            'moiety_pass_until': passUntilIso,
            'guest_pass_order_id': orderId,
            'updated_at': FieldValue.serverTimestamp(),
          };

          if (user?.uid != null && user!.uid.isNotEmpty) {
            await FirebaseFirestore.instance.collection('users').doc(user.uid).set(passData, SetOptions(merge: true));
            await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(user.uid).set(passData, SetOptions(merge: true));
          }
          if (email.isNotEmpty) {
            await FirebaseFirestore.instance.collection('users').doc(email).set(passData, SetOptions(merge: true));
            await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(email).set(passData, SetOptions(merge: true));
            await FirebaseFirestore.instance.collection('approved_emails').doc(email).set(passData, SetOptions(merge: true));
          }

          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('guest_ad_free', true);
          await prefs.setString('guest_pass_until', passUntilIso);
          await prefs.setBool('moiety_pass_active', true);
          await prefs.setString('moiety_pass_until', passUntilIso);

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
