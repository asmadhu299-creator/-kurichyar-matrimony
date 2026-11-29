import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'admin_profile_cache_cleaner.dart';
import 'profile_email_lookup_helper.dart';

/// Completely removes a profile, its email lookup mapping, and all cached state.
class AdminProfileDeleteCoordinator {
  static const List<String> _primaryCols = [
    'kurichiyar_profiles', 'users', 'profiles', 'users_core',
    'admin_verifications', 'registrations', 'pending_approvals',
    'matrimony_profiles', 'family_registrations', 'agent_registrations',
    'verifications', 'liveness_checks', 'agents', 'ft_members',
  ];
  static const List<String> _leadCols = [
    'registration_leads', 'admin_leads', 'incomplete_registrations',
    'draft_registrations', 'mail', 'email_otps',
  ];
  static const List<String> _emailMapCols = ['email_lookup', 'email_mappings', 'user_email_index'];

  static Future<void> _deleteStorageUrl(String? url) async {
    if (url == null || !url.startsWith('http')) return;
    try { await FirebaseStorage.instance.refFromURL(url).delete(); } catch (_) {}
  }

  static Future<bool> deleteProfileCompletely({required String userId, String? email}) async {
    final db = FirebaseFirestore.instance;
    final cleanId = userId.trim();
    var cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);

    final ids = <String>{if (cleanId.isNotEmpty) cleanId};
    if (cleanEmail.isEmpty && cleanId.isNotEmpty) {
      for (final col in ProfileEmailLookupHelper.profileCollections) {
        try {
          final snap = await db.collection(col).doc(cleanId).get();
          final found = ProfileEmailLookupHelper.normalizeEmail(snap.data()?['email']?.toString());
          if (found.isNotEmpty) { cleanEmail = found; break; }
        } catch (_) {}
      }
    }
    if (cleanEmail.isNotEmpty) {
      ids.addAll(await ProfileEmailLookupHelper.findMatchingDocIdsByEmail(
        db, cleanEmail, collections: _primaryCols,
      ));
    }

    for (final id in ids) {
      for (final col in _primaryCols) {
        try {
          final snap = await db.collection(col).doc(id).get();
          final d = snap.data();
          if (d != null) {
            for (final k in const ['photo_url', 'photoUrl', 'profileImage', 'id_document_url']) {
              await _deleteStorageUrl(d[k]?.toString());
            }
          }
          await db.collection(col).doc(id).delete();
        } catch (_) {}
      }
      try {
        final dir = await FirebaseStorage.instance.ref().child('profile_photos').child(id).listAll();
        for (final item in dir.items) { await item.delete(); }
      } catch (_) {}
    }

    // Direct deletion by email across primary collections to prevent orphan records
    if (cleanEmail.isNotEmpty) {
      for (final col in _primaryCols) {
        try {
          final snap = await db.collection(col).where('email', isEqualTo: cleanEmail).get();
          for (final d in snap.docs) { await d.reference.delete(); }
        } catch (_) {}
      }
    }

    for (final col in _leadCols) {
      for (final id in ids) {
        try { await db.collection(col).doc(id).delete(); } catch (_) {}
      }
      if (cleanEmail.isNotEmpty) {
        try {
          final q = await db.collection(col).where('email', isEqualTo: cleanEmail).get();
          for (final d in q.docs) { await d.reference.delete(); }
        } catch (_) {}
      }
    }
    for (final col in _emailMapCols) {
      if (cleanEmail.isNotEmpty) {
        try { await db.collection(col).doc(cleanEmail).delete(); } catch (_) {}
        try {
          final q = await db.collection(col).where('email', isEqualTo: cleanEmail).get();
          for (final d in q.docs) { await d.reference.delete(); }
        } catch (_) {}
      }
      for (final id in ids) {
        try {
          final q = await db.collection(col).where('uid', isEqualTo: id).get();
          for (final d in q.docs) { await d.reference.delete(); }
        } catch (_) {}
      }
    }

    await AdminProfileCacheCleaner.clearAllCaches(ids, cleanEmail);
    debugPrint('[AdminDelete] Completely removed ids=$ids email=$cleanEmail');
    return true;
  }
}
