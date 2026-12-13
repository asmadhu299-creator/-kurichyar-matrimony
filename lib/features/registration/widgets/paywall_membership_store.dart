import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/profile_email_lookup_helper.dart';

/// Builds and persists ₹29 Public Hub Lifetime Membership records in Firestore.
class PaywallMembershipStore {
  static Map<String, dynamic> buildPayload({
    required String userId,
    required String orderId,
    required String name,
    required String phone,
    required String normalizedEmail,
    required String paymentStatus,
    String? failureReason,
  }) => {
    'id': orderId,
    'user_id': userId,
    'order_id': orderId,
    'payment_id': orderId,
    'full_name': name.trim(),
    'phone_number': phone.trim(),
    'phone': phone.trim(),
    'email': ProfileEmailLookupHelper.normalizeEmail(normalizedEmail),
    'amount': 29,
    'currency': 'INR',
    'payment_status': paymentStatus,
    'status': paymentStatus,
    'is_lifetime_paid': paymentStatus == 'PAID',
    'gateway': 'CASHFREE',
    'plan_tier': 'Lifetime',
    'plan_name': 'കുറിച്ച്യർ പബ്ലിക് ഹബ് ലൈഫ്ടൈം മെമ്പർഷിപ്പ്',
    'membership_type': 'public_hub_lifetime',
    if (failureReason != null) 'failure_reason': failureReason,
  };

  static Future<void> saveRecord(
    String userId,
    String orderId,
    Map<String, dynamic> payload,
  ) async {
    final db = FirebaseFirestore.instance;
    final withTime = {
      ...payload,
      'updated_at': FieldValue.serverTimestamp(),
      if (payload['payment_status'] == 'INITIATED') 'created_at': FieldValue.serverTimestamp(),
      if (payload['payment_status'] == 'PAID') 'paid_at': FieldValue.serverTimestamp(),
    };
    await db.collection('public_hub_memberships').doc(orderId).set(withTime, SetOptions(merge: true));
    await db.collection('user_payments').doc(orderId).set(withTime, SetOptions(merge: true));
    if (payload['payment_status'] == 'PAID') {
      await db.collection('users_core').doc(userId).set({
        'id': userId,
        'full_name': payload['full_name'],
        'phone_number': payload['phone_number'],
        'email': payload['email'],
        'amount': 29,
        'payment_status': 'PAID',
        'is_lifetime_paid': true,
        'payment_id': orderId,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }
}
