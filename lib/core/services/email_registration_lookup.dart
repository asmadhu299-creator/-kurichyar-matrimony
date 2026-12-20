import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'email_registration_status_eval.dart';
import 'fcm_token_sync_helper.dart';
import 'profile_email_lookup_helper.dart';
import 'registration_route_helper.dart';
import 'session_identity_guard.dart';

class EmailLookupOutcome {
  final UserRegistrationResult? result;
  final bool serverChecked;
  final Map<String, dynamic>? bestProfile;
  const EmailLookupOutcome({this.result, required this.serverChecked, this.bestProfile});
}

class _DocResult {
  final DocumentSnapshot<Map<String, dynamic>>? doc;
  final bool reachedServer;
  final bool hadError;
  const _DocResult({
    this.doc,
    required this.reachedServer,
    required this.hadError,
  });
}

class _QueryResult {
  final QuerySnapshot<Map<String, dynamic>>? snap;
  final bool reachedServer;
  final bool hadError;
  const _QueryResult({
    this.snap,
    required this.reachedServer,
    required this.hadError,
  });
}

/// Resolves registration status using UID and normalized email across collections.
class EmailRegistrationLookup {
  static bool _isDocFromServer(DocumentSnapshot<Map<String, dynamic>> doc) {
    try {
      return !doc.metadata.isFromCache;
    } catch (_) {
      return false;
    }
  }

  static bool _isSnapFromServer(QuerySnapshot<Map<String, dynamic>> snap) {
    try {
      return !snap.metadata.isFromCache;
    } catch (_) {
      return false;
    }
  }

  static Future<_DocResult> _getDocFresh(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final doc = await ref
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 2));
      return _DocResult(
        doc: doc,
        reachedServer: _isDocFromServer(doc),
        hadError: false,
      );
    } catch (_) {
      return const _DocResult(reachedServer: false, hadError: true);
    }
  }

  static Future<_QueryResult> _queryEmailFresh(
    FirebaseFirestore db,
    String col,
    String cleanEmail,
  ) async {
    try {
      final snap = await db
          .collection(col)
          .where('email', isEqualTo: cleanEmail)
          .limit(5)
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 2));
      return _QueryResult(
        snap: snap,
        reachedServer: _isSnapFromServer(snap),
        hadError: false,
      );
    } catch (_) {
      return const _QueryResult(reachedServer: false, hadError: true);
    }
  }

  static Future<EmailLookupOutcome> resolveMatrimonial({
    required FirebaseFirestore db,
    required SharedPreferences prefs,
    String? uid,
    String? rawEmail,
  }) async {
    final normalizedRaw = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
    final canUseCachedEmail = SessionIdentityGuard.matchesCachedOwner(
      prefs,
      uid: uid,
      email: rawEmail,
    );
    final cleanEmail = normalizedRaw.isNotEmpty
        ? normalizedRaw
        : (canUseCachedEmail
            ? ProfileEmailLookupHelper.normalizeEmail(
                prefs.getString('pending_user_email') ??
                    prefs.getString('auth_user_email'),
              )
            : '');
    bool confirmedServerReachable = false;
    bool hadTransientError = false;
    final candidates = <Map<String, dynamic>>[];
    String? effectiveId = SessionIdentityGuard.isRealUserEmail(cleanEmail)
        ? cleanEmail
        : uid;

    Future<void> collectId(String targetId) async {
      final futures = ProfileEmailLookupHelper.profileCollections.map(
        (col) => _getDocFresh(db.collection(col).doc(targetId)),
      );
      final results = await Future.wait(futures);
      for (final res in results) {
        if (res.hadError) hadTransientError = true;
        if (res.reachedServer) confirmedServerReachable = true;
        final doc = res.doc;
        if (doc != null && doc.exists && doc.data() != null) {
          final data = doc.data()!;
          if (FcmTokenSyncHelper.isFcmOnlyStub(data)) continue;
          final enriched = {'_id': doc.id, '_col': doc.reference.parent.id, ...data};
          if (!SessionIdentityGuard.profileMapMatchesIdentity(
            enriched,
            uid: uid,
            email: cleanEmail,
          )) {
            continue;
          }
          candidates.add(enriched);
        }
      }
    }

    if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) {
      await collectId(cleanEmail);
      final mappedRes = await _getDocFresh(db.collection('email_lookup').doc(cleanEmail));
      if (mappedRes.hadError) hadTransientError = true;
      if (mappedRes.reachedServer) confirmedServerReachable = true;
      final mapped = mappedRes.doc;
      final mappedUid = mapped?.data()?['uid']?.toString().trim() ?? '';
      final mappedAuthUid = mapped?.data()?['auth_uid']?.toString().trim() ?? '';
      if (mappedUid.isNotEmpty && mappedUid != cleanEmail && mappedUid != uid) {
        await collectId(mappedUid);
      }
      if (mappedAuthUid.isNotEmpty &&
          mappedAuthUid != cleanEmail &&
          mappedAuthUid != uid &&
          mappedAuthUid != mappedUid) {
        await collectId(mappedAuthUid);
      }
      final queryFutures = ProfileEmailLookupHelper.profileCollections.map(
        (col) => _queryEmailFresh(db, col, cleanEmail),
      );
      final queryResults = await Future.wait(queryFutures);
      for (final qRes in queryResults) {
        if (qRes.hadError) hadTransientError = true;
        if (qRes.reachedServer) confirmedServerReachable = true;
        final snap = qRes.snap;
        if (snap != null) {
          for (final d in snap.docs) {
            final data = d.data();
            if (FcmTokenSyncHelper.isFcmOnlyStub(data)) continue;
            final enriched = {'_id': d.id, '_col': d.reference.parent.id, ...data};
            if (!SessionIdentityGuard.profileMapMatchesIdentity(
              enriched,
              uid: uid,
              email: cleanEmail,
            )) {
              continue;
            }
            final foundEmail = ProfileEmailLookupHelper.normalizeEmail(
              data['email']?.toString(),
            );
            if (SessionIdentityGuard.isRealUserEmail(cleanEmail)) {
              effectiveId = cleanEmail;
            } else if (SessionIdentityGuard.isRealUserEmail(foundEmail)) {
              effectiveId = foundEmail;
            } else {
              effectiveId ??= d.id;
            }
            candidates.add(enriched);
          }
        }
      }
    }
    if (uid != null && uid.isNotEmpty && uid != cleanEmail) {
      await collectId(uid);
    }

    final bool serverChecked = confirmedServerReachable && !hadTransientError;

    if (candidates.isEmpty) {
      return EmailLookupOutcome(result: null, serverChecked: serverChecked);
    }
    final evaluated = await EmailRegistrationStatusEval.evaluate(
      candidates: candidates,
      prefs: prefs,
      fallbackUid: effectiveId ?? uid,
      fallbackEmail: cleanEmail,
    );
    return EmailLookupOutcome(
      result: evaluated,
      serverChecked: serverChecked,
      bestProfile: evaluated.data,
    );
  }
}
