import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../backend/canonical_identity.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';
import 'registration_route_helper.dart';
import 'session_identity_guard.dart';

/// Evaluates aggregated Firestore registration candidates and syncs local session flags.
class EmailRegistrationStatusEval {
  static Future<UserRegistrationResult> evaluate({
    required List<Map<String, dynamic>> candidates,
    required SharedPreferences prefs,
    String? fallbackUid,
    String? fallbackEmail,
  }) async {
    final orderedCandidates = List<Map<String, dynamic>>.from(candidates);
    final hintEmail = SessionIdentityGuard.cleanEmail(fallbackEmail);
    int priorityFor(Map<String, dynamic> c) {
      if (CanonicalIdentity.isKinshipOnlyMap(c)) return 5;
      final col = (c['_col'] ?? '').toString();
      final docId = (c['_id'] ?? '').toString().trim().toLowerCase();
      final docEmail = SessionIdentityGuard.cleanEmail(
        (c['email'] ?? c['real_email'] ?? c['email_uid'])?.toString(),
      );
      if (col == 'kurichiyar_profiles') {
        if ((hintEmail.isNotEmpty && docId == hintEmail) ||
            (docEmail.isNotEmpty && docId == docEmail) ||
            CanonicalIdentity.isApprovedMap(c)) {
          return 0;
        }
        return 1;
      }
      if (col == 'users') return 2;
      if (col == 'profiles') return 3;
      return 4;
    }

    orderedCandidates.sort((a, b) => priorityFor(a).compareTo(priorityFor(b)));

    final merged = <String, dynamic>{};
    for (final c in orderedCandidates) {
      c.forEach((k, v) {
        if (v == null) return;
        final vStr = v.toString().trim();
        if (vStr.isEmpty || vStr == 'null' || vStr == 'undefined') return;

        // Non-destructive merge: preserve higher-priority/existing non-empty profile fields.
        if (!merged.containsKey(k) || (merged[k]?.toString().trim().isEmpty ?? true)) {
          merged[k] = v;
        } else if (v is List && (merged[k] is! List || (merged[k] as List).isEmpty)) {
          merged[k] = v;
        } else if (v is Map && (merged[k] is! Map || (merged[k] as Map).isEmpty)) {
          merged[k] = v;
        }
      });
    }
    final rawEff =
        (orderedCandidates.first['_id'] ?? fallbackUid)?.toString().trim() ?? '';
    final effEmail = SessionIdentityGuard.cleanEmail(
      merged['email']?.toString() ??
          merged['email_uid']?.toString() ??
          fallbackEmail,
    );
    final resolvedEff = CanonicalIdentity.resolveEmailUid(
      email: effEmail,
      fallbackUid: rawEff,
      rawData: merged,
    );
    final eff = resolvedEff.isNotEmpty ? resolvedEff : null;
    if (eff != null && CanonicalIdentity.isRealEmail(eff)) {
      if ((merged['auth_uid'] ?? '').toString().trim().isEmpty &&
          rawEff.isNotEmpty &&
          rawEff != eff &&
          !CanonicalIdentity.isRealEmail(rawEff)) {
        merged['auth_uid'] = rawEff;
      }
      merged['id'] = eff;
      merged['uid'] = eff;
      merged['user_id'] = eff;
      merged['email_uid'] = eff;
      if (effEmail.isNotEmpty) {
        merged['email'] = effEmail;
      } else {
        merged['email'] = eff;
      }
    }
    final nonKinshipCandidates = candidates
        .where((c) => !CanonicalIdentity.isKinshipOnlyMap(c))
        .toList();
    final evalCandidates =
        nonKinshipCandidates.isNotEmpty ? nonKinshipCandidates : candidates;

    final kurichiyarDocs = evalCandidates
        .where((c) => (c['_col'] ?? '').toString() == 'kurichiyar_profiles')
        .toList();
    final primaryDocs = evalCandidates.where((c) {
      final col = (c['_col'] ?? '').toString();
      return col == 'kurichiyar_profiles' || col == 'users' || col == 'profiles';
    }).toList();

    bool isExplicitRejectedOrDeleted(Map<String, dynamic> c) {
      if (ProfileEmailLookupHelper.isDeletedMap(c) || c['is_rejected'] == true) {
        return true;
      }
      final r = (c['approval_status'] ??
              c['approvalStatus'] ??
              c['account_status'] ??
              c['status'] ??
              '')
          .toString()
          .toLowerCase()
          .trim();
      return r == 'rejected' || r == 'denied' || r == 'declined';
    }

    bool isExplicitPendingOrRejected(Map<String, dynamic> c) {
      if (CanonicalIdentity.isApprovedMap(c)) {
        return false;
      }
      final r = (c['approval_status'] ??
              c['approvalStatus'] ??
              c['account_status'] ??
              c['status'] ??
              '')
          .toString()
          .toLowerCase()
          .trim();
      if (const {
        'pending',
        'pending_review',
        'pending review',
        'pending_approval',
        'pending approval',
        'verification pending',
        'verification_pending',
        'awaiting_approval',
        'awaiting approval',
        'under_verification',
        'adminreview',
        'agentreview',
        'submitted',
        'rejected',
      }.contains(r)) {
        return true;
      }
      return c['is_approved'] == false ||
          c['isApproved'] == false ||
          c['admin_approved'] == false ||
          c['approved'] == false ||
          c['is_rejected'] == true;
    }

    final canonicalKurichiyarDocs =
        eff != null && CanonicalIdentity.isRealEmail(eff)
            ? kurichiyarDocs
                .where(
                  (c) => (c['_id'] ?? '').toString().trim().toLowerCase() == eff,
                )
                .toList()
            : const <Map<String, dynamic>>[];

    final bool primaryBlocksApproval = kurichiyarDocs.isNotEmpty
        ? (canonicalKurichiyarDocs.isNotEmpty
            ? (canonicalKurichiyarDocs.any(isExplicitPendingOrRejected) ||
                kurichiyarDocs.any(isExplicitRejectedOrDeleted))
            : kurichiyarDocs.any(isExplicitPendingOrRejected))
        : primaryDocs.any(isExplicitPendingOrRejected);

    final bool onlyKinshipDocs =
        nonKinshipCandidates.isEmpty && candidates.isNotEmpty;

    final anyApproved = !onlyKinshipDocs &&
        !primaryBlocksApproval &&
        (kurichiyarDocs.isNotEmpty
            ? kurichiyarDocs.any(CanonicalIdentity.isApprovedMap)
            : (primaryDocs.isNotEmpty
                ? primaryDocs.any(CanonicalIdentity.isApprovedMap)
                : evalCandidates.any((c) {
                    final col = (c['_col'] ?? '').toString();
                    if (col == 'email_lookup' ||
                        col == 'approved_emails' ||
                        col == 'approvals') {
                      return false;
                    }
                    return CanonicalIdentity.isApprovedMap(c);
                  })));
    final raw = (merged['approval_status'] ?? merged['status'] ?? merged['account_status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();

    final isDeleted = candidates.any(ProfileEmailLookupHelper.isDeletedMap) ||
        raw == 'deleted' ||
        raw == 'deleted_by_admin' ||
        (!anyApproved &&
            ((eff != null && LocalCacheService.instance.isProfileDeleted(eff)) ||
                (rawEff.isNotEmpty &&
                    LocalCacheService.instance.isProfileDeleted(rawEff))));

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
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: eff,
        email: effEmail,
        consentAccepted: CanonicalIdentity.hasWaitingConsentAccepted(merged),
      );
      if (eff != null) await LocalCacheService.instance.unmarkProfileDeleted(eff);
      if (rawEff.isNotEmpty && rawEff != eff) {
        await LocalCacheService.instance.unmarkProfileDeleted(rawEff);
      }
    } else if (status == 'pending') {
      await SessionIdentityGuard.markPendingSubmission(
        prefs,
        uid: eff ?? '',
        email: effEmail,
      );
    } else if (status == 'rejected') {
      await prefs.remove('approved_owner_uid');
      await prefs.remove('approved_owner_email');
      await prefs.setString('approval_status', 'rejected');
      await prefs.setBool('is_approved', false);
      await prefs.setBool('isApproved', false);
      await prefs.setBool('is_registered', false);
      await prefs.setBool('registration_submitted', false);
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
