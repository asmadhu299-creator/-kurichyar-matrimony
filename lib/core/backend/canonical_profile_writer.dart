import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'canonical_identity.dart';

class ProfileWriteResult {
  final bool savedPrimary;
  final List<String> savedPaths;
  final String? lastError;

  const ProfileWriteResult({
    required this.savedPrimary,
    required this.savedPaths,
    this.lastError,
  });
}

/// Canonical backend writer for pending member registration and WaitingScreen consent logs.
/// Always keys records consistently by email-derived UID and never auto-approves users.
class CanonicalProfileWriter {
  CanonicalProfileWriter._();

  static Future<ProfileWriteResult> submitPendingProfile({
    required FirebaseFirestore db,
    required Map<String, dynamic> profileData,
    required String primaryEmailUid,
    required String authUid,
    String? ftUid,
    Map<String, dynamic>? ftData,
  }) async {
    final cleanEmailUid = CanonicalIdentity.resolveEmailUid(
      email: profileData['email']?.toString(),
      fallbackUid: primaryEmailUid,
      rawData: profileData,
    );
    final cleanAuthUid = authUid.trim();
    final safeData = Map<String, dynamic>.from(profileData)
      ..addAll({
        if (CanonicalIdentity.isRealEmail(cleanEmailUid)) ...{
          'id': cleanEmailUid,
          'uid': cleanEmailUid,
          'user_id': cleanEmailUid,
          'email': cleanEmailUid,
        },
        'email_uid': cleanEmailUid,
        if (cleanAuthUid.isNotEmpty) 'auth_uid': cleanAuthUid,
        'role': 'member',
        'user_role': 'member',
        'status': 'PENDING',
        'approval_status': 'pending',
        'account_status': 'pending',
        'verification_status': 'pending',
        'is_approved': false,
        'isApproved': false,
        'admin_approved': false,
        'approved': false,
        'is_verified': false,
        'is_admin': false,
        'isAdmin': false,
        'is_premium': false,
        'is_lifetime_paid': false,
        'is_submitted': true,
        'is_draft': false,
        'is_deleted': false,
      });

    final docIds = <String>{
      if (cleanAuthUid.isNotEmpty) cleanAuthUid,
      if (cleanEmailUid.isNotEmpty) cleanEmailUid,
    };

    var savedPrimary = false;
    final savedPaths = <String>[];
    String? lastError;

    for (final id in docIds) {
      for (final col in CanonicalIdentity.primaryCollections) {
        try {
          await db.collection(col).doc(id).set(safeData, SetOptions(merge: true));
          savedPaths.add('$col/$id');
          if (col == 'kurichiyar_profiles' || col == 'users') {
            savedPrimary = true;
          }
        } catch (e) {
          lastError = '$col/$id: $e';
          debugPrint('[CanonicalProfileWriter] Non-fatal write ($col/$id): $e');
        }
      }
    }

    if (CanonicalIdentity.isRealEmail(cleanEmailUid)) {
      try {
        await db.collection('email_lookup').doc(cleanEmailUid).set({
          'uid': cleanEmailUid,
          'email': cleanEmailUid,
          'email_uid': cleanEmailUid,
          if (cleanAuthUid.isNotEmpty && cleanAuthUid != cleanEmailUid)
            'auth_uid': cleanAuthUid,
          'approval_status': 'pending',
          'is_approved': false,
          'is_verified': false,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    if (ftData != null && ftUid != null && ftUid.trim().isNotEmpty) {
      try {
        await db
            .collection('ft_members')
            .doc(ftUid.trim())
            .set(ftData, SetOptions(merge: true));
        savedPaths.add('ft_members/${ftUid.trim()}');
      } catch (e) {
        debugPrint('[CanonicalProfileWriter] ft_members notice: $e');
      }
    }

    return ProfileWriteResult(
      savedPrimary: savedPrimary,
      savedPaths: savedPaths,
      lastError: lastError,
    );
  }

  /// Persists consent acknowledgment with email-derived UID + timestamp without altering approval flags.
  static Future<void> recordWaitingConsent({
    required FirebaseFirestore db,
    required String emailUid,
    required String authUid,
    required String timestampIso,
    required int epochMs,
  }) async {
    final cleanEmailUid = emailUid.trim();
    final cleanAuthUid = authUid.trim();
    final resolvedOwner = cleanEmailUid.isNotEmpty ? cleanEmailUid : cleanAuthUid;
    if (resolvedOwner.isEmpty) return;

    final payload = <String, dynamic>{
      'waiting_consent_accepted': true,
      'waiting_consent_uid': resolvedOwner,
      'waiting_consent_email_uid': resolvedOwner,
      if (cleanAuthUid.isNotEmpty) 'waiting_consent_auth_uid': cleanAuthUid,
      'waiting_consent_accepted_at': timestampIso,
      'waiting_consent_timestamp': FieldValue.serverTimestamp(),
    };
    final docIds = <String>{
      if (cleanAuthUid.isNotEmpty) cleanAuthUid,
      if (resolvedOwner.isNotEmpty) resolvedOwner,
    };
    for (final col in CanonicalIdentity.primaryCollections) {
      for (final id in docIds) {
        try {
          await db.collection(col).doc(id).set(payload, SetOptions(merge: true));
        } catch (_) {}
      }
    }
    final logUserId = resolvedOwner;
    final logPayload = <String, dynamic>{
      'user_id': logUserId,
      'email_uid': resolvedOwner,
      if (cleanAuthUid.isNotEmpty && cleanAuthUid != resolvedOwner)
        'auth_uid': cleanAuthUid,
      'consent_type': 'waiting_screen_platform_notice',
      'accepted': true,
      'accepted_at_iso': timestampIso,
      'created_at': FieldValue.serverTimestamp(),
    };
    try {
      await db
          .collection('user_consent_logs')
          .doc('${logUserId}_waiting_$epochMs')
          .set(logPayload);
    } catch (_) {
      if (cleanAuthUid.isNotEmpty && cleanAuthUid != logUserId) {
        try {
          await db
              .collection('user_consent_logs')
              .doc('${cleanAuthUid}_waiting_$epochMs')
              .set({
            ...logPayload,
            'user_id': cleanAuthUid,
          });
        } catch (_) {}
      }
    }
  }
}
