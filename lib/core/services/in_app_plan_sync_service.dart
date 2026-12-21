import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../backend/canonical_identity.dart';

/// User plan entitlement status for Guest Ad-Free & Moiety Checker passes.
class UserPlanEntitlements {
  final bool isAdFreeGuest;
  final bool hasUnlimitedMoietyChecker;

  const UserPlanEntitlements({
    this.isAdFreeGuest = false,
    this.hasUnlimitedMoietyChecker = false,
  });
}

/// Realtime Service syncing plan entitlements (₹25 & ₹99 annual passes)
/// across Firestore documents (users, kurichiyar_profiles, approved_emails)
/// and local SharedPreferences by UID and normalized email (`email.toLowerCase().trim()`).
class InAppPlanSyncService {
  InAppPlanSyncService._();
  static final InAppPlanSyncService instance = InAppPlanSyncService._();

  static bool isTimestampActive(dynamic raw) {
    if (raw == null) return false;
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (raw is int) dt = DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) dt = DateTime.tryParse(raw);
    if (dt == null) return false;
    return dt.isAfter(DateTime.now());
  }

  static UserPlanEntitlements parseFromMap(Map<String, dynamic> data) {
    if (data['payment_verified'] != true ||
        data['verified_by'] != 'SERVER_PAYMENT_VERIFIER' ||
        data['status']?.toString().toLowerCase().trim() != 'active') {
      return const UserPlanEntitlements();
    }
    final expiry = data['expires_at'];
    final lifetime = data['is_lifetime_paid'] == true;
    if (!lifetime && !isTimestampActive(expiry)) {
      return const UserPlanEntitlements();
    }
    final tier = (data['tier_id'] ?? '').toString().toLowerCase().trim();
    final isGuestPassValid = tier == 'guest_pass';
    final isMoietyPassValid = tier == 'compatibility_pass' ||
        tier == 'guest_pass' ||
        tier == 'gold' || tier == 'tier1' ||
        tier == 'diamond' || tier == 'tier2' ||
        tier == 'platinum' || tier == 'tier3' ||
        tier == 'stealth' || tier == 'lifetime';

    return UserPlanEntitlements(
      isAdFreeGuest: isGuestPassValid,
      hasUnlimitedMoietyChecker: isMoietyPassValid,
    );
  }

  /// Evaluates active entitlements by normalized email and UID.
  Future<UserPlanEntitlements> resolveEntitlements() async {
    if (Firebase.apps.isEmpty) {
      return const UserPlanEntitlements();
    }
    final authUser = FirebaseAuth.instance.currentUser;
    final cleanEmail = CanonicalIdentity.normalizeEmail(authUser?.email);
    if (!CanonicalIdentity.isRealEmail(cleanEmail)) {
      return const UserPlanEntitlements();
    }
    final emailUid = CanonicalIdentity.resolveEmailUid(email: cleanEmail);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('subscription_entitlements')
          .doc(emailUid)
          .get(const GetOptions(source: Source.server));
      final data = doc.data();
      if (!doc.exists || data == null ||
          CanonicalIdentity.normalizeEmail(data['email_uid']?.toString()) != emailUid) {
        return const UserPlanEntitlements();
      }
      return parseFromMap(data);
    } catch (e) {
      debugPrint('InAppPlanSyncService server entitlement lookup failed: $e');
      return const UserPlanEntitlements();
    }
  }
}
