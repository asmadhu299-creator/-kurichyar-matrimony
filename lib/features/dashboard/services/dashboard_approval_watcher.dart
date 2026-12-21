import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/network_error_classifier.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/session_identity_guard.dart';

/// Real-time & resume approval + consent watcher for DashboardShell.
/// Immediately boots any unapproved or non-consented user back to WaitingScreen.
class DashboardApprovalWatcher {
  final List<StreamSubscription> _subscriptions = [];
  bool _hasRedirected = false;

  Future<void> _evict(
    BuildContext context, {
    MainScreenAccessStatus status = MainScreenAccessStatus.waitingRequired,
  }) async {
    if (_hasRedirected) return;
    _hasRedirected = true;
    dispose();
    if (!context.mounted) return;
    await MainScreenAccessGuard.redirectForDecision(context, status);
  }

  Future<void> startListening(
    BuildContext context,
    String? uid, {
    FirebaseFirestore? dbOverride,
    User? userOverride,
  }) async {
    try {
      await _startListening(
        context,
        uid,
        dbOverride: dbOverride,
        userOverride: userOverride,
      );
    } catch (_) {
      if (context.mounted) {
        await _evict(context);
      }
    }
  }

  Future<void> _startListening(
    BuildContext context,
    String? uid, {
    FirebaseFirestore? dbOverride,
    User? userOverride,
  }) async {
    dispose();
    _hasRedirected = false;
    final db = dbOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    if (db == null) {
      await _evict(context);
      return;
    }

    // Strict double-approval + waiting consent verification before staying on Main Screen.
    final decision = await MainScreenAccessGuard.verifyAccess(
      userOverride: userOverride,
      dbOverride: dbOverride,
    );
    if (!context.mounted) return;

    if (!decision.isAllowed) {
      await _evict(context, status: decision.status);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final fbUser = userOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);
    final email = ProfileEmailLookupHelper.normalizeEmail(
      fbUser?.email ??
          decision.email ??
          prefs.getString('pending_user_email') ??
          prefs.getString('auth_user_email'),
    );
    final activeUid = CanonicalIdentity.resolveEmailUid(
      email: email,
      fallbackUid: decision.effectiveUid.isNotEmpty
          ? decision.effectiveUid
          : (uid ??
              NetworkErrorClassifier.resolveCachedOwnerUid(
                prefs,
                fbUser: fbUser,
              )),
    );
    final watchIds = <String>{
      if (activeUid.isNotEmpty) activeUid,
      if ((fbUser?.uid ?? '').trim().isNotEmpty) fbUser!.uid.trim(),
    };

    Future<void> evaluateDocData(
      Map<String, dynamic>? data, {
      required String collectionName,
      String? docId,
    }) async {
      if (data == null || _hasRedirected || !context.mounted) return;
      final normalized = <String, dynamic>{
        ...data,
        if ((data['id'] ?? '').toString().trim().isEmpty &&
            docId != null &&
            docId.isNotEmpty)
          'id': docId,
      };
      if (!SessionIdentityGuard.profileMapMatchesIdentity(
        normalized,
        uid: activeUid,
        email: email,
      )) {
        return;
      }

      final isAuthoritativeDoc = collectionName == 'kurichiyar_profiles' &&
          (docId == activeUid || activeUid.isEmpty);

      if (CanonicalIdentity.isDeletedMap(normalized)) {
        if (!isAuthoritativeDoc) {
          final check = await MainScreenAccessGuard.verifyAccess(
            userOverride: userOverride,
            dbOverride: dbOverride,
          );
          if (check.isAllowed || !context.mounted) {
            return;
          }
        }
        await _evict(
          context,
          status: MainScreenAccessStatus.deletedOrGuest,
        );
        return;
      }

      final rawStatus =
          (normalized['approval_status'] ?? normalized['status'] ?? '')
              .toString()
              .toLowerCase()
              .trim();
      if (normalized['is_rejected'] == true || rawStatus == 'rejected') {
        if (!isAuthoritativeDoc) {
          final check = await MainScreenAccessGuard.verifyAccess(
            userOverride: userOverride,
            dbOverride: dbOverride,
          );
          if (check.isAllowed || !context.mounted) {
            return;
          }
        }
        await _evict(context, status: MainScreenAccessStatus.rejected);
        return;
      }

      if (CanonicalIdentity.isKinshipOnlyMap(normalized)) {
        if (collectionName == 'kurichiyar_profiles') {
          await _evict(
            context,
            status: MainScreenAccessStatus.waitingRequired,
          );
        }
        return;
      }

      if (!CanonicalIdentity.isMainScreenEligibleMap(
        normalized,
        uid: activeUid,
        email: email,
        requireWaitingConsent: true,
      )) {
        if (!isAuthoritativeDoc) {
          final check = await MainScreenAccessGuard.verifyAccess(
            userOverride: userOverride,
            dbOverride: dbOverride,
          );
          if (check.isAllowed || !context.mounted) {
            return;
          }
          await _evict(context, status: check.status);
          return;
        }
        debugPrint(
          '[DashboardApprovalWatcher] Gate failed in real-time. Booting from Main Screen...',
        );
        await _evict(
          context,
          status: MainScreenAccessStatus.waitingRequired,
        );
        return;
      }

      if (collectionName == 'kurichiyar_profiles') {
        final doubleOk = await CanonicalIdentity.verifyDoubleApproval(
          db: db,
          emailUid: activeUid,
          primaryData: normalized,
          requireWaitingConsent: true,
        );
        if (doubleOk.approved) {
          final p = await SharedPreferences.getInstance();
          await SessionIdentityGuard.recordApprovedOwner(
            p,
            uid: activeUid,
            email: email.isNotEmpty ? email : normalized['email']?.toString(),
            consentAccepted: true,
          );
          MainScreenAccessGuard.markSessionVerified(
            activeUid,
            authUid: fbUser?.uid,
          );
        } else if (context.mounted) {
          await _evict(
            context,
            status: MainScreenAccessStatus.waitingRequired,
          );
        }
      }
    }

    // 2. Real-time stream listeners on kurichiyar_profiles & users
    for (final targetId in watchIds) {
      for (final col in ['kurichiyar_profiles', 'users']) {
        _subscriptions.add(
          db.collection(col).doc(targetId).snapshots().listen(
            (snap) {
              if (_hasRedirected || !context.mounted) return;
              if (snap.exists && snap.data() != null) {
                unawaited(
                  evaluateDocData(
                    snap.data(),
                    collectionName: col,
                    docId: snap.id,
                  ),
                );
              } else if (col == 'kurichiyar_profiles' &&
                  targetId == activeUid) {
                unawaited(
                  MainScreenAccessGuard.verifyAccess(
                    userOverride: userOverride,
                    dbOverride: dbOverride,
                  ).then((res) {
                    if (!res.isAllowed && context.mounted) {
                      return _evict(context, status: res.status);
                    }
                    return Future<void>.value();
                  }),
                );
              }
            },
            onError: (error) {
              if (!NetworkErrorClassifier.isTransientNetworkError(error) &&
                  context.mounted) {
                unawaited(_evict(context));
              }
            },
          ),
        );
      }
    }

    if (email.isNotEmpty) {
      _subscriptions.add(
        db
            .collection('kurichiyar_profiles')
            .where('email', isEqualTo: email)
            .snapshots()
            .listen(
          (snap) {
            if (_hasRedirected || !context.mounted) return;
            for (final doc in snap.docs) {
              unawaited(
                evaluateDocData(
                  doc.data(),
                  collectionName: 'kurichiyar_profiles',
                  docId: doc.id,
                ),
              );
            }
          },
          onError: (error) {
            if (!NetworkErrorClassifier.isTransientNetworkError(error) &&
                context.mounted) {
              unawaited(_evict(context));
            }
          },
        ),
      );
    }
  }

  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
  }
}
