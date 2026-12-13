import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/models/models.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/utils/mock_data.dart';
import 'admin_profile_filter_helper.dart';
import 'admin_profile_merge_helper.dart';

/// Fetches and streams merged old & new profiles from Firestore for Admin/Agent queues.
class AdminQueueService {
  static bool isUserAdmin(UserProfile? user) {
    final fbUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(user?.email.isNotEmpty == true ? user?.email : fbUser?.email);
    final phone = user?.guardianPhone ?? user?.publicDisplayNumber ?? fbUser?.phoneNumber;
    final role = (user?.role ?? '').toLowerCase().trim();
    return user?.isAdmin == true || role == 'admin' || role == 'super_admin' ||
        cleanEmail == 'kuricha8@gmail.com' || cleanEmail == 'support@kurichiyar.com' ||
        AdminConfig.isSuperAdmin(phone: phone, email: cleanEmail);
  }

  static Future<Map<String, String>> _loadUidToEmailMap(FirebaseFirestore db) async {
    final map = <String, String>{};
    try {
      final snap = await db.collection('email_lookup').limit(500).get();
      for (final doc in snap.docs) {
        final email = ProfileEmailLookupHelper.normalizeEmail(doc.data()['email']?.toString() ?? doc.id);
        final uid = (doc.data()['uid'] ?? '').toString().trim();
        if (uid.isNotEmpty && email.isNotEmpty) map[uid] = email;
      }
    } catch (_) {}
    return map;
  }

  static Future<List<UserProfile>> fetchForUser({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
  }) async {
    if (Firebase.apps.isEmpty) return [];
    final effectiveUser = user ?? MockData().currentUser;
    final isAdmin = isUserAdmin(effectiveUser);
    if (!isAdmin && effectiveUser == null && FirebaseAuth.instance.currentUser == null) return [];
    final db = FirebaseFirestore.instance;
    final uidToEmail = await _loadUidToEmailMap(db);
    final rawDocs = <Map<String, dynamic>>[];

    for (final col in ProfileEmailLookupHelper.profileCollections) {
      QuerySnapshot<Map<String, dynamic>> snap;
      try {
        snap = await db.collection(col).limit(400).get(const GetOptions(source: Source.server));
      } catch (_) {
        snap = await db.collection(col).limit(400).get();
      }
      for (final doc in snap.docs) {
        final row = Map<String, dynamic>.from(doc.data());
        row['id'] = (row['id'] ?? '').toString().trim().isNotEmpty ? row['id'] : doc.id;
        rawDocs.add(row);
      }
    }

    final merged = AdminProfileMergeHelper.mergeAndParseDocs(rawDocs, uidToEmail: uidToEmail);
    final filtered = merged.where((p) => AdminProfileFilterHelper.matchesFilter(
      p, isAdmin: isAdmin, agentCode: effectiveUser?.agentCode, forwardedOnly: forwardedOnly, includeAll: includeAll,
    )).toList();
    AdminProfileFilterHelper.sortProfiles(filtered);
    return filtered;
  }

  static Stream<List<UserProfile>> watchForUser({
    UserProfile? user,
    required bool forwardedOnly,
    bool includeAll = false,
  }) async* {
    if (Firebase.apps.isEmpty) { yield []; return; }
    final controller = StreamController<List<UserProfile>>();
    final subs = <StreamSubscription>[];
    Future<void> emitLatest() async {
      if (controller.isClosed) return;
      final list = await fetchForUser(user: user, forwardedOnly: forwardedOnly, includeAll: includeAll);
      if (!controller.isClosed) controller.add(list);
    }
    for (final col in ProfileEmailLookupHelper.profileCollections) {
      subs.add(FirebaseFirestore.instance.collection(col).limit(1).snapshots().listen((_) => emitLatest(), onError: (_) {}));
    }
    unawaited(emitLatest());
    controller.onCancel = () async {
      for (final s in subs) { await s.cancel(); }
      await controller.close();
    };
    yield* controller.stream;
  }
}
