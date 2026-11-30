import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';
import 'registration_route_helper.dart';

/// Evaluates aggregated Firestore registration candidates and syncs local session flags.
class EmailRegistrationStatusEval {
  static Future<UserRegistrationResult> evaluate({
    required List<Map<String, dynamic>> candidates,
    required SharedPreferences prefs,
    String? fallbackUid,
  }) async {
    final merged = <String, dynamic>{};
    for (final c in candidates) {
      c.forEach((k, v) {
        if (v == null) return;
        final vStr = v.toString().trim();
        if (vStr.isEmpty || vStr == 'null' || vStr == 'undefined') return;

        // Non-destructive merge: preserve existing non-empty profile fields (photos, tharavadu, name, age, etc.)
        if (!merged.containsKey(k) || (merged[k]?.toString().trim().isEmpty ?? true)) {
          merged[k] = v;
        } else if (v is List && (merged[k] is! List || (merged[k] as List).isEmpty)) {
          merged[k] = v;
        } else if (v is Map && (merged[k] is! Map || (merged[k] as Map).isEmpty)) {
          merged[k] = v;
        }
      });
    }
    final eff = (candidates.first['_id'] ?? fallbackUid)?.toString();
    final anyApproved = candidates.any(ProfileEmailLookupHelper.isApprovedMap);
    final raw = (merged['approval_status'] ?? merged['status'] ?? merged['account_status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();

    final isDeleted = candidates.any(ProfileEmailLookupHelper.isDeletedMap) ||
        raw == 'deleted' ||
        raw == 'deleted_by_admin' ||
        (!anyApproved && eff != null && LocalCacheService.instance.isProfileDeleted(eff));

    if (isDeleted) {
      await RegistrationRouteHelper.clearStaleSession();
      debugPrint('[EmailRegistrationStatusEval] DEBUG RAW STATUS: "$raw" | DEBUG MAPPED STATUS: "deleted"');
      return UserRegistrationResult(
        isRegistered: false,
        category: RegisteredCategory.none,
        status: 'deleted',
        data: merged,
        effectiveUid: eff,
      );
    }

    final rejected = !anyApproved && (raw == 'rejected' || merged['is_rejected'] == true);
    final isSubmitted = merged['is_submitted'] == true ||
        merged['has_submitted'] == true ||
        merged['is_profile_completed'] == true ||
        merged['registration_submitted'] == true ||
        raw == 'pending' ||
        raw == 'under_verification' ||
        raw == 'adminreview' ||
        raw == 'agentreview';

    final status = rejected
        ? 'rejected'
        : (anyApproved
            ? 'approved'
            : (isSubmitted ? 'pending' : 'unregistered'));

    debugPrint('[EmailRegistrationStatusEval] DEBUG RAW STATUS: "$raw", anyApproved: $anyApproved, isSubmitted: $isSubmitted | DEBUG MAPPED STATUS: "$status"');

    if (status == 'approved') {
      await prefs.setString('approval_status', 'approved');
      await prefs.setBool('is_approved', true);
      await prefs.setBool('isApproved', true);
      await prefs.setBool('registration_submitted', false);
      if (eff != null) await LocalCacheService.instance.unmarkProfileDeleted(eff);
    } else if (status == 'pending' && FirebaseAuth.instance.currentUser != null) {
      await prefs.setString('approval_status', 'pending');
      await prefs.setBool('is_approved', false);
      await prefs.setBool('isApproved', false);
    } else if (status == 'unregistered') {
      await RegistrationRouteHelper.clearStaleSession();
      return UserRegistrationResult(
        isRegistered: false,
        category: RegisteredCategory.none,
        status: 'unregistered',
        data: merged,
        effectiveUid: eff,
      );
    }

    return UserRegistrationResult(
      isRegistered: true,
      category: RegisteredCategory.matrimonial,
      status: status,
      data: merged,
      effectiveUid: eff,
    );
  }
}
