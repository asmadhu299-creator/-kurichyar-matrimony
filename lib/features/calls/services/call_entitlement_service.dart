import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/unlocked_contacts_provider.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/services/verified_entitlement_registry.dart';

/// Result of verifying whether a user has paid/unlocked calling access.
class CallAccessResult {
  final bool allowed;
  final String titleMl;
  final String messageMl;
  final bool hasPaidPlan;
  final bool hasUnlockedContact;

  const CallAccessResult({
    required this.allowed,
    this.titleMl = '',
    this.messageMl = '',
    this.hasPaidPlan = false,
    this.hasUnlockedContact = false,
  });
}

/// Enforces Paid Call Access for 1-to-1 audio/video calling.
/// Fails closed if user lacks an active paid plan or contact unlock.
class CallEntitlementService {
  CallEntitlementService._();
  static final CallEntitlementService instance = CallEntitlementService._();

  /// Checks synchronously whether [user] currently holds a valid paid/unlocked plan.
  static bool isPaidProfile(UserProfile? user) {
    return user != null &&
        user.id.trim().isNotEmpty &&
        user.id != 'guest' &&
        VerifiedEntitlementRegistry.isActiveFor(user);
  }

  /// Verifies paid/unlocked calling entitlement before placing or connecting a call.
  Future<CallAccessResult> verifyCallAccess({
    required String currentUserId,
    required String targetUserId,
    bool isCaller = true,
    bool isAdmin = false,
    UnlockedContactsProvider? unlockedProvider,
    String? callId,
    UserProfile? currentProfileOverride,
  }) async {
    final uid = currentUserId.trim();
    final targetId = targetUserId.trim();
    if (uid.isEmpty || uid == 'guest') return _deniedResult();

    final localUser = currentProfileOverride ?? MockData().currentUser;
    if (localUser != null && localUser.id == uid && isPaidProfile(localUser)) {
      return const CallAccessResult(allowed: true, hasPaidPlan: true);
    }
    try {
      final db = FirebaseFirestore.instance;
      if (await _hasPaidDoc(db, uid)) {
        return const CallAccessResult(allowed: true, hasPaidPlan: true);
      }
      if (targetId.isNotEmpty && await _isContactUnlockedRemote(db, uid, targetId)) {
        return const CallAccessResult(allowed: true, hasUnlockedContact: true);
      }
      if (!isCaller && callId != null && callId.isNotEmpty) {
        if (await _isAuthorizedIncomingSession(db, callId, uid)) {
          return const CallAccessResult(allowed: true, hasPaidPlan: true);
        }
      }
    } catch (e) {
      debugPrint('[CallEntitlementService] Access check failed safely: $e');
    }
    return _deniedResult();
  }

  Future<bool> _hasPaidDoc(FirebaseFirestore db, String uid) async {
    final profile = MockData().currentUser;
    if (profile == null || profile.id != uid) return false;
    final entitlement = await db
        .collection('subscription_entitlements')
        .doc(profile.email.trim().toLowerCase())
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 3));
    final data = entitlement.data();
    if (!entitlement.exists ||
        data == null ||
        data['payment_verified'] != true ||
        data['verified_by'] != 'SERVER_PAYMENT_VERIFIER' ||
        data['status']?.toString().toLowerCase().trim() != 'active') {
      return false;
    }
    if (data['is_lifetime_paid'] == true) return true;
    final expiry = data['expires_at'];
    final end = expiry is Timestamp
        ? expiry.toDate()
        : DateTime.tryParse(expiry?.toString() ?? '');
    return end != null && end.isAfter(DateTime.now());
  }

  Future<bool> _isContactUnlockedRemote(FirebaseFirestore db, String uid, String targetId) async {
    final doc = await db.collection('unlocked_contacts').doc('${uid}_$targetId').get().timeout(const Duration(seconds: 3));
    if (doc.exists) return true;
    final q = await db.collection('unlocked_contacts').where('user_id', isEqualTo: uid).where('target_user_id', isEqualTo: targetId).limit(1).get().timeout(const Duration(seconds: 3));
    return q.docs.isNotEmpty;
  }

  Future<bool> _isAuthorizedIncomingSession(FirebaseFirestore db, String callId, String receiverId) async {
    final doc = await db.collection('call_sessions').doc(callId).get().timeout(const Duration(seconds: 3));
    final data = doc.data();
    if (data == null) return false;
    return data['paid_access_verified'] == true && data['caller_id']?.toString() != receiverId;
  }

  CallAccessResult _deniedResult() => const CallAccessResult(
        allowed: false,
        titleMl: 'പെയ്ഡ് കോൾ ആക്സസ് ആവശ്യമാണ് 🔒',
        messageMl: 'ഓഡിയോ / വീഡിയോ കോൾ ചെയ്യുന്നതിന് സജീവമായ പെയ്ഡ് പ്ലാൻ അല്ലെങ്കിൽ കോൺടാക്റ്റ് അൺലോക്ക് ആവശ്യമാണ്. പ്ലാൻ അപ്‌ഗ്രേഡ് ചെയ്യുക.',
      );
}
