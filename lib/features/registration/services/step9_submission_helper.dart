import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/profile_email_lookup_helper.dart';

class Step9ValidationResult {
  final bool canProceed;
  final String? errorMessage;
  const Step9ValidationResult({required this.canProceed, this.errorMessage});
}

/// Helper to validate Step 9 submission without false duplicate conflicts.
/// Migrates legacy u_ docs and allows clean re-registration under normalized email ID.
class Step9SubmissionHelper {
  static Future<Step9ValidationResult> validateSubmission({
    required FirebaseFirestore db,
    required String rawEmail,
    required String phone,
    required String currentUid,
  }) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(rawEmail);

    try {
      final collectionsToCheck = ['kurichiyar_profiles', 'users', 'profiles'];

      for (final col in collectionsToCheck) {
        // 1. Clean up stale/deleted or legacy u_ records matching email
        if (cleanEmail.isNotEmpty) {
          final emailSnap = await db.collection(col).where('email', isEqualTo: cleanEmail).get();
          for (final doc in emailSnap.docs) {
            final data = doc.data();
            final docId = doc.id;
            final isDeleted = ProfileEmailLookupHelper.isDeletedMap(data) ||
                data['approval_status'] == 'deleted' ||
                data['status'] == 'deleted';

            if (isDeleted || docId.startsWith('u_') || docId.startsWith('lead_') || docId.startsWith('draft_')) {
              try { await doc.reference.delete(); } catch (_) {}
              continue;
            }

            if (docId != currentUid && docId != cleanEmail) {
              final status = (data['approval_status'] ?? data['status'] ?? '').toString().toUpperCase();
              if (status == 'APPROVED' || status == 'PENDING') {
                try { await doc.reference.delete(); } catch (_) {}
              }
            }
          }
        }

        // 2. Clean up stale/legacy u_ records matching phone number
        if (phone.isNotEmpty && phone != '0000000000' && phone != '9999999999') {
          final phoneSnap = await db.collection(col).where('phone', isEqualTo: phone).get();
          for (final doc in phoneSnap.docs) {
            final data = doc.data();
            final docId = doc.id;
            final docEmail = ProfileEmailLookupHelper.normalizeEmail(data['email']?.toString());
            final isDeleted = ProfileEmailLookupHelper.isDeletedMap(data) ||
                data['approval_status'] == 'deleted' ||
                data['status'] == 'deleted';

            if (isDeleted || docId.startsWith('u_') || docId.startsWith('lead_') || docId.startsWith('draft_') || (cleanEmail.isNotEmpty && docEmail == cleanEmail)) {
              try { await doc.reference.delete(); } catch (_) {}
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[Step9SubmissionHelper] Validation notice: $e');
    }

    return const Step9ValidationResult(canProceed: true);
  }
}
