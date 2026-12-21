import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/backend/canonical_identity.dart';
import '../../../core/models/models.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../../../core/services/network_error_classifier.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../../core/services/session_identity_guard.dart';
import '../../../core/utils/mock_data.dart';

typedef WaitingProfileCallback = void Function(Map<String, dynamic> profile);
typedef WaitingApprovalCallback = FutureOr<void> Function(
  String emailUid,
  Map<String, dynamic> verifiedProfile,
);
typedef WaitingDeletedCallback = FutureOr<void> Function();

/// Owns waiting status subscriptions, the authoritative approval check, and
/// the one-shot approval transition for one canonical email UID.
class WaitingApprovalController {
  WaitingApprovalController({
    FirebaseFirestore? firestore,
  })  : _db = firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseFirestore? _db;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _retryTimer;
  String? _emailUid;
  String? _email;
  String? _authUid;
  WaitingProfileCallback? _onProfile;
  WaitingApprovalCallback? _onApproved;
  WaitingDeletedCallback? _onDeleted;
  ValueChanged<bool>? _onNetworkIssue;
  Map<String, dynamic> _latestProfile = {};
  bool _active = false;
  bool _disposed = false;
  bool _checking = false;
  bool _checkQueued = false;
  bool _approvalTransitionClaimed = false;
  bool _offline = false;

  bool get isActive => _active && !_disposed;
  bool get isOffline => _offline;

  Future<void> start({
    required String emailUid,
    String? email,
    String? authUid,
    required WaitingProfileCallback onProfile,
    required WaitingApprovalCallback onApproved,
    required WaitingDeletedCallback onDeleted,
    ValueChanged<bool>? onNetworkIssue,
    bool forceRestart = false,
  }) async {
    final cleanOwner = emailUid.trim();
    if (_disposed || cleanOwner.isEmpty || _db == null) return;
    if (!forceRestart && _active && _emailUid == cleanOwner) return;

    if (_emailUid != cleanOwner) {
      _approvalTransitionClaimed = false;
      _latestProfile = {};
    }
    await _cancelSubscriptions();
    _active = true;
    _emailUid = cleanOwner;
    final normalizedEmail = CanonicalIdentity.normalizeEmail(email);
    _email = CanonicalIdentity.isRealEmail(normalizedEmail)
        ? normalizedEmail
        : (CanonicalIdentity.isRealEmail(cleanOwner) ? cleanOwner : null);
    _authUid = (authUid ?? '').trim();
    _onProfile = onProfile;
    _onApproved = onApproved;
    _onDeleted = onDeleted;
    _onNetworkIssue = onNetworkIssue;

    final ids = <String>{
      cleanOwner,
      if (_authUid!.isNotEmpty) _authUid!,
    };
    for (final collection in const [
      'kurichiyar_profiles',
      'users',
      'profiles',
    ]) {
      for (final id in ids) {
        _subscriptions.add(
          _db!.collection(collection).doc(id).snapshots().listen(
            (snapshot) {
              if (!snapshot.exists || snapshot.data() == null) return;
              _acceptProfile(collection, snapshot.id, snapshot.data()!);
            },
            onError: _handleError,
          ),
        );
      }
      if (_email != null && _email!.isNotEmpty) {
        _subscriptions.add(
          _db!
              .collection(collection)
              .where('email', isEqualTo: _email)
              .snapshots()
              .listen((snapshot) {
            for (final document in snapshot.docs) {
              _acceptProfile(collection, document.id, document.data());
            }
          }, onError: _handleError),
        );
      }
    }
    await refresh();
  }

  void _acceptProfile(
    String collection,
    String docId,
    Map<String, dynamic> raw,
  ) {
    if (!isActive || CanonicalIdentity.isKinshipOnlyMap(raw)) return;
    final profile = <String, dynamic>{
      '_col': collection,
      '_id': docId,
      ...raw,
    };
    if (!SessionIdentityGuard.profileMapMatchesIdentity(
      profile,
      uid: _emailUid,
      email: _email,
    )) {
      return;
    }
    _latestProfile = profile;
    _setOffline(false);
    _onProfile?.call(profile);
    if (CanonicalIdentity.isDeletedMap(profile)) {
      _onDeleted?.call();
      return;
    }
    unawaited(checkCandidate(profile));
  }

  Future<void> checkCandidate(Map<String, dynamic> profile) async {
    if (!isActive || _approvalTransitionClaimed) return;
    if (_checking) {
      _checkQueued = true;
      return;
    }
    if (!CanonicalIdentity.isMainScreenEligibleMap(
          profile,
          uid: _emailUid,
          email: _email,
          requireWaitingConsent: true,
        ) ||
        !CanonicalIdentity.hasWaitingConsentAccepted(profile)) {
      return;
    }

    _checking = true;
    try {
      final result = await CanonicalIdentity.verifyDoubleApproval(
        db: _db!,
        emailUid: _emailUid!,
        primaryData: profile,
        requireWaitingConsent: true,
      );
      if (!isActive) return;
      if (result.approved) {
        await _commitApproval(
          result.serverData ?? profile,
          verifiedApproved: result.approved,
        );
      } else if (result.hadTransientError) {
        _setOffline(true);
        _scheduleRetry();
      }
    } finally {
      _checking = false;
      if (_checkQueued && isActive && !_approvalTransitionClaimed) {
        _checkQueued = false;
        scheduleMicrotask(() => checkCandidate(_latestProfile));
      }
    }
  }

  Future<void> refresh() async {
    if (!isActive || _approvalTransitionClaimed || _checking || _db == null) {
      return;
    }
    final owner = _emailUid;
    if (owner == null || owner.isEmpty) return;
    _checking = true;
    try {
      final result = await CanonicalIdentity.verifyDoubleApproval(
        db: _db!,
        emailUid: owner,
        requireWaitingConsent: true,
      );
      if (!isActive) return;
      if (result.serverData != null) {
        final profile = <String, dynamic>{
          '_col': 'kurichiyar_profiles',
          '_id': result.serverData!['id']?.toString() ?? owner,
          ...result.serverData!,
        };
        _latestProfile = profile;
        _onProfile?.call(profile);
        if (CanonicalIdentity.isDeletedMap(profile)) {
          await _onDeleted?.call();
          return;
        }
      }
      if (result.approved) {
        await _commitApproval(
          result.serverData ?? _latestProfile,
          verifiedApproved: result.approved,
        );
      } else if (result.hadTransientError) {
        _setOffline(true);
        _scheduleRetry();
      } else {
        _setOffline(false);
      }
    } finally {
      _checking = false;
      if (_checkQueued && isActive && !_approvalTransitionClaimed) {
        _checkQueued = false;
        scheduleMicrotask(() => checkCandidate(_latestProfile));
      }
    }
  }

  Future<void> _commitApproval(
    Map<String, dynamic> profile, {
    required bool verifiedApproved,
  }) async {
    if (!verifiedApproved || !isActive || _approvalTransitionClaimed) return;
    // Claim the transition before any cache or subscription awaits.
    _approvalTransitionClaimed = true;
    _retryTimer?.cancel();
    final owner = _emailUid!;
    final verifiedProfile = <String, dynamic>{
      ...profile,
      'id': owner,
      'uid': owner,
      'email_uid': owner,
      'email': CanonicalIdentity.normalizeEmail(
        _email ?? profile['email']?.toString() ?? owner,
      ),
    };
    MainScreenAccessGuard.markApprovedEmailUid(
      owner,
      profile: verifiedProfile,
    );
    MainScreenAccessGuard.markSessionVerified(owner, authUid: _authUid);
    if (profile.isNotEmpty) {
      try {
        final userProfile = UserProfile.fromMap(verifiedProfile);
        MockData().registerUser(userProfile);
      } catch (_) {}
    }
    final email = _email;
    final authUid = _authUid;
    final onApproved = _onApproved;
    if (isActive && onApproved != null) {
      unawaited(Future<void>.sync(() => onApproved(owner, verifiedProfile)));
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: owner,
        email: email,
        consentAccepted: true,
      );
      await RegistrationRouteHelper.persistWebSession(
        uid: owner,
        email: email,
        authUid: authUid,
        status: 'approved',
        isSubmitted: false,
        consentAccepted: true,
      );
    } catch (error) {
      debugPrint('[WaitingApprovalController] Approval cache notice: $error');
    }
    _latestProfile = verifiedProfile;
    await _cancelSubscriptions();
  }

  void _handleError(Object error) {
    if (!isActive || !NetworkErrorClassifier.isTransientNetworkError(error)) {
      return;
    }
    _setOffline(true);
    _scheduleRetry();
  }

  void _setOffline(bool value) {
    if (_offline == value) return;
    _offline = value;
    _onNetworkIssue?.call(value);
  }

  void _scheduleRetry() {
    if (!isActive ||
        _approvalTransitionClaimed ||
        _retryTimer?.isActive == true) {
      return;
    }
    _retryTimer = Timer(const Duration(seconds: 4), () {
      _retryTimer = null;
      unawaited(refresh());
    });
  }

  void pause() {
    for (final subscription in _subscriptions) {
      subscription.pause();
    }
  }

  Future<void> resume() async {
    if (!isActive) return;
    for (final subscription in _subscriptions) {
      subscription.resume();
    }
    await refresh();
  }

  Future<void> _cancelSubscriptions() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    final old = List<StreamSubscription<dynamic>>.from(_subscriptions);
    _subscriptions.clear();
    await Future.wait(old.map((subscription) => subscription.cancel()));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _active = false;
    _disposed = true;
    await _cancelSubscriptions();
  }
}
