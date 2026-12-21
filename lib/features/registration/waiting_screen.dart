import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/services/main_screen_access_guard.dart';
import '../../core/services/network_error_classifier.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/services/session_identity_guard.dart';
import '../../core/widgets/ad_banner_widget.dart';
import '../../core/widgets/support_dialog.dart';
import 'services/pending_status_watcher.dart';
import 'widgets/post_registration_platform_prompt_card.dart';
import 'widgets/waiting_consent_notice_card.dart';
import 'widgets/waiting_youtube_video_card.dart';

class WaitingScreen extends StatefulWidget {
  final FirebaseFirestore? firestoreOverride;
  final User? userOverride;
  final VoidCallback? onApprovalVerified;

  const WaitingScreen({
    super.key,
    this.firestoreOverride,
    this.userOverride,
    this.onApprovalVerified,
  });

  @override
  State<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends State<WaitingScreen> with WidgetsBindingObserver {
  bool _hasNavigated = false;
  bool _isManualRefreshing = false;
  bool _isVerifyingGate = false;
  bool _recheckQueued = false;
  bool _prefsLoaded = false;
  bool _isBootstrapping = true;
  bool _wasBackgrounded = false;
  bool _hasCachedSession = false;
  bool _isNetworkDegraded = false;
  bool _consentTickedLocally = false;
  String? _errorMessage;
  String? _currentUserId;
  String? _listeningUid;
  String? _memoizedStreamUid;
  String? _lastAuthEventUid;
  String? _lastScheduledStreamDigest;
  DateTime? _lastResumeRefreshAt;
  Timer? _retryGateTimer;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _memoizedDocStream;
  final Map<String, dynamic> _profileData = {};

  StreamSubscription<User?>? _authSubscription;
  final PendingStatusWatcher _statusWatcher = PendingStatusWatcher();

  FirebaseFirestore? get _db =>
      widget.firestoreOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  User? get _fbUser =>
      widget.userOverride ??
      (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);

  String _resolveCanonicalOwner(
    User? fbUser, [
    SharedPreferences? prefs,
  ]) {
    final emailUid = CanonicalIdentity.resolveEmailUid(
      email: fbUser?.email,
      fallbackUid: _profileData['email_uid']?.toString() ??
          _profileData['email']?.toString() ??
          prefs?.getString('pending_user_email') ??
          prefs?.getString('auth_user_email'),
      rawData: _profileData,
    );
    if (emailUid.isNotEmpty && CanonicalIdentity.isRealEmail(emailUid)) {
      return emailUid;
    }
    final cachedOwner = NetworkErrorClassifier.resolveCachedOwnerUid(
      prefs,
      fbUser: fbUser,
      rawData: _profileData,
    );
    if (cachedOwner.isNotEmpty) return cachedOwner;
    return (_currentUserId ?? '').trim();
  }

  bool _isConsentTicked(Map<String, dynamic> data) {
    return _consentTickedLocally ||
        CanonicalIdentity.hasWaitingConsentAccepted(data);
  }

  /// First-pass approval check delegated directly to the single CanonicalIdentity gate.
  bool _passesFirstApprovalCheck(Map<String, dynamic> data) {
    final fbUser = _fbUser;
    final ownerUid = _resolveCanonicalOwner(fbUser);
    return CanonicalIdentity.isMainScreenEligibleMap(
      data,
      uid: ownerUid.isNotEmpty ? ownerUid : (_currentUserId ?? fbUser?.uid),
      email: fbUser?.email ??
          (CanonicalIdentity.isRealEmail(ownerUid) ? ownerUid : null),
      requireWaitingConsent: false,
    );
  }

  /// Performs a DOUBLE approval check across two separate reads/passes
  /// AND requires the waiting consent card to be ticked.
  Future<({bool allowed, bool hadTransientError, Map<String, dynamic>? verifiedData})>
      _verifyMainScreenGate(Map<String, dynamic> data) async {
    if (!_isConsentTicked(data)) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }
    if (!_passesFirstApprovalCheck(data)) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }
    final db = _db;
    if (db == null) {
      return (allowed: false, hadTransientError: true, verifiedData: null);
    }
    final fbUser = _fbUser;
    final prefs = await SharedPreferences.getInstance();
    final emailUid = _resolveCanonicalOwner(fbUser, prefs);
    final lookupUid = emailUid.isNotEmpty
        ? emailUid
        : ((_currentUserId ?? fbUser?.uid) ?? '').trim();
    if (lookupUid.isEmpty) {
      return (allowed: false, hadTransientError: false, verifiedData: null);
    }

    final check = await CanonicalIdentity.verifyDoubleApproval(
      db: db,
      emailUid: lookupUid,
      primaryData: data,
      requireWaitingConsent: true,
    );
    final consentOk = _isConsentTicked(_profileData.isNotEmpty ? _profileData : data);
    return (
      allowed: check.approved && consentOk,
      hadTransientError: check.hadTransientError,
      verifiedData: check.serverData ?? data,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final fbAuth = Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null;
    final initialUser = widget.userOverride ?? fbAuth?.currentUser;
    if (initialUser != null) {
      final syncUid = CanonicalIdentity.resolveEmailUid(
        email: initialUser.email,
        fallbackUid: initialUser.uid,
      );
      if (syncUid.isNotEmpty) {
        _currentUserId = syncUid;
      }
    }

    if (fbAuth != null) {
      _lastAuthEventUid = initialUser?.uid;
      _authSubscription = fbAuth.authStateChanges().listen(
        (user) async {
          if (_hasNavigated || !mounted || _isBootstrapping) return;
          if (_prefsLoaded && user?.uid == _lastAuthEventUid && user != null) {
            return;
          }
          _lastAuthEventUid = user?.uid;
          final prefs = await SharedPreferences.getInstance();
          if (_hasNavigated || !mounted) return;
          final hasCached = NetworkErrorClassifier.hasAnyCachedSession(prefs);
          final resolved = _resolveCanonicalOwner(user, prefs);

          if (user != null) {
            final nextId = resolved.isNotEmpty ? resolved : user.uid;
            _hasCachedSession = true;
            _prefsLoaded = true;
            if (mounted &&
                (_currentUserId != nextId || _errorMessage != null)) {
              setState(() {
                _currentUserId = nextId;
                _errorMessage = null;
              });
            } else {
              _currentUserId = nextId;
            }
            await _ensureWatcherStarted(nextId);
            return;
          }

          if (hasCached || resolved.isNotEmpty) {
            _hasCachedSession = true;
            _prefsLoaded = true;
            final nextId =
                resolved.isNotEmpty ? resolved : (_currentUserId ?? '');
            if (nextId.isNotEmpty) {
              if (mounted &&
                  (_currentUserId != nextId || _errorMessage != null)) {
                setState(() {
                  _currentUserId = nextId;
                  _errorMessage = null;
                });
              } else {
                _currentUserId = nextId;
              }
              await _ensureWatcherStarted(nextId);
              return;
            }
          }

          if (_prefsLoaded &&
              !_hasCachedSession &&
              (_currentUserId == null || _currentUserId!.isEmpty) &&
              mounted &&
              !_hasNavigated) {
            setState(() {
              _errorMessage = 'ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.';
            });
          }
        },
        onError: (_) {},
      );
    }

    _bootstrapSession();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      _statusWatcher.pause();
      return;
    }
    if (state == AppLifecycleState.resumed &&
        _wasBackgrounded &&
        mounted &&
        !_hasNavigated) {
      _wasBackgrounded = false;
      final now = DateTime.now();
      if (_lastResumeRefreshAt != null &&
          now.difference(_lastResumeRefreshAt!) < const Duration(seconds: 2)) {
        return;
      }
      _lastResumeRefreshAt = now;
      unawaited(_resumeWaitingChecks());
    }
  }

  Future<void> _resumeWaitingChecks() async {
    if (_hasNavigated || !mounted) return;
    try {
      final uid = (_currentUserId ?? '').trim();
      if (uid.isNotEmpty && _statusWatcher.isActive) {
        await _statusWatcher.refreshOnResume();
      } else {
        await _bootstrapSession();
      }
    } catch (_) {}
  }

  Future<void> _bootstrapSession() async {
    try {
      final fbAuth = Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null;
      final currentUser = widget.userOverride ?? fbAuth?.currentUser;
      final prefs = await SharedPreferences.getInstance();
      if (_hasNavigated || !mounted) return;

      final hasCached = NetworkErrorClassifier.hasAnyCachedSession(prefs);
      final resolved = _resolveCanonicalOwner(currentUser, prefs);
      final cachedId = resolved.isNotEmpty
          ? resolved
          : (prefs.getString('pending_user_id') ??
                  prefs.getString('auth_user_id') ??
                  prefs.getString('user_id') ??
                  prefs.getString('uid') ??
                  currentUser?.uid ??
                  '')
              .trim();

      _prefsLoaded = true;
      _hasCachedSession =
          hasCached || cachedId.isNotEmpty || currentUser != null;

      if (cachedId.isNotEmpty) {
        if (mounted && (_currentUserId != cachedId || _errorMessage != null)) {
          setState(() {
            _currentUserId = cachedId;
            _errorMessage = null;
          });
        } else {
          _currentUserId = cachedId;
        }
        await _ensureWatcherStarted(cachedId);
      } else if (_hasCachedSession || _profileData.isNotEmpty) {
        if (mounted && _errorMessage != null) {
          setState(() => _errorMessage = null);
        }
      } else if (currentUser == null && mounted && !_hasNavigated) {
        setState(() {
          _errorMessage = 'ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.';
        });
      }
    } catch (_) {
      _prefsLoaded = true;
    } finally {
      _isBootstrapping = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelSubscriptions();
    _authSubscription?.cancel();
    _authSubscription = null;
    super.dispose();
  }

  void _cancelSubscriptions() {
    _retryGateTimer?.cancel();
    _retryGateTimer = null;
    _statusWatcher.dispose();
  }

  Future<void> _ensureWatcherStarted(
    String uid, {
    bool forceRestart = false,
  }) async {
    if (_hasNavigated || uid.isEmpty) return;
    if (!forceRestart && _statusWatcher.isActive && _listeningUid == uid) {
      return;
    }
    _listeningUid = uid;
    await _statusWatcher.start(
      uid: uid,
      onData: _processIncomingData,
      onApproved: () => _checkAndHandleApproval(_profileData),
      onDeleted: _triggerDeletedNavigation,
      firestoreOverride: widget.firestoreOverride,
      userOverride: widget.userOverride,
      forceRestart: forceRestart,
      onNetworkIssue: (degraded) {
        if (mounted && _isNetworkDegraded != degraded) {
          setState(() => _isNetworkDegraded = degraded);
        }
      },
    );
  }

  Future<void> _startListeningApprovalStatus([String? explicitUid]) async {
    final fbUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final prefs = await SharedPreferences.getInstance();
    if (_hasNavigated || !mounted) return;

    final resolved = _resolveCanonicalOwner(fbUser, prefs);
    final uid =
        (explicitUid ?? (resolved.isNotEmpty ? resolved : fbUser?.uid) ?? '')
            .trim();
    _hasCachedSession = _hasCachedSession ||
        NetworkErrorClassifier.hasAnyCachedSession(prefs) ||
        uid.isNotEmpty;
    _prefsLoaded = true;

    if (uid.isEmpty &&
        !_hasCachedSession &&
        (fbUser?.email ?? '').trim().isEmpty) {
      if (mounted) {
        setState(() {
          _errorMessage = 'ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.';
        });
      }
      return;
    }
    if (mounted &&
        (_errorMessage != null || (_currentUserId != uid && uid.isNotEmpty))) {
      setState(() {
        if (uid.isNotEmpty) _currentUserId = uid;
        _errorMessage = null;
      });
    }
    if (uid.isNotEmpty) {
      await _ensureWatcherStarted(uid, forceRestart: explicitUid == null);
    }
  }

  Future<void> _triggerDeletedNavigation() async {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _cancelSubscriptions();
    _authSubscription?.cancel();
    _authSubscription = null;
    await RegistrationRouteHelper.clearStaleSession();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/guest', (route) => false);
      }
    });
  }

  void _processIncomingData(Map<String, dynamic> incoming) {
    if (!mounted || _hasNavigated || incoming.isEmpty) return;
    if (CanonicalIdentity.isKinshipOnlyMap(incoming)) return;
    final currentFbUser = _fbUser;
    if (!SessionIdentityGuard.profileMapMatchesIdentity(
      incoming,
      uid: _currentUserId ?? currentFbUser?.uid,
      email: currentFbUser?.email,
    )) {
      return;
    }

    final existingCol = (_profileData['_col'] ?? '').toString().trim();
    final incomingCol = (incoming['_col'] ?? '').toString().trim();
    final suppressNonAuthoritativeGate =
        existingCol == 'kurichiyar_profiles' &&
            incomingCol.isNotEmpty &&
            incomingCol != 'kurichiyar_profiles' &&
            !CanonicalIdentity.isDeletedMap(incoming) &&
            incoming['is_rejected'] != true;

    final prevStatus =
        (_profileData['status'] ?? '').toString().toLowerCase().trim();
    final prevApproval =
        (_profileData['approval_status'] ?? '').toString().toLowerCase().trim();
    final prevApprovedFlag = _profileData['is_approved'];
    final prevConsent = _isConsentTicked(_profileData);
    final prevConsentAt =
        (_profileData['waiting_consent_accepted_at'] ?? '').toString().trim();
    final prevReason =
        (_profileData['reject_reason'] ?? _profileData['rejection_reason'] ?? '')
            .toString()
            .trim();
    final prevEmail = (_profileData['email'] ?? '').toString().trim();
    final prevEmailUid = (_profileData['email_uid'] ?? '').toString().trim();

    if (!suppressNonAuthoritativeGate &&
        (incomingCol.isEmpty || incomingCol == 'kurichiyar_profiles') &&
        CanonicalIdentity.isApprovedMap(incoming)) {
      _profileData.remove('isApproved');
      _profileData.remove('admin_approved');
      _profileData.remove('approved');
    }

    const authoritativeKeys = {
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

    incoming.forEach((key, value) {
      if (suppressNonAuthoritativeGate &&
          (key == '_col' || key == '_id' || authoritativeKeys.contains(key))) {
        return;
      }
      if (value == null) return;
      final s = value.toString().trim();
      if (s.isEmpty || s == 'null' || s == 'undefined') return;
      _profileData[key] = value;
    });

    if (prevConsent) {
      _profileData['waiting_consent_accepted'] = true;
      if (prevConsentAt.isNotEmpty &&
          (_profileData['waiting_consent_accepted_at'] ?? '')
              .toString()
              .trim()
              .isEmpty) {
        _profileData['waiting_consent_accepted_at'] = prevConsentAt;
      }
    }
    if (prevEmail.isNotEmpty && CanonicalIdentity.isRealEmail(prevEmail)) {
      _profileData['email'] = prevEmail;
    }
    if (prevEmailUid.isNotEmpty &&
        CanonicalIdentity.isRealEmail(prevEmailUid)) {
      _profileData['email_uid'] = prevEmailUid;
    }

    final nextStatus =
        (_profileData['status'] ?? '').toString().toLowerCase().trim();
    final nextApproval =
        (_profileData['approval_status'] ?? '').toString().toLowerCase().trim();
    final nextApprovedFlag = _profileData['is_approved'];
    final nextConsent = _isConsentTicked(_profileData);
    final nextReason =
        (_profileData['reject_reason'] ?? _profileData['rejection_reason'] ?? '')
            .toString()
            .trim();

    final changed = prevStatus != nextStatus ||
        prevApproval != nextApproval ||
        prevApprovedFlag != nextApprovedFlag ||
        prevConsent != nextConsent ||
        prevReason != nextReason ||
        _errorMessage != null ||
        _isNetworkDegraded;

    if (mounted && changed) {
      setState(() {
        _errorMessage = null;
        _isNetworkDegraded = false;
      });
    }

    if (CanonicalIdentity.isDeletedMap(_profileData)) {
      _triggerDeletedNavigation();
      return;
    }
    _checkAndHandleApproval(_profileData);
  }

  /// അഡ്മിൻ അപ്രൂവൽ സ്റ്റാറ്റസ് കൃത്യമായി പരിശോധിക്കുന്നു (Double-verified)
  bool _isApproved(Map<String, dynamic> data) {
    if (CanonicalIdentity.isKinshipOnlyMap(data)) return false;
    final fbUser = _fbUser;
    if (!SessionIdentityGuard.profileMapMatchesIdentity(
      data,
      uid: _currentUserId ?? fbUser?.uid,
      email: fbUser?.email,
    )) {
      return false;
    }
    return _passesFirstApprovalCheck(data);
  }

  void _scheduleRetryGateCheck() {
    if (_hasNavigated || !mounted) return;
    _retryGateTimer?.cancel();
    _retryGateTimer = Timer(const Duration(seconds: 2), () {
      _retryGateTimer = null;
      if (mounted && !_hasNavigated) {
        _checkAndHandleApproval(_profileData);
      }
    });
  }

  Future<void> _checkAndHandleApproval(Map<String, dynamic> data) async {
    if (_hasNavigated || !mounted) return;
    if (_isVerifyingGate) {
      _recheckQueued = true;
      return;
    }
    final candidate = data.isNotEmpty ? data : _profileData;
    if (!_isApproved(candidate) || !_isConsentTicked(candidate)) return;

    _isVerifyingGate = true;
    bool retryTransient = false;
    try {
      final gateResult = await _verifyMainScreenGate(candidate);
      if (gateResult.allowed && mounted && !_hasNavigated) {
        await _triggerSafeHomeNavigation(
          verifiedData: gateResult.verifiedData,
        );
      } else if (gateResult.hadTransientError && mounted && !_hasNavigated) {
        retryTransient = true;
        if (!_isNetworkDegraded) {
          setState(() => _isNetworkDegraded = true);
        }
      }
    } finally {
      _isVerifyingGate = false;
      if (mounted && !_hasNavigated) {
        if (_recheckQueued) {
          _recheckQueued = false;
          scheduleMicrotask(() {
            if (mounted && !_hasNavigated) {
              _checkAndHandleApproval(_profileData);
            }
          });
        } else if (retryTransient) {
          _scheduleRetryGateCheck();
        }
      } else {
        _recheckQueued = false;
      }
    }
  }

  Future<void> _triggerSafeHomeNavigation({
    Map<String, dynamic>? verifiedData,
  }) async {
    if (_hasNavigated || !mounted) return;
    final payload = verifiedData ?? _profileData;
    if (!_isConsentTicked(payload) || !_passesFirstApprovalCheck(payload)) {
      return;
    }

    _hasNavigated = true;
    if (verifiedData != null) {
      _profileData.addAll(verifiedData);
      _profileData['_col'] = 'kurichiyar_profiles';
    }
    _cancelSubscriptions();
    _authSubscription?.cancel();
    _authSubscription = null;

    try {
      final prefs = await SharedPreferences.getInstance();
      final fbUser = _fbUser;
      final resolvedEmail = CanonicalIdentity.normalizeEmail(
        fbUser?.email ??
            _profileData['email']?.toString() ??
            prefs.getString('pending_user_email') ??
            prefs.getString('auth_user_email'),
      );
      final resolvedUid = CanonicalIdentity.resolveEmailUid(
        email: resolvedEmail,
        fallbackUid: _currentUserId ?? fbUser?.uid,
        rawData: _profileData,
      );
      final targetUid =
          resolvedUid.isNotEmpty ? resolvedUid : (_currentUserId ?? fbUser?.uid ?? '');
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: resolvedUid.isNotEmpty ? resolvedUid : null,
        email: resolvedEmail.isNotEmpty ? resolvedEmail : null,
        consentAccepted: true,
      );
      await prefs.setBool('is_verified', true);
      await RegistrationRouteHelper.persistWebSession(
        uid: targetUid,
        email: resolvedEmail.isNotEmpty ? resolvedEmail : null,
        authUid: fbUser?.uid,
        status: 'approved',
        isSubmitted: false,
        consentAccepted: true,
      );
      MainScreenAccessGuard.markSessionVerified(
        targetUid,
        authUid: fbUser?.uid,
      );
    } catch (e) {
      debugPrint('WaitingScreen SharedPreferences update notice: $e');
    }

    if (!mounted) return;
    if (widget.onApprovalVerified != null) {
      widget.onApprovalVerified!();
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
    }
  }

  Future<void> _manualRefreshStatus() async {
    final user = _fbUser;
    final prefs = await SharedPreferences.getInstance();
    final resolvedUid = _resolveCanonicalOwner(user, prefs);
    final effectiveUid = resolvedUid.isNotEmpty
        ? resolvedUid
        : (_currentUserId ?? user?.uid ?? '').trim();
    final hasSession = NetworkErrorClassifier.hasAnyCachedSession(prefs) ||
        effectiveUid.isNotEmpty ||
        user != null;

    if (!hasSession) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (mounted) {
      setState(() {
        if (effectiveUid.isNotEmpty) _currentUserId = effectiveUid;
        _errorMessage = null;
        _isManualRefreshing = true;
      });
    }

    try {
      await _statusWatcher.checkServerNow(
        uid: effectiveUid.isNotEmpty ? effectiveUid : user?.uid,
        onData: _processIncomingData,
        onApproved: () => _checkAndHandleApproval(_profileData),
        onDeleted: _triggerDeletedNavigation,
      );
      if (!mounted) return;
      if (!_hasNavigated) {
        final merged = <String, dynamic>{..._profileData};
        final gateResult = await _verifyMainScreenGate(merged);
        if (!mounted) return;
        if (gateResult.allowed && !_hasNavigated) {
          await _triggerSafeHomeNavigation(
            verifiedData: gateResult.verifiedData,
          );
          return;
        }
        final isOffline = _statusWatcher.isLastCheckOffline;
        setState(() => _isNetworkDegraded = isOffline);
        final message = isOffline
            ? 'ഇന്റർനെറ്റ് / സെർവർ ബന്ധം താൽക്കാലികമായി ലഭ്യമല്ല. കണക്ഷൻ വരുമ്പോൾ പരിശോധന തുടരും.'
            : (!_isConsentTicked(merged)
                ? 'സമ്മത കാർഡ് ടിക്ക് ചെയ്യുകയും അഡ്മിൻ അപ്രൂവൽ ലഭിക്കുകയും ചെയ്താലേ മെയിൻ സ്ക്രീനിലേക്ക് കയറാൻ കഴിയൂ.'
                : 'പരിശോധന തുടരുകയാണ്. അഡ്മിൻ അപ്രൂവൽ ആയിട്ടില്ല.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: isOffline ? Colors.blueGrey.shade700 : Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      final transient = NetworkErrorClassifier.isTransientNetworkError(e);
      if (mounted) {
        setState(() => _isNetworkDegraded = transient);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              transient
                  ? 'ഇന്റർനെറ്റ് / സെർവർ ബന്ധം താൽക്കാലികമായി ലഭ്യമല്ല. പരിശോധന തുടരുകയാണ്.'
                  : 'സ്റ്റാറ്റസ് പരിശോധന പരാജയപ്പെട്ടു: $e',
            ),
            backgroundColor: transient ? Colors.blueGrey.shade700 : Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isManualRefreshing = false);
      }
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>>? _getMemoizedProfileStream(
    String? uid,
  ) {
    final db = _db;
    if (db == null || uid == null || uid.trim().isEmpty) {
      return null;
    }
    final cleanUid = uid.trim();
    if (_memoizedStreamUid != cleanUid || _memoizedDocStream == null) {
      _memoizedStreamUid = cleanUid;
      _memoizedDocStream = db
          .collection('kurichiyar_profiles')
          .doc(cleanUid)
          .snapshots()
          .handleError((Object error) {
        if (mounted &&
            NetworkErrorClassifier.isTransientNetworkError(error) &&
            !_isNetworkDegraded) {
          setState(() => _isNetworkDegraded = true);
        }
      });
    }
    return _memoizedDocStream;
  }

  /// Safe, overflow-free AdMob banner slot for WaitingScreen.
  Widget _buildWaitingBannerAd() {
    return const SizedBox(
      width: double.infinity,
      child: Center(
        child: AdBannerWidget(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _fbUser;
    final resolvedUid = _resolveCanonicalOwner(currentUser);
    final uid = resolvedUid.isNotEmpty
        ? resolvedUid
        : (_currentUserId ?? currentUser?.uid);

    final streamUid =
        (_prefsLoaded || (_currentUserId != null && _currentUserId!.isNotEmpty))
            ? uid
            : null;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _getMemoizedProfileStream(streamUid),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
          final rawDocData = snapshot.data!.data();
          final docData = rawDocData == null
              ? const <String, dynamic>{}
              : <String, dynamic>{
                  '_col': 'kurichiyar_profiles',
                  '_id': snapshot.data!.id,
                  ...rawDocData,
                  if ((rawDocData['id'] ?? '').toString().trim().isEmpty)
                    'id': snapshot.data!.id,
                };
          if (docData.isNotEmpty) {
            final snapConsent = _isConsentTicked(docData);
            final curConsent = _isConsentTicked(_profileData);
            final snapApproved = CanonicalIdentity.isApprovedMap(docData);
            final curApproved = CanonicalIdentity.isApprovedMap(_profileData);
            final snapStatus =
                (docData['approval_status'] ?? docData['status'] ?? '')
                    .toString()
                    .toLowerCase()
                    .trim();
            final curStatus =
                (_profileData['approval_status'] ?? _profileData['status'] ?? '')
                    .toString()
                    .toLowerCase()
                    .trim();
            final snapReason =
                (docData['reject_reason'] ?? docData['rejection_reason'] ?? '')
                    .toString()
                    .trim();
            final curReason = (_profileData['reject_reason'] ??
                    _profileData['rejection_reason'] ??
                    '')
                .toString()
                .trim();
            final streamDigest =
                '$snapConsent|$snapApproved|${docData['is_approved']}|${docData['isApproved']}|$snapStatus|$snapReason';
            final hasMeaningfulDiff = (snapConsent != curConsent) ||
                (snapApproved != curApproved) ||
                (docData['is_approved'] != _profileData['is_approved']) ||
                (snapStatus.isNotEmpty && snapStatus != curStatus) ||
                (snapReason != curReason);
            if (!_hasNavigated &&
                (streamDigest != _lastScheduledStreamDigest || hasMeaningfulDiff)) {
              _lastScheduledStreamDigest = streamDigest;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_hasNavigated) {
                  _processIncomingData(docData);
                }
              });
            }
          }
        }

        final status = (_profileData['status'] ?? '').toString().toUpperCase();
        final approvalStatus =
            (_profileData['approval_status'] ?? '').toString().toUpperCase();
        final bool isRejected =
            status == 'REJECTED' || approvalStatus == 'REJECTED';
        final String? rejectReason =
            _profileData['reject_reason'] ?? _profileData['rejection_reason'];

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('അക്കൗണ്ട് പരിശോധനയിൽ'),
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                tooltip: 'ലോഗൗട്ട്',
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  _cancelSubscriptions();
                  _authSubscription?.cancel();
                  _authSubscription = null;
                  if (Firebase.apps.isNotEmpty) {
                    await FirebaseAuth.instance.signOut();
                  }
                  MainScreenAccessGuard.clearSessionVerified();
                  await RegistrationRouteHelper.clearStaleSession();
                  if (context.mounted) {
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/login', (route) => false);
                  }
                },
              ),
            ],
          ),
          body: SafeArea(
            child: _errorMessage != null &&
                    _profileData.isEmpty &&
                    _prefsLoaded &&
                    !_hasCachedSession
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 60, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(_errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => _startListeningApprovalStatus(),
                            child: const Text('വീണ്ടും ശ്രമിക്കുക'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24.0, vertical: 32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 4,
                            child: _isManualRefreshing
                                ? const LinearProgressIndicator(
                                    backgroundColor: Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Color(0xFF000080)),
                                    minHeight: 3,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _buildWaitingBannerAd(),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isRejected
                                  ? Colors.red.shade50
                                  : Colors.blue.shade50,
                            ),
                            child: Icon(
                              isRejected
                                  ? Icons.cancel_outlined
                                  : Icons.hourglass_top_rounded,
                              size: 80,
                              color: isRejected
                                  ? Colors.red
                                  : Colors.blue.shade800,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            isRejected
                                ? 'പ്രൊഫൈൽ അംഗീകരിച്ചില്ല'
                                : 'അക്കൗണ്ട് പരിശോധനയിലാണ്\n(Account Under Verification)',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isRejected
                                ? (rejectReason ??
                                    'നിങ്ങൾ നൽകിയ വിവരങ്ങളിൽ അവ്യക്തതയുള്ളതിനാൽ അഡ്മിൻ പ്രൊഫൈൽ താൽക്കാലികമായി നിരസിച്ചിരിക്കുന്നു. കൂടുതൽ വിവരങ്ങൾക്ക് ദയവായി അഡ്മിനുമായി ബന്ധപ്പെടുക.')
                                : 'നിങ്ങളുടെ മാട്രിമോണി പ്രൊഫൈൽ വിവരങ്ങൾ അഡ്മിൻ പാനലിൽ പരിശോധിച്ചുകൊണ്ടിരിക്കുകയാണ്. സമ്മത കാർഡ് ടിക്ക് ചെയ്യുകയും അഡ്മിൻ അംഗീകാരം (Approval) നൽകുകയും ചെയ്ത ഉടൻ ആപ്പ് മെയിൻ സ്ക്രീനിലേക്ക് തുറക്കപ്പെടുന്നതാണ്.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: isRejected
                                  ? Colors.red.shade50
                                  : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: isRejected
                                    ? Colors.red.shade300
                                    : Colors.amber.shade400,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: isRejected
                                      ? const Icon(Icons.close,
                                          size: 14, color: Colors.red)
                                      : const Icon(Icons.schedule_rounded,
                                          size: 14, color: Colors.orange),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    isRejected
                                        ? 'Status: Rejected'
                                        : 'Status: Verification Pending',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: isRejected
                                          ? Colors.red.shade900
                                          : Colors.orange.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_isNetworkDegraded && !isRejected) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blueGrey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.blueGrey.shade200,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.cloud_off_rounded,
                                    size: 16,
                                    color: Color(0xFF475569),
                                  ),
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'സെർവർ കണക്ഷൻ താൽക്കാലികമായി ലഭ്യമല്ല — പരിശോധന തുടരുന്നു...',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF334155),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (!isRejected) ...[
                            const SizedBox(height: 24),
                            WaitingConsentNoticeCard(
                              explicitEmailUid: _resolveCanonicalOwner(currentUser),
                              remoteAccepted: _isConsentTicked(_profileData),
                              remoteAcceptedAt:
                                  _profileData['waiting_consent_accepted_at']
                                      ?.toString(),
                              onAccepted: () {
                                if (!mounted) return;
                                if (!_consentTickedLocally) {
                                  setState(() => _consentTickedLocally = true);
                                }
                                _profileData['waiting_consent_accepted'] = true;
                                _checkAndHandleApproval(_profileData);
                              },
                            ),
                            const SizedBox(height: 18),
                          ] else
                            const SizedBox(height: 24),
                          const PostRegistrationPlatformPromptCard(),
                          const WaitingYoutubeVideoCard(),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _isManualRefreshing ? null : _manualRefreshStatus,
                              icon: _isManualRefreshing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.refresh),
                              label: Text(
                                _isManualRefreshing
                                    ? 'പരിശോധിക്കുന്നു...'
                                    : 'സ്റ്റാറ്റസ് പരിശോധിക്കുക (Refresh Status)',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: () => showSupportDialog(context),
                            icon: const Icon(Icons.phone_in_talk, size: 18),
                            label: const Text('അഡ്മിനുമായി ബന്ധപ്പെടുക'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
