import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'email_registration_status_eval.dart';
import 'fcm_token_sync_helper.dart';
import 'profile_email_lookup_helper.dart';
import 'registration_route_helper.dart';

class EmailLookupOutcome {
  final UserRegistrationResult? result;
  final bool serverChecked;
  final Map<String, dynamic>? bestProfile;
  const EmailLookupOutcome({this.result, required this.serverChecked, this.bestProfile});
}

/// Resolves registration status using UID and normalized email across collections.
class EmailRegistrationLookup {
  static Future<DocumentSnapshot<Map<String, dynamic>>?> _getDocFresh(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      try {
        return await ref.get(const GetOptions(source: Source.serverAndCache));
      } catch (_) {
        return null;
      }
    }
  }

  static Future<QuerySnapshot<Map<String, dynamic>>?> _queryEmailFresh(
    FirebaseFirestore db,
    String col,
    String cleanEmail,
  ) async {
    try {
      return await db
          .collection(col)
          .where('email', isEqualTo: cleanEmail)
          .limit(5)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      try {
        return await db.collection(col).where('email', isEqualTo: cleanEmail).limit(5)
            .get(const GetOptions(source: Source.serverAndCache));
      } catch (_) {
        return null;
      }
    }
  }

  static Future<EmailLookupOutcome> resolveMatrimonial({
    required FirebaseFirestore db,
    required SharedPreferences prefs,
    String? uid,
    String? rawEmail,
  }) async {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      rawEmail ?? prefs.getString('pending_user_email') ?? prefs.getString('auth_user_email'),
    );
    bool serverChecked = false;
    final candidates = <Map<String, dynamic>>[];
    String? effectiveId = uid;

    Future<void> collectId(String targetId) async {
      for (final col in ProfileEmailLookupHelper.profileCollections) {
        final doc = await _getDocFresh(db.collection(col).doc(targetId));
        if (doc != null) serverChecked = true;
        if (doc != null && doc.exists && doc.data() != null) {
          final data = doc.data()!;
          if (!FcmTokenSyncHelper.isFcmOnlyStub(data)) {
            candidates.add({'_id': doc.id, ...data});
          }
        }
      }
    }

    if (uid != null && uid.isNotEmpty) await collectId(uid);
    if (cleanEmail.isNotEmpty) {
      if (cleanEmail != uid) await collectId(cleanEmail);
      final mapped = await _getDocFresh(db.collection('email_lookup').doc(cleanEmail));
      final mappedUid = mapped?.data()?['uid']?.toString().trim() ?? '';
      if (mappedUid.isNotEmpty && mappedUid != uid) await collectId(mappedUid);
      for (final col in ProfileEmailLookupHelper.profileCollections) {
        final snap = await _queryEmailFresh(db, col, cleanEmail);
        if (snap != null) serverChecked = true;
        if (snap != null) {
          for (final d in snap.docs) {
            final data = d.data();
            if (FcmTokenSyncHelper.isFcmOnlyStub(data)) continue;
            effectiveId ??= d.id;
            candidates.add({'_id': d.id, ...data});
          }
        }
      }
    }

    if (candidates.isEmpty) {
      return EmailLookupOutcome(result: null, serverChecked: serverChecked);
    }
    final evaluated = await EmailRegistrationStatusEval.evaluate(
      candidates: candidates,
      prefs: prefs,
      fallbackUid: effectiveId ?? uid,
    );
    return EmailLookupOutcome(
      result: evaluated,
      serverChecked: serverChecked,
      bestProfile: evaluated.data,
    );
  }
}
