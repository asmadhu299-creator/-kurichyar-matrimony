import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'profile_email_lookup_helper.dart';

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
    final bool guestAdFree = data['guest_ad_free'] == true ||
        data['guestAdFree'] == true ||
        data['is_ad_free'] == true ||
        data['isAdFree'] == true;

    final bool moietyPassActive = data['moiety_pass_active'] == true ||
        data['moietyPassActive'] == true ||
        data['moiety_pass'] == 'active';

    final rawGuestUntil = data['guest_pass_until'] ??
        data['guestPassUntil'] ??
        data['guest_pass_expiry'] ??
        data['guestPassExpiry'];

    final rawMoietyUntil = data['moiety_pass_until'] ??
        data['moietyPassUntil'] ??
        data['moiety_pass_expiry'] ??
        data['moietyPassExpiry'];

    final tier = (data['subscription_tier'] ??
            data['subscriptionTier'] ??
            data['plan_tier'] ??
            data['planTier'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();

    final isPremium = tier == 'tier1' ||
        tier == 'tier2' ||
        tier == 'tier3' ||
        tier == 'premium' ||
        tier == 'vip' ||
        tier == 'guest_pass' ||
        tier == 'moiety_pass';

    final bool isGuestPassValid = isPremium ||
        guestAdFree ||
        isTimestampActive(rawGuestUntil);

    final bool isMoietyPassValid = isPremium ||
        moietyPassActive ||
        isGuestPassValid ||
        isTimestampActive(rawMoietyUntil);

    return UserPlanEntitlements(
      isAdFreeGuest: isGuestPassValid,
      hasUnlimitedMoietyChecker: isMoietyPassValid,
    );
  }

  /// Evaluates active entitlements by normalized email and UID.
  Future<UserPlanEntitlements> resolveEntitlements() async {
    final prefs = await SharedPreferences.getInstance();

    final authUser = FirebaseAuth.instance.currentUser;
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      authUser?.email ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email'),
    );
    final uid = authUser?.uid.trim() ?? '';

    // 1. Local Cache check first
    final bool localAdFree = prefs.getBool('guest_ad_free') == true;
    final bool localMoietyActive = prefs.getBool('moiety_pass_active') == true;
    final localGuestUntil = prefs.getString('guest_pass_until');
    final localMoietyUntil = prefs.getString('moiety_pass_until');

    if (localAdFree ||
        localMoietyActive ||
        isTimestampActive(localGuestUntil) ||
        isTimestampActive(localMoietyUntil)) {
      final bool isGuestValid = localAdFree || isTimestampActive(localGuestUntil);
      final bool isMoietyValid = localMoietyActive || isGuestValid || isTimestampActive(localMoietyUntil);
      return UserPlanEntitlements(
        isAdFreeGuest: isGuestValid,
        hasUnlimitedMoietyChecker: isMoietyValid,
      );
    }

    if (uid.isEmpty && cleanEmail.isEmpty) {
      return const UserPlanEntitlements();
    }

    // 2. Query Firestore documents by UID and clean email
    final targets = <String>{if (uid.isNotEmpty) uid, if (cleanEmail.isNotEmpty) cleanEmail};

    for (final docId in targets) {
      for (final col in const ['kurichiyar_profiles', 'users', 'approved_emails']) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection(col)
              .doc(docId)
              .get(const GetOptions(source: Source.serverAndCache));

          if (doc.exists && doc.data() != null) {
            final parsed = parseFromMap(doc.data()!);
            if (parsed.isAdFreeGuest || parsed.hasUnlimitedMoietyChecker) {
              if (parsed.isAdFreeGuest) await prefs.setBool('guest_ad_free', true);
              if (parsed.hasUnlimitedMoietyChecker) await prefs.setBool('moiety_pass_active', true);
              return parsed;
            }
          }
        } catch (e) {
          debugPrint('InAppPlanSyncService doc lookup note: $e');
        }
      }
    }

    return const UserPlanEntitlements();
  }
}
