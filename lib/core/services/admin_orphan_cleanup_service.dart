import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../config/admin_config.dart';
import '../utils/photo_helper.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';

/// Purges orphan records and auto-heals legacy `u_` docs to normalized email IDs.
class AdminOrphanCleanupService {
  static const List<String> _draftCollections = [
    'draft_registrations',
    'incomplete_registrations',
    'registration_leads',
    'admin_leads',
  ];

  static const List<String> _profileCollections = [
    'kurichiyar_profiles', 'users', 'profiles', 'users_core',
    'admin_verifications', 'pending_approvals', 'verifications',
    'registrations', 'admin_approval_requests',
  ];

  static const Set<String> _placeholderNames = {
    '', 'null', 'n/a', 'unknown', 'unknown member', 'anonymous',
    'unnamed', 'അംഗം', 'അജ്ഞാത ഉപയോക്താവ്', 'mridula',
    'google user', 'new member', 'test', 'user',
  };

  static bool isOrphanOrIncomplete(String docId, Map<String, dynamic> data) {
    final role = (data['role'] ?? '').toString().toLowerCase().trim();
    if (data['is_admin'] == true || data['isAdmin'] == true ||
        role == 'admin' || role == 'super_admin') {
      return false;
    }
    if (AdminConfig.isSuperAdmin(
      phone: data['phone']?.toString(),
      email: data['email']?.toString(),
    )) {
      return false;
    }

    if (data['is_draft'] == true) return true;
    final rawName = (data['fullName'] ?? data['full_name'] ?? data['name'] ??
            data['displayName'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    if (_placeholderNames.contains(rawName) || rawName.length < 2) {
      return true;
    }

    if (!ProfileEmailLookupHelper.isApprovedMap(data) &&
        getSafePhotoUrl(data).isEmpty) {
      return true;
    }
    return false;
  }

  static Future<int> purgeUnknownAndIncompleteOrphans() async {
    int deleted = 0;
    if (Firebase.apps.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      for (final col in _draftCollections) {
        try {
          final snap = await db.collection(col).limit(300).get();
          for (final doc in snap.docs) {
            await doc.reference.delete();
            deleted++;
          }
        } catch (_) {}
      }
      for (final col in _profileCollections) {
        try {
          final snap = await db.collection(col).limit(300).get();
          for (final doc in snap.docs) {
            final data = doc.data();
            final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(data['email']?.toString());
            final docId = doc.id;

            // Auto-heal legacy u_ or lead_ doc IDs into normalized email IDs
            if (docId.startsWith('u_') || docId.startsWith('lead_') || docId.startsWith('draft_')) {
              if (cleanEmail.isNotEmpty && !isOrphanOrIncomplete(docId, data)) {
                try {
                  data['id'] = cleanEmail;
                  data['uid'] = cleanEmail;
                  data['user_id'] = cleanEmail;
                  await db.collection('kurichiyar_profiles').doc(cleanEmail).set(data, SetOptions(merge: true));
                  await db.collection('users').doc(cleanEmail).set(data, SetOptions(merge: true));
                  await db.collection('profiles').doc(cleanEmail).set(data, SetOptions(merge: true));
                  await doc.reference.delete();
                  deleted++;
                  continue;
                } catch (_) {}
              }
            }

            if (isOrphanOrIncomplete(docId, data)) {
              await doc.reference.delete();
              deleted++;
            }
          }
        } catch (_) {}
      }
    }
    try {
      await LocalCacheService.instance.clearAllProfileCaches();
    } catch (_) {}
    return deleted;
  }
}
