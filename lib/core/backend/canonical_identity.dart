import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/email_helper.dart';

/// Single canonical source of truth for email-derived UIDs,
/// strict identity matching, and strict Admin approval state evaluation.
class CanonicalIdentity {
  CanonicalIdentity._();

  static const List<String> primaryCollections = [
    'kurichiyar_profiles',
    'users',
    'profiles',
  ];

  static const List<String> allCollections = [
    'kurichiyar_profiles',
    'users',
    'profiles',
    'approved_emails',
    'email_lookup',
    'approvals',
  ];

  static String normalizeEmail(String? raw) => (raw ?? '').toLowerCase().trim();

  static bool isRealEmail(String? raw) {
    final clean = normalizeEmail(raw);
    return clean.isNotEmpty && clean.contains('@') && !isSyntheticEmail(clean);
  }

  /// Always prioritizes a real email as the canonical email-derived UID.
  static String resolveEmailUid({
    String? email,
    String? fallbackUid,
    Map<String, dynamic>? rawData,
  }) {
    for (final candidate in [
      email,
      rawData?['email_uid']?.toString(),
      rawData?['email']?.toString(),
      rawData?['real_email']?.toString(),
    ]) {
      final clean = normalizeEmail(candidate);
      if (isRealEmail(clean)) return clean;
    }
    return (fallbackUid ?? '').trim();
  }

  static bool matchesMap(
    Map<String, dynamic> map, {
    String? uid,
    String? email,
  }) {
    final targetEmail = normalizeEmail(email);
    final targetUid = (uid ?? '').trim();
    final mapEmail = normalizeEmail(
      (map['email'] ?? map['real_email'] ?? map['email_address'])?.toString(),
    );
    final mapEmailUid = normalizeEmail(map['email_uid']?.toString());
    final mapId = (map['id'] ??
            map['uid'] ??
            map['user_id'] ??
            map['_id'] ??
            '')
        .toString()
        .trim();

    if (isRealEmail(targetEmail)) {
      if (isRealEmail(mapEmail) && mapEmail != targetEmail) return false;
      if (mapEmailUid.isNotEmpty && mapEmailUid != targetEmail) return false;
      if (mapEmail == targetEmail ||
          mapEmailUid == targetEmail ||
          mapId.toLowerCase().trim() == targetEmail) {
        return true;
      }
      return targetUid.isNotEmpty &&
          mapId.isNotEmpty &&
          mapId == targetUid &&
          !isRealEmail(mapEmail) &&
          mapEmailUid.isEmpty;
    }

    return targetUid.isNotEmpty && mapId.isNotEmpty && mapId == targetUid;
  }

  static bool isDeletedMap(Map<String, dynamic> data) {
    final raw = (data['approval_status'] ??
            data['account_status'] ??
            data['status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    return data['is_deleted'] == true ||
        data['isDeleted'] == true ||
        raw == 'deleted' ||
        raw == 'deleted_by_admin';
  }

  static bool isKinshipOnlyMap(Map<String, dynamic> data) =>
      data['is_kinship_only'] == true ||
      data['registration_type']?.toString().toLowerCase().trim() ==
          'family_tree' ||
      data['role']?.toString().toLowerCase().trim() == 'family_tree';

  /// Strict single-pass approval evaluation:
  /// Returns `true` ONLY when BOTH explicit boolean (`is_approved`/`isApproved == true`)
  /// AND `approval_status == 'approved'` hold without pending/rejected/deleted/blocked flags.
  static bool isApprovedMap(Map<String, dynamic> data) {
    if (isDeletedMap(data)) return false;

    final blocked = data['is_blocked'] == true ||
        data['isBlocked'] == true ||
        data['is_banned'] == true ||
        data['isBanned'] == true ||
        data['is_rejected'] == true;
    if (blocked) return false;

    final mode = (data['screenMode'] ??
            data['screen_mode'] ??
            data['current_screen'] ??
            data['app_screen_override'] ??
            data['mode'] ??
            data['user_mode'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    if (mode == 'pending' ||
        mode == 'waiting' ||
        mode == 'guest' ||
        mode == 'blocked') {
      return false;
    }

    if (data['is_approved'] == false) return false;

    final approvalStatus =
        (data['approval_status'] ?? data['approvalStatus'] ?? '')
            .toString()
            .toLowerCase()
            .trim();
    final canonicalDoubleApproved =
        _isTrue(data['is_approved']) && approvalStatus == 'approved';

    if (!canonicalDoubleApproved) {
      final explicitFalse = data['isApproved'] == false ||
          data['admin_approved'] == false ||
          data['approved'] == false;
      if (explicitFalse) return false;
    }

    final secondaryRejected = const {
      'rejected',
      'denied',
      'declined',
      'banned',
    };
    final secondaryFields = [
      data['status'],
      data['account_status'],
      data['accountStatus'],
      data['registration_status'],
    ];
    for (final val in secondaryFields) {
      final s = (val ?? '').toString().toLowerCase().trim();
      if (secondaryRejected.contains(s)) return false;
    }

    final raw = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['account_status'] ??
            data['accountStatus'] ??
            data['status'] ??
            data['registration_status'] ??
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
      'in_review',
      'in review',
      'under_review',
      'under review',
      'adminreview',
      'agentreview',
      'under_verification',
      'submitted',
      'incomplete',
      'unverified',
      'review',
      'rejected',
      'denied',
      'declined',
    }.contains(raw)) {
      return false;
    }

    final flag = _isTrue(data['is_approved']) || _isTrue(data['isApproved']);
    return flag && approvalStatus == 'approved';
  }

  /// Strict predicate for `isDoubleApproved`: requires BOTH
  /// `is_approved/isApproved == true` AND `approval_status == 'approved'`.
  static bool isStrictlyDoubleApprovedMap(Map<String, dynamic> data) =>
      isApprovedMap(data);

  static Future<Set<String>> findMatchingDocIdsByEmail(
    FirebaseFirestore db,
    String? rawEmail, {
    List<String> collections = allCollections,
  }) async {
    final cleanEmail = normalizeEmail(rawEmail);
    final trimmed = (rawEmail ?? '').trim();
    final ids = <String>{};
    if (cleanEmail.isEmpty) return ids;
    ids.add(cleanEmail);
    try {
      final idx = await db.collection('email_lookup').doc(cleanEmail).get();
      final idxData = idx.data();
      final mapped = (idxData?['uid'] ?? '').toString().trim();
      final mappedAuth = (idxData?['auth_uid'] ?? '').toString().trim();
      if (mapped.isNotEmpty) ids.add(mapped);
      if (mappedAuth.isNotEmpty) ids.add(mappedAuth);
    } catch (_) {}
    final queries = {cleanEmail, if (trimmed.isNotEmpty) trimmed};
    for (final col in collections) {
      for (final candidate in queries) {
        try {
          final snap = await db
              .collection(col)
              .where('email', isEqualTo: candidate)
              .get();
          for (final d in snap.docs) {
            ids.add(d.id);
          }
        } catch (_) {}
      }
    }
    return ids;
  }

  static bool hasWaitingConsentAccepted(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return false;
    return _isTrue(data['waiting_consent_accepted']) ||
        _isTrue(data['waitingConsentAccepted']);
  }

  static bool isAdminMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return false;
    if (isDeletedMap(data) || isKinshipOnlyMap(data)) return false;
    if (_isTrue(data['is_banned']) ||
        _isTrue(data['is_blocked']) ||
        _isTrue(data['isBlocked']) ||
        _isTrue(data['is_rejected'])) {
      return false;
    }
    if (data['is_approved'] == false ||
        data['isApproved'] == false ||
        data['admin_approved'] == false) {
      return false;
    }
    final raw = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['account_status'] ??
            data['accountStatus'] ??
            data['status'] ??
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
      'in_review',
      'in review',
      'under_review',
      'under review',
      'adminreview',
      'agentreview',
      'under_verification',
      'submitted',
      'incomplete',
      'unverified',
      'review',
      'rejected',
      'denied',
      'declined',
    }.contains(raw)) {
      return false;
    }
    final role = (data['role'] ?? '').toString().toLowerCase().trim();
    return role == 'admin' ||
        role == 'super_admin' ||
        _isTrue(data['isAdmin']) ||
        _isTrue(data['is_admin']);
  }

  static Future<
      ({
        bool approved,
        bool hadTransientError,
        bool consentAccepted,
        Map<String, dynamic>? serverData,
      })> verifyDoubleApproval({
    required FirebaseFirestore db,
    required String emailUid,
    Map<String, dynamic>? primaryData,
    bool requireWaitingConsent = true,
  }) async {
    final cleanId = emailUid.trim();
    if (cleanId.isEmpty) {
      return (
        approved: false,
        hadTransientError: false,
        consentAccepted: false,
        serverData: null,
      );
    }

    final candidateEmail = normalizeEmail(
      isRealEmail(cleanId)
          ? cleanId
          : (primaryData?['email'] ??
                  primaryData?['real_email'] ??
                  primaryData?['email_uid'])
              ?.toString(),
    );
    final matchEmail = isRealEmail(candidateEmail) ? candidateEmail : null;

    if (primaryData != null && primaryData.isNotEmpty) {
      if (isDeletedMap(primaryData) || isKinshipOnlyMap(primaryData)) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: hasWaitingConsentAccepted(primaryData),
          serverData: primaryData,
        );
      }
      if (!isStrictlyDoubleApprovedMap(primaryData)) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: hasWaitingConsentAccepted(primaryData),
          serverData: primaryData,
        );
      }
      if (requireWaitingConsent && !hasWaitingConsentAccepted(primaryData)) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: false,
          serverData: primaryData,
        );
      }
      if (!matchesMap(primaryData, uid: cleanId, email: matchEmail)) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: false,
          serverData: primaryData,
        );
      }
    }

    Future<({Map<String, dynamic>? data, String? docId})> fetchServerProfile() async {
      Map<String, dynamic>? verifiedData;
      String? verifiedDocId;

      if (matchEmail != null) {
        final emailDoc = await db
            .collection('kurichiyar_profiles')
            .doc(matchEmail)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 5));
        if (emailDoc.exists &&
            emailDoc.data() != null &&
            !isKinshipOnlyMap(emailDoc.data()!)) {
          verifiedData = emailDoc.data();
          verifiedDocId = emailDoc.id;
        }
      }

      if (verifiedData == null && cleanId != matchEmail) {
        final directDoc = await db
            .collection('kurichiyar_profiles')
            .doc(cleanId)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 5));
        if (directDoc.exists &&
            directDoc.data() != null &&
            !isKinshipOnlyMap(directDoc.data()!)) {
          verifiedData = directDoc.data();
          verifiedDocId = directDoc.id;
        }
      }

      if (verifiedData == null && matchEmail != null) {
        final snap = await db
            .collection('kurichiyar_profiles')
            .where('email', isEqualTo: matchEmail)
            .limit(5)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 5));
        for (final doc in snap.docs) {
          final docData = doc.data();
          if (isKinshipOnlyMap(docData)) continue;
          if (verifiedData == null ||
              doc.id == matchEmail ||
              (isApprovedMap(docData) && !isApprovedMap(verifiedData))) {
            verifiedData = docData;
            verifiedDocId = doc.id;
            if (doc.id == matchEmail) break;
          }
        }
      }
      return (data: verifiedData, docId: verifiedDocId);
    }

    try {
      // When primaryData is omitted, execute an initial server read first so
      // two independent server reads validate approval cleanly.
      if (primaryData == null || primaryData.isEmpty) {
        final firstPass = await fetchServerProfile();
        if (firstPass.data == null || firstPass.data!.isEmpty) {
          return (
            approved: false,
            hadTransientError: false,
            consentAccepted: false,
            serverData: null,
          );
        }
        final firstNorm = <String, dynamic>{
          ...firstPass.data!,
          if ((firstPass.data!['id'] ?? '').toString().trim().isEmpty &&
              firstPass.docId != null)
            'id': firstPass.docId,
        };
        final firstEmail = normalizeEmail(
          matchEmail ??
              (firstNorm['email'] ??
                      firstNorm['real_email'] ??
                      firstNorm['email_uid'])
                  ?.toString(),
        );
        final firstConsent = hasWaitingConsentAccepted(firstNorm);
        if (isDeletedMap(firstNorm) ||
            isKinshipOnlyMap(firstNorm) ||
            !matchesMap(
              firstNorm,
              uid: cleanId,
              email: isRealEmail(firstEmail) ? firstEmail : null,
            ) ||
            !isStrictlyDoubleApprovedMap(firstNorm) ||
            (requireWaitingConsent && !firstConsent)) {
          return (
            approved: false,
            hadTransientError: false,
            consentAccepted: firstConsent,
            serverData: firstNorm,
          );
        }
      }

      final secondPass = await fetchServerProfile();
      if (secondPass.data == null || secondPass.data!.isEmpty) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: false,
          serverData: null,
        );
      }

      final normalizedMap = <String, dynamic>{
        ...secondPass.data!,
        if ((secondPass.data!['id'] ?? '').toString().trim().isEmpty &&
            secondPass.docId != null)
          'id': secondPass.docId,
      };
      final verifiedEmail = normalizeEmail(
        matchEmail ??
            (normalizedMap['email'] ??
                    normalizedMap['real_email'] ??
                    normalizedMap['email_uid'])
                ?.toString(),
      );
      final consentOk = hasWaitingConsentAccepted(normalizedMap);
      if (isDeletedMap(normalizedMap) || isKinshipOnlyMap(normalizedMap)) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: consentOk,
          serverData: normalizedMap,
        );
      }
      if (!matchesMap(
        normalizedMap,
        uid: cleanId,
        email: isRealEmail(verifiedEmail) ? verifiedEmail : null,
      )) {
        return (
          approved: false,
          hadTransientError: false,
          consentAccepted: false,
          serverData: normalizedMap,
        );
      }
      final approvedOk = isStrictlyDoubleApprovedMap(normalizedMap) &&
          (!requireWaitingConsent || consentOk);
      return (
        approved: approvedOk,
        hadTransientError: false,
        consentAccepted: consentOk,
        serverData: normalizedMap,
      );
    } catch (_) {
      return (
        approved: false,
        hadTransientError: true,
        consentAccepted: false,
        serverData: null,
      );
    }
  }

  /// Unified Single Gate predicate ("ഒറ്റ കോഡ്"):
  /// Returns `true` ONLY when [data] is non-deleted, non-kinship-only,
  /// matches email-derived identity ([uid]/[email]), satisfies strict admin
  /// double-flag approval (`is_approved == true && approval_status == 'approved'`),
  /// and satisfies waiting consent (`waiting_consent_accepted == true`) when required.
  static bool isMainScreenEligibleMap(
    Map<String, dynamic> data, {
    String? uid,
    String? email,
    bool requireWaitingConsent = true,
  }) {
    if (data.isEmpty || isDeletedMap(data) || isKinshipOnlyMap(data)) {
      return false;
    }
    if (!matchesMap(data, uid: uid, email: email)) {
      return false;
    }
    if (!isApprovedMap(data)) {
      return false;
    }
    if (requireWaitingConsent && !hasWaitingConsentAccepted(data)) {
      return false;
    }
    return true;
  }

  /// Performs a strict second-pass approval check directly against
  /// `kurichiyar_profiles`. Fails closed (`false`) if deleted, kinship-only,
  /// identity-mismatched, unapproved (`is_approved == true && approval_status == 'approved'`),
  /// missing waiting consent, missing doc, or when offline/read fails.
  static Future<bool> isDoubleApproved({
    required FirebaseFirestore db,
    required String emailUid,
    required Map<String, dynamic> primaryData,
    bool requireWaitingConsent = true,
  }) async {
    if (primaryData.isEmpty) return false;
    final res = await verifyDoubleApproval(
      db: db,
      emailUid: emailUid,
      primaryData: primaryData,
      requireWaitingConsent: requireWaitingConsent,
    );
    return res.approved;
  }

  static bool _isTrue(dynamic v) =>
      v == true || v == 1 || v?.toString().toLowerCase().trim() == 'true';
}

