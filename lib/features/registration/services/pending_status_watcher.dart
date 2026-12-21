import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/services/local_cache_service.dart';
import '../../../core/services/network_error_classifier.dart';
import '../../../core/services/profile_email_lookup_helper.dart';
import '../../../core/services/registration_route_helper.dart';
import '../../../core/services/session_identity_guard.dart';

/// Watches live approval/deletion across UID and normalized email records in real-time
/// with single-flight guards and exponential backoff on transient network failures.
class PendingStatusWatcher {
  final List<StreamSubscription> _subs = [];
  Timer? _pollTimer;
  bool _isDisposed = false;
  bool _isActive = false;
  bool _isChecking = false;
  bool _isPaused = false;
  bool _lastNetworkDegraded = false;
  bool _approvedEmitted = false;
  int _consecutiveFailures = 0;
  int _startGeneration = 0;
  String? _activeKey;
  String? _lastUidArg;
  String? _lastEmittedDigest;
  String? _knownEmail;
  int _mergedPriority = -1;
  FirebaseFirestore? _dbOverride;
  User? _userOverride;
  final Map<String, dynamic> _mergedState = {};
  void Function(Map<String, dynamic> data)? _onData;
  VoidCallback? _onApproved;
  VoidCallback? _onDeleted;
  void Function(bool isOffline)? _onNetworkIssue;

  bool get isActive => _isActive && !_isDisposed;
  bool get isLastCheckOffline => _lastNetworkDegraded;

  /// Pauses background polling while the app is minimized without clearing cached state.
  void pause() {
    _isPaused = true;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Re-attaches Firestore listeners only if missing, and performs one silent check on resume.
  Future<void> refreshOnResume() async {
    _isPaused = false;
    if (_isDisposed ||
        !_isActive ||
        Firebase.apps.isEmpty ||
        _onData == null ||
        _onApproved == null ||
        _onDeleted == null) {
      return;
    }
    _pollTimer?.cancel();
    _pollTimer = null;

    // Preserve active listeners when possible so resume checks update quietly
    // in the background without tearing down the stream or causing UI flicker.
    if (_subs.isNotEmpty) {
      final done = await checkServerNow(
        uid: _lastUidArg,
        onData: _onData!,
        onApproved: _onApproved!,
        onDeleted: _onDeleted!,
      );
      if (!done && _isActive && !_isDisposed && !_isPaused) {
        _scheduleNextPoll(
          uid: _lastUidArg,
          onData: _onData!,
          onApproved: _onApproved!,
          onDeleted: _onDeleted!,
        );
      }
      return;
    }

    _consecutiveFailures = 0;
    await start(
      uid: _lastUidArg,
      onData: _onData!,
      onApproved: _onApproved!,
      onDeleted: _onDeleted!,
      onNetworkIssue: _onNetworkIssue,
      firestoreOverride: _dbOverride,
      userOverride: _userOverride,
      forceRestart: true,
    );
  }

  static const Set<String> _authoritativeGateFields = {
    'is_approved',
    'isApproved',
    'admin_approved',
    'approved',
    'approval_status',
    'approvalStatus',
    'account_status',
    'accountStatus',
    'status',
    'registration_status',
    'reject_reason',
    'rejection_reason',
    'is_rejected',
    'is_deleted',
    'isDeleted',
    'waiting_consent_accepted',
    'waitingConsentAccepted',
    'waiting_consent_accepted_at',
    'screenMode',
    'screen_mode',
    'current_screen',
    'app_screen_override',
    'mode',
    'user_mode',
  };

  int _sourcePriority(Map<String, dynamic> data) {
    final col = (data['_col'] ?? '').toString().trim();
    final docId = (data['_id'] ?? '').toString().trim().toLowerCase();
    final cleanKnown = (_knownEmail ?? '').trim().toLowerCase();
    final docEmail = ProfileEmailLookupHelper.normalizeEmail(
      (data['email_uid'] ?? data['email'] ?? data['real_email'])?.toString(),
    );
    if (col == 'kurichiyar_profiles' || col.isEmpty) {
      if ((cleanKnown.isNotEmpty && docId == cleanKnown) ||
          (docEmail.isNotEmpty && docId == docEmail)) {
        return 3;
      }
      return 2;
    }
    if (col == 'users') return 1;
    return 0;
  }

  String _computeDigest(Map<String, dynamic> data) {
    final st = (data['status'] ?? '').toString().toLowerCase().trim();
    final ap = (data['approval_status'] ?? data['approvalStatus'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    final rej = (data['reject_reason'] ?? data['rejection_reason'] ?? '')
        .toString()
        .trim();
    final rawFlag = data['is_approved'];
    final rawFlagCamel = data['isApproved'];
    final approved = CanonicalIdentity.isApprovedMap(data);
    final deleted = ProfileEmailLookupHelper.isDeletedMap(data);
    final consent = CanonicalIdentity.hasWaitingConsentAccepted(data);
    final consentAt =
        (data['waiting_consent_accepted_at'] ?? '').toString().trim();
    final email = (data['email_uid'] ?? data['email'] ?? '')
        .toString()
        .toLowerCase()
        .trim();
    return '$st|$ap|$rej|$rawFlag|$rawFlagCamel|$approved|$deleted|$consent|$consentAt|$email';
  }

  void _emitDedupedData(
    Map<String, dynamic> incoming,
    void Function(Map<String, dynamic> data) onData,
  ) {
    if (_isDisposed || incoming.isEmpty) return;
    final incomingPriority = _sourcePriority(incoming);
    final canOverwriteGate = _mergedPriority < 0 ||
        incomingPriority >= _mergedPriority ||
        ProfileEmailLookupHelper.isDeletedMap(incoming) ||
        incoming['is_rejected'] == true;
    if (incomingPriority > _mergedPriority) {
      _mergedPriority = incomingPriority;
    }

    final hadConsent =
        CanonicalIdentity.hasWaitingConsentAccepted(_mergedState);
    final prevConsentAt = _mergedState['waiting_consent_accepted_at'];
    final prevEmail = (_mergedState['email'] ?? '').toString().trim();
    final prevEmailUid = (_mergedState['email_uid'] ?? '').toString().trim();

    if (canOverwriteGate &&
        incomingPriority >= 2 &&
        CanonicalIdentity.isApprovedMap(incoming)) {
      _mergedState.remove('isApproved');
      _mergedState.remove('admin_approved');
      _mergedState.remove('approved');
    }

    incoming.forEach((key, value) {
      if (!canOverwriteGate &&
          (key == '_col' ||
              key == '_id' ||
              _authoritativeGateFields.contains(key))) {
        return;
      }
      if (value == null) return;
      final s = value.toString().trim();
      if (s.isEmpty || s == 'null' || s == 'undefined') return;
      _mergedState[key] = value;
    });
    if (hadConsent) {
      _mergedState['waiting_consent_accepted'] = true;
      if (prevConsentAt != null &&
          (_mergedState['waiting_consent_accepted_at'] ?? '')
              .toString()
              .trim()
              .isEmpty) {
        _mergedState['waiting_consent_accepted_at'] = prevConsentAt;
      }
    }
    if (prevEmail.isNotEmpty && prevEmail.contains('@')) {
      _mergedState['email'] = prevEmail;
    }
    if (prevEmailUid.isNotEmpty && prevEmailUid.contains('@')) {
      _mergedState['email_uid'] = prevEmailUid;
    }

    final digest = _computeDigest(_mergedState);
    if (_lastEmittedDigest == digest) return;
    _lastEmittedDigest = digest;
    onData(Map<String, dynamic>.from(_mergedState));
  }

  void _notifyNetworkIssue(bool degraded) {
    if (_lastNetworkDegraded != degraded) {
      _lastNetworkDegraded = degraded;
      _onNetworkIssue?.call(degraded);
    }
  }

  Duration _currentPollDelay() {
    if (_consecutiveFailures <= 0) return const Duration(seconds: 4);
    if (_consecutiveFailures == 1) return const Duration(seconds: 8);
    if (_consecutiveFailures == 2) return const Duration(seconds: 15);
    return const Duration(seconds: 30);
  }

  void _scheduleNextPoll({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
  }) {
    _pollTimer?.cancel();
    if (_isDisposed || !_isActive || _isPaused) return;
    _pollTimer = Timer(_currentPollDelay(), () async {
      if (_isDisposed || !_isActive || _isPaused) return;
      final done = await checkServerNow(
        uid: uid,
        onData: onData,
        onApproved: onApproved,
        onDeleted: onDeleted,
      );
      if (!done && _isActive && !_isDisposed && !_isPaused) {
        _scheduleNextPoll(
          uid: uid,
          onData: onData,
          onApproved: onApproved,
          onDeleted: onDeleted,
        );
      }
    });
  }

  Future<void> start({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
    void Function(bool isOffline)? onNetworkIssue,
    FirebaseFirestore? firestoreOverride,
    User? userOverride,
    bool forceRestart = false,
  }) async {
    _lastUidArg = uid;
    _onData = onData;
    _onApproved = onApproved;
    _onDeleted = onDeleted;
    _onNetworkIssue = onNetworkIssue;
    _dbOverride = firestoreOverride;
    _userOverride = userOverride;
    _isPaused = false;
    final db = firestoreOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    if (db == null) return;
    final cleanUidArg = (uid ?? '').trim();
    if (!forceRestart &&
        _isActive &&
        !_isDisposed &&
        _activeKey != null &&
        _activeKey!.startsWith('$cleanUidArg::')) {
      return;
    }
    final generation = ++_startGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (_isDisposed || generation != _startGeneration) return;

    final currentUser = userOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);
    final rawEmail = currentUser?.email ??
        prefs.getString('pending_user_email') ??
        prefs.getString('auth_user_email') ??
        prefs.getString('user_email') ??
        prefs.getString('email');

    final email = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
    _knownEmail = email.isNotEmpty
        ? email
        : (CanonicalIdentity.isRealEmail(cleanUidArg)
            ? cleanUidArg.toLowerCase()
            : null);
    final fbAuthUid = currentUser?.uid.trim() ?? '';
    final cachedAuthUid = (prefs.getString('firebase_auth_uid') ?? '').trim();
    final targetIds = <String>{
      if (cleanUidArg.isNotEmpty) cleanUidArg,
      if (email.isNotEmpty) email,
      if (fbAuthUid.isNotEmpty) fbAuthUid,
      if (cachedAuthUid.isNotEmpty) cachedAuthUid,
    };
    final keyList = targetIds.toList()..sort();
    final nextKey = '$cleanUidArg::${keyList.join('|')}::$email';

    if (!forceRestart && _isActive && !_isDisposed && _activeKey == nextKey) {
      return;
    }

    _clearActiveListenersOnly();
    _isDisposed = false;
    _isActive = true;
    _activeKey = nextKey;
    _onNetworkIssue = onNetworkIssue;
    _consecutiveFailures = 0;

    void handleDocMap(String col, String docId, Map<String, dynamic> rawData) {
      if (_isDisposed || generation != _startGeneration) return;
      final data = <String, dynamic>{'_id': docId, '_col': col, ...rawData};
      if (CanonicalIdentity.isKinshipOnlyMap(data)) return;
      final matchesOwner = SessionIdentityGuard.profileMapMatchesIdentity(
        data,
        uid: cleanUidArg.isNotEmpty ? cleanUidArg : fbAuthUid,
        email: email,
      );
      if (!matchesOwner) return;

      _consecutiveFailures = 0;
      _notifyNetworkIssue(false);
      _emitDedupedData(data, onData);

      if (ProfileEmailLookupHelper.isDeletedMap(data)) {
        // Confirm deletion across authoritative lookup before dropping pending screen.
        unawaited(
          checkServerNow(
            uid: uid,
            onData: onData,
            onApproved: onApproved,
            onDeleted: onDeleted,
          ),
        );
        return;
      }

      if (CanonicalIdentity.isStrictlyDoubleApprovedMap(data) &&
          CanonicalIdentity.hasWaitingConsentAccepted(data)) {
        if (col == 'kurichiyar_profiles') {
          if (!_approvedEmitted) {
            _approvedEmitted = true;
            onApproved();
          }
        } else {
          // Never let stale `users` / `profiles` bypass a pending `kurichiyar_profiles` record.
          unawaited(
            checkServerNow(
              uid: uid,
              onData: onData,
              onApproved: onApproved,
              onDeleted: onDeleted,
            ),
          );
        }
      } else if (col == 'kurichiyar_profiles') {
        _approvedEmitted = false;
      }
    }

    void handleStreamError(Object error) {
      if (_isDisposed || generation != _startGeneration) return;
      if (NetworkErrorClassifier.isTransientNetworkError(error)) {
        _consecutiveFailures = (_consecutiveFailures + 1).clamp(1, 6);
        _notifyNetworkIssue(true);
      }
    }

    const collections = <String>[
      'kurichiyar_profiles',
      'users',
      'profiles',
    ];

    for (final col in collections) {
      for (final targetId in targetIds) {
        _subs.add(
          db.collection(col).doc(targetId).snapshots().listen((snap) {
            if (snap.exists && snap.data() != null) {
              handleDocMap(col, snap.id, snap.data()!);
            }
          }, onError: handleStreamError),
        );
      }

      // 3. Listen by email query field
      if (email.isNotEmpty) {
        _subs.add(
          db
              .collection(col)
              .where('email', isEqualTo: email)
              .snapshots()
              .listen(
            (snap) {
              for (final doc in snap.docs) {
                handleDocMap(col, doc.id, doc.data());
              }
            },
            onError: handleStreamError,
          ),
        );
      }
    }

    // Immediate initial check followed by adaptive backoff scheduling
    final done = await checkServerNow(
      uid: uid,
      onData: onData,
      onApproved: onApproved,
      onDeleted: onDeleted,
    );
    if (!done && _isActive && !_isDisposed && generation == _startGeneration) {
      _scheduleNextPoll(
        uid: uid,
        onData: onData,
        onApproved: onApproved,
        onDeleted: onDeleted,
      );
    }
  }

  Future<bool> checkServerNow({
    required String? uid,
    required void Function(Map<String, dynamic> data) onData,
    required VoidCallback onApproved,
    required VoidCallback onDeleted,
  }) async {
    final db = _dbOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    if (_isDisposed || _isChecking || db == null) return false;
    _isChecking = true;
    try {
      if (_dbOverride != null) {
        final lookupId =
            (uid ?? _knownEmail ?? _userOverride?.uid ?? '').trim();
        if (lookupId.isNotEmpty) {
          final check = await CanonicalIdentity.verifyDoubleApproval(
            db: db,
            emailUid: lookupId,
            requireWaitingConsent: true,
          );
          if (_isDisposed) return false;
          if (check.serverData != null && check.serverData!.isNotEmpty) {
            final serverPayload = <String, dynamic>{
              '_col': 'kurichiyar_profiles',
              '_id': check.serverData!['id']?.toString() ?? lookupId,
              ...check.serverData!,
            };
            _consecutiveFailures = 0;
            _notifyNetworkIssue(false);
            _emitDedupedData(serverPayload, onData);
            if (CanonicalIdentity.isStrictlyDoubleApprovedMap(serverPayload) &&
                CanonicalIdentity.hasWaitingConsentAccepted(serverPayload)) {
              onApproved();
              return true;
            }
            if (ProfileEmailLookupHelper.isDeletedMap(serverPayload)) {
              dispose();
              onDeleted();
              return true;
            }
          }
        }
        return false;
      }

      if (Firebase.apps.isEmpty) return false;
      final result =
          await RegistrationRouteHelper.checkUserRegistrationDetails()
              .timeout(const Duration(seconds: 4));
      if (_isDisposed) return false;
      if (result.data != null && result.data!.isNotEmpty) {
        _consecutiveFailures = 0;
        _notifyNetworkIssue(false);
        _emitDedupedData(result.data!, onData);
      }
      final profile = result.data;
      final serverCheck = profile == null
          ? null
          : await CanonicalIdentity.verifyDoubleApproval(
              db: db,
              emailUid: result.effectiveUid ?? uid ?? _userOverride?.uid ?? '',
              primaryData: profile,
              requireWaitingConsent: true,
            );
      final bool strictApproved =
          !result.isKinshipOnly && serverCheck?.approved == true;
      if (strictApproved) {
        _consecutiveFailures = 0;
        _notifyNetworkIssue(false);
        onApproved();
        return true;
      }
      if (result.isDeleted &&
          result.status == 'deleted' &&
          result.data != null &&
          result.data!.isNotEmpty) {
        if (uid != null && uid.isNotEmpty) {
          await LocalCacheService.instance.purgeProfileFromCache(uid);
        }
        dispose();
        onDeleted();
        return true;
      }
      if (result.data == null && !result.isApproved && !result.isDeleted) {
        // Likely offline/cache fallback without server confirmation
        _consecutiveFailures = (_consecutiveFailures + 1).clamp(1, 6);
        _notifyNetworkIssue(true);
      }
    } catch (e) {
      _consecutiveFailures = (_consecutiveFailures + 1).clamp(1, 6);
      if (NetworkErrorClassifier.isTransientNetworkError(e)) {
        _notifyNetworkIssue(true);
      }
      debugPrint('[PendingStatusWatcher] check error: $e');
    } finally {
      _isChecking = false;
    }
    return false;
  }

  void _clearActiveListenersOnly() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void dispose() {
    _startGeneration++;
    _isDisposed = true;
    _isActive = false;
    _isPaused = false;
    _approvedEmitted = false;
    _activeKey = null;
    _lastEmittedDigest = null;
    _knownEmail = null;
    _mergedPriority = -1;
    _dbOverride = null;
    _userOverride = null;
    _onData = null;
    _onApproved = null;
    _onDeleted = null;
    _mergedState.clear();
    _clearActiveListenersOnly();
  }
}
