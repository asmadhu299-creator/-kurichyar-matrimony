import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/profile_email_lookup_helper.dart';

/// Removes temporary registration drafts and lead docs once registration submits.
class RegistrationDraftCleanupHelper {
  static const List<String> _draftCollections = [
    'draft_registrations',
    'incomplete_registrations',
    'registration_leads',
  ];

  static Future<void> clearAllDraftAndLeadRecords({
    String? uid,
    String? email,
    String? incompleteId,
  }) async {
    final db = FirebaseFirestore.instance;
    final cleanUid = (uid ?? '').trim();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(email);
    final idsToDelete = <String>{
      if (cleanUid.isNotEmpty) cleanUid,
      if (incompleteId != null && incompleteId.trim().isNotEmpty)
        incompleteId.trim(),
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final tempId = (prefs.getString('registration_temp_id') ?? '').trim();
      if (tempId.isNotEmpty) idsToDelete.add(tempId);
      await prefs.remove('registration_wizard_draft');
      await prefs.remove('registration_temp_id');
      await prefs.remove('picker_pending_target');
    } catch (_) {}

    for (final col in _draftCollections) {
      for (final id in idsToDelete) {
        try {
          await db.collection(col).doc(id).delete();
        } catch (_) {}
      }
      if (cleanEmail.isNotEmpty) {
        try {
          final snap = await db
              .collection(col)
              .where('email', isEqualTo: cleanEmail)
              .get();
          for (final doc in snap.docs) {
            await doc.reference.delete();
          }
        } catch (_) {}
      }
    }
  }
}
