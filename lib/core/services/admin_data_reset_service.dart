import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/chat/chat_data_store.dart';
import '../config/admin_config.dart';
import '../utils/mock_data.dart';
import 'admin_firestore_wiper.dart';
import 'admin_reset_collections.dart';
import 'admin_reset_extra_collections.dart';
import 'admin_reset_record_guard.dart';
import 'local_cache_service.dart';

class AdminResetSummary {
  final int deletedDocuments;
  final int clearedCollections;
  final List<String> errors;
  const AdminResetSummary({
    required this.deletedDocuments,
    required this.clearedCollections,
    this.errors = const [],
  });
}

/// Safely wipes test, lead, and feed records while keeping Admin & config intact.
class AdminDataResetService {
  static Future<AdminResetSummary> wipeAllTestData({
    bool preserveCurrentAdminDoc = true,
  }) async {
    int totalDeleted = 0;
    int clearedCols = 0;
    final errors = <String>[];
    final currentUser = MockData().currentUser;
    final currentUid = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;

    if (Firebase.apps.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      final targets = <String>{
        ...adminResetTestCollections,
        ...adminResetLeadAndProfileCollections,
        ...adminResetSecondaryActivityCollections,
      };
      for (final col in targets) {
        if (adminResetPreservedCollections.contains(col) ||
            adminResetExtraPreservedCollections.contains(col)) {
          continue;
        }
        try {
          final deleted = await AdminFirestoreWiper.deleteCollectionDocs(
            db.collection(col),
            shouldSkipDoc: (docId, data) => AdminResetRecordGuard.shouldPreserveDoc(
              col,
              docId,
              data,
              currentUid: currentUid,
              preserveCurrentAdminDoc: preserveCurrentAdminDoc,
            ),
          );
          if (deleted > 0) clearedCols++;
          totalDeleted += deleted;
        } catch (e) {
          debugPrint('[AdminDataReset] Skipped $col: $e');
          errors.add('$col: $e');
        }
      }
    }

    await LocalCacheService.instance.clearEntireLocalStorage();
    ChatDataStore.clear();
    final prefs = await SharedPreferences.getInstance();
    for (final key in {...adminResetClearPrefKeys, ...adminResetExtraPrefKeys}) {
      await prefs.remove(key);
    }
    await prefs.setBool('prod_release_reset_v1', true);

    MockData().resetAllData();
    final bool keepAdmin = preserveCurrentAdminDoc &&
        currentUser != null &&
        (currentUser.isAdmin ||
            currentUser.role == 'admin' ||
            currentUser.role == 'super_admin' ||
            AdminConfig.isSuperAdmin(
              phone: currentUser.guardianPhone ?? currentUser.publicDisplayNumber,
              email: currentUser.email,
            ));
    if (keepAdmin) {
      MockData().setCurrentUser(currentUser);
      MockData().removeProfile(currentUser.id);
    }
    return AdminResetSummary(
      deletedDocuments: totalDeleted,
      clearedCollections: clearedCols,
      errors: errors,
    );
  }
}
