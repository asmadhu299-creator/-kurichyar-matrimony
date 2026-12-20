import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../config/admin_config.dart';
import '../models/models.dart';
import '../models/profile/user_profile_parse_helpers.dart';
import '../services/fcm_token_sync_helper.dart';
import '../utils/mock_data.dart';
import 'canonical_identity.dart';

/// Canonical backend repository for loading, merging by email-derived UID,
/// filtering, and streaming Admin and Agent review queues.
class CanonicalAdminQueueRepository {
  CanonicalAdminQueueRepository._();

  static bool isUserAdmin(UserProfile? user) {
    final fbUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final cleanEmail = CanonicalIdentity.normalizeEmail(
      user?.email.isNotEmpty == true ? user?.email : fbUser?.email,
    );
    final phone =
        user?.guardianPhone ?? user?.publicDisplayNumber ?? fbUser?.phoneNumber;
    final role = (user?.role ?? '').toLowerCase().trim();
    return user?.isAdmin == true ||
        role == 'admin' ||
        role == 'super_admin' ||
        cleanEmail == 'kuricha8@gmail.com' ||
        cleanEmail == 'support@kurichiyar.com' ||
        AdminConfig.isSuperAdmin(phone: phone, email: cleanEmail);
  }

  static Future<List<UserProfile>> fetchQueue({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
    bool assumeAdmin = false,
  }) async {
    if (Firebase.apps.isEmpty) return [];
    final effectiveUser = user ?? MockData().currentUser;
    final isAdmin = assumeAdmin || isUserAdmin(effectiveUser);
    if (!isAdmin &&
        effectiveUser == null &&
        FirebaseAuth.instance.currentUser == null) {
      return [];
    }

    final db = FirebaseFirestore.instance;
    final uidToEmail = await _loadUidToEmailMap(db);
    final rawDocs = <Map<String, dynamic>>[];

    for (final col in CanonicalIdentity.allCollections) {
      if (CanonicalIdentity.primaryCollections.contains(col)) {
        try {
          final pendingSnap = await db
              .collection(col)
              .where('is_approved', isEqualTo: false)
              .limit(300)
              .get(const GetOptions(source: Source.server));
          _appendSnapDocs(rawDocs, col, pendingSnap);
        } catch (_) {}
      }
      try {
        final snap = await _fetchCollectionWithServerFallback(db, col);
        _appendSnapDocs(rawDocs, col, snap);
      } catch (_) {}
    }

    final merged = mergeAndParseDocs(rawDocs, uidToEmail: uidToEmail);
    final filtered = merged
        .where((p) => matchesFilter(
              p,
              isAdmin: isAdmin,
              agentCode: effectiveUser?.agentCode,
              forwardedOnly: forwardedOnly,
              includeAll: includeAll,
            ))
        .toList();
    sortProfiles(filtered);
    return filtered;
  }

  static Stream<List<UserProfile>> watchQueue({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
    bool assumeAdmin = false,
  }) async* {
    if (Firebase.apps.isEmpty) {
      yield [];
      return;
    }
    final controller = StreamController<List<UserProfile>>();
    final subs = <StreamSubscription>[];

    Future<void> emitLatest() async {
      if (controller.isClosed) return;
      final list = await fetchQueue(
        user: user,
        forwardedOnly: forwardedOnly,
        includeAll: includeAll,
        assumeAdmin: assumeAdmin,
      );
      if (!controller.isClosed) controller.add(list);
    }

    for (final col in CanonicalIdentity.primaryCollections) {
      subs.add(FirebaseFirestore.instance
          .collection(col)
          .limit(1)
          .snapshots()
          .listen((_) => emitLatest(), onError: (_) {}));
    }
    unawaited(emitLatest());

    try {
      yield* controller.stream;
    } finally {
      for (final sub in subs) {
        unawaited(sub.cancel());
      }
      await controller.close();
    }
  }

  static List<UserProfile> mergeAndParseDocs(
    List<Map<String, dynamic>> rawDocs, {
    Map<String, String> uidToEmail = const {},
  }) {
    final byKey = <String, Map<String, dynamic>>{};
    for (final raw in rawDocs) {
      final row = Map<String, dynamic>.from(raw);
      if (shouldSkipDoc(row)) continue;

      final docId = (row['_docId'] ?? row['id'] ?? '').toString().trim();
      final existingRawId =
          (row['id'] ?? row['uid'] ?? row['user_id'] ?? docId).toString().trim();
      var cleanEmail = UserProfileParseHelpers.extractNormalizedEmail(row);
      if (cleanEmail.isEmpty) {
        cleanEmail = CanonicalIdentity.normalizeEmail(
          row['email_uid']?.toString() ?? uidToEmail[docId],
        );
        if (CanonicalIdentity.isRealEmail(cleanEmail)) {
          row['email'] = cleanEmail;
        }
      }
      final canonicalEmailUid = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: docId,
        rawData: row,
      );
      if (CanonicalIdentity.isRealEmail(canonicalEmailUid)) {
        if ((row['auth_uid'] ?? '').toString().trim().isEmpty &&
            existingRawId.isNotEmpty &&
            !CanonicalIdentity.isRealEmail(existingRawId)) {
          row['auth_uid'] = existingRawId;
        }
        row['id'] = canonicalEmailUid;
        row['uid'] = canonicalEmailUid;
        row['user_id'] = canonicalEmailUid;
        row['email_uid'] = canonicalEmailUid;
        row['email'] = canonicalEmailUid;
      } else if (canonicalEmailUid.isNotEmpty) {
        row['email_uid'] = canonicalEmailUid;
      }

      final dedupKey = CanonicalIdentity.isRealEmail(canonicalEmailUid)
          ? 'email:$canonicalEmailUid'
          : (CanonicalIdentity.isRealEmail(cleanEmail)
              ? 'email:$cleanEmail'
              : 'id:$docId');
      byKey[dedupKey] =
          byKey.containsKey(dedupKey) ? _mergeMaps(byKey[dedupKey]!, row) : row;
    }
    return [
      for (final row in byKey.values)
        if (!FcmTokenSyncHelper.isFcmOnlyStub(row)) parseSafely(row),
    ];
  }

  static bool shouldSkipDoc(Map<String, dynamic> row) {
    final role = (row['role'] ?? '').toString().toLowerCase().trim();
    if (CanonicalIdentity.isDeletedMap(row) ||
        UserProfileParseHelpers.parseBool(row['is_admin']) ||
        UserProfileParseHelpers.parseBool(row['isAdmin']) ||
        role == 'admin' ||
        role == 'super_admin') {
      return true;
    }
    final bestName = UserProfileParseHelpers.extractBestName(row);
    final email = UserProfileParseHelpers.extractNormalizedEmail(row);
    final phone =
        (row['phone'] ?? row['mobile'] ?? row['guardian_phone'] ?? '')
            .toString()
            .trim();
    if (row['is_draft'] == true &&
        bestName == 'അംഗം' &&
        phone.isEmpty &&
        email.isEmpty) {
      return true;
    }
    return bestName == 'അംഗം' && email.isEmpty && phone.isEmpty;
  }

  static bool matchesFilter(
    UserProfile p, {
    required bool isAdmin,
    String? agentCode,
    required bool forwardedOnly,
    bool includeAll = false,
  }) {
    if (includeAll) {
      if (isAdmin) return true;
      return (agentCode ?? '').trim().isEmpty || p.agentCode == agentCode;
    }
    if (forwardedOnly) {
      final fwd = p.accountStatus == AccountStatus.adminReview ||
          p.accountStatus == AccountStatus.approved ||
          p.isApproved;
      return isAdmin ? fwd : (fwd && p.agentCode == agentCode);
    }
    if (isAdmin) {
      return !p.isApproved &&
          p.accountStatus != AccountStatus.rejected &&
          p.accountStatus != AccountStatus.banned;
    }
    return p.accountStatus == AccountStatus.agentReview &&
        p.agentCode == agentCode;
  }

  static void sortProfiles(List<UserProfile> list) {
    list.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final cmp = bDate.compareTo(aDate);
      return cmp != 0 ? cmp : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  static Future<Map<String, String>> _loadUidToEmailMap(
    FirebaseFirestore db,
  ) async {
    final map = <String, String>{};
    try {
      final snap = await db.collection('email_lookup').limit(500).get();
      for (final doc in snap.docs) {
        final email = CanonicalIdentity.normalizeEmail(
          doc.data()['email']?.toString() ?? doc.id,
        );
        final uid = (doc.data()['uid'] ?? '').toString().trim();
        final authUid = (doc.data()['auth_uid'] ?? '').toString().trim();
        if (uid.isNotEmpty && CanonicalIdentity.isRealEmail(email)) {
          map[uid] = email;
        }
        if (authUid.isNotEmpty && CanonicalIdentity.isRealEmail(email)) {
          map[authUid] = email;
        }
      }
    } catch (_) {}
    return map;
  }

  static void _appendSnapDocs(
    List<Map<String, dynamic>> rawDocs,
    String col,
    QuerySnapshot<Map<String, dynamic>> snap,
  ) {
    for (final doc in snap.docs) {
      final row = Map<String, dynamic>.from(doc.data());
      row['_col'] = col;
      row['_docId'] = doc.id;
      final existingId =
          (row['id'] ?? row['uid'] ?? doc.id).toString().trim();
      final canonicalId = CanonicalIdentity.resolveEmailUid(
        fallbackUid: existingId.isNotEmpty ? existingId : doc.id,
        rawData: row,
      );
      if (CanonicalIdentity.isRealEmail(canonicalId) &&
          existingId.isNotEmpty &&
          !CanonicalIdentity.isRealEmail(existingId) &&
          (row['auth_uid'] ?? '').toString().trim().isEmpty) {
        row['auth_uid'] = existingId;
      }
      row['id'] = canonicalId.isNotEmpty ? canonicalId : doc.id;
      rawDocs.add(row);
    }
  }

  static Future<QuerySnapshot<Map<String, dynamic>>>
      _fetchCollectionWithServerFallback(
    FirebaseFirestore db,
    String col,
  ) async {
    try {
      return await db
          .collection(col)
          .limit(400)
          .get(const GetOptions(source: Source.server));
    } catch (_) {
      return db.collection(col).limit(400).get();
    }
  }

  static Map<String, dynamic> _mergeMaps(
    Map<String, dynamic> base,
    Map<String, dynamic> incoming,
  ) {
    final merged = Map<String, dynamic>.from(base);
    final incomingIsStub = _isLookupStub(incoming);
    final baseIsFull = !_isLookupStub(base);
    incoming.forEach((key, value) {
      if (!_isMeaningful(value)) return;
      final existing = merged[key];
      if (!_isMeaningful(existing) ||
          ((key == 'id' || key == 'uid' || key == 'user_id') &&
              (existing.toString().trim().isEmpty ||
                  (!CanonicalIdentity.isRealEmail(existing.toString()) &&
                      CanonicalIdentity.isRealEmail(value.toString()))))) {
        merged[key] = value;
      } else if (incomingIsStub && baseIsFull) {
        return;
      } else if ((key == 'is_approved' ||
              key == 'isApproved' ||
              key == 'admin_approved') &&
          value == true) {
        merged[key] = true;
      } else if ((key == 'approval_status' ||
              key == 'account_status' ||
              key == 'status') &&
          value.toString().toUpperCase().trim() == 'APPROVED') {
        merged[key] = value;
      }
    });
    return merged;
  }

  static bool _isLookupStub(Map<String, dynamic> row) {
    final col = (row['_col'] ?? '').toString();
    if (col == 'email_lookup') return true;
    final name = UserProfileParseHelpers.extractBestName(row);
    return name == 'അംഗം' &&
        (row['phone'] ?? '').toString().trim().isEmpty &&
        (row['photo_url'] ?? row['photoUrl'] ?? '').toString().trim().isEmpty;
  }

  static bool _isMeaningful(dynamic v) {
    if (v == null) return false;
    if (v is String) {
      final t = v.trim();
      return t.isNotEmpty &&
          t.toLowerCase() != 'null' &&
          t.toLowerCase() != 'unknown';
    }
    if (v is Iterable || v is Map) return (v as dynamic).isNotEmpty as bool;
    return true;
  }

  static UserProfile parseSafely(Map<String, dynamic> row) {
    try {
      return UserProfile.fromMap(row);
    } catch (_) {
      final cleanEmail = UserProfileParseHelpers.extractNormalizedEmail(row);
      final id = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid:
            (row['email_uid'] ?? row['id'] ?? row['uid'] ?? '').toString(),
        rawData: row,
      );
      return UserProfile(
        id: id.isNotEmpty ? id : cleanEmail,
        email: cleanEmail,
        name: UserProfileParseHelpers.extractBestName(row),
        age: int.tryParse((row['age'] ?? '').toString()) ?? 21,
        photoUrl: (row['photo_url'] ?? row['photoUrl'] ?? '').toString(),
        motherTharavadu:
            (row['mother_tharavadu'] ?? row['motherTharavadu'] ?? '')
                .toString()
                .trim(),
        fatherTharavadu:
            (row['father_tharavadu'] ?? row['fatherTharavadu'] ?? '')
                .toString()
                .trim(),
        rawProfileData: row,
        gender: (row['gender'] ?? '').toString().toLowerCase() == 'female'
            ? Gender.female
            : Gender.male,
        maritalStatus: MaritalStatus.first,
        accountStatusDetails: UserAccountStatus(
          accountStatus: UserProfileParseHelpers.parseAccountStatusSafe(row),
          approvalStatus: row['approval_status']?.toString(),
          rawIsApproved: UserProfileParseHelpers.parseBool(
            row['is_approved'] ?? row['isApproved'],
          ),
        ),
      );
    }
  }
}
