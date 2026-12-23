import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../backend/canonical_identity.dart';
import '../config/admin_config.dart';
import 'banned_screen.dart';
import 'maintenance_screen.dart';
import '../services/security_service.dart';
import '../../features/auth_splash/terms_and_conditions_page.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../services/biometric_auth_service.dart';
import '../services/main_screen_access_guard.dart';
import '../services/network_error_classifier.dart';
import '../services/profile_email_lookup_helper.dart';
import '../services/registration_route_helper.dart';
import '../services/registration_session_guard.dart';
import '../services/session_identity_guard.dart';
import '../services/feature_toggle_service.dart';
import '../services/live_screen_cache.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/security/app_lock_screen.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/registration/registration_wizard.dart';
import '../../features/registration/waiting_screen.dart';
import '../../features/family_tree/realtime_family_tree_screen.dart';
import 'matrimony_loading_screen.dart';
import '../../main.dart' show KurichiyarMatrimonyApp;

class AuthWrapper extends StatefulWidget {
  final Widget? child;
  const AuthWrapper({super.key, this.child});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  bool _termsAgreedOverride = false;
  bool _appLockUnlocked = false;
  bool _bootTimedOut = false;
  bool _authDataResolved = false;
  bool _wasBackgrounded = false;
  bool _isRefreshingInBackground = false;
  SharedPreferences? _prefs;
  String? _lastUserId;
  String? _lastResolvedStatus;
  String? _verifiedApprovalOwnerUid;
  Map<String, dynamic>? _verifiedApprovalProfile;
  bool _approvalTransitionLocked = false;
  bool _waitingUiMounted = false;
  String? _waitingUiUserId;
  DateTime? _lastResumeAt;
  Future<Map<String, dynamic>>? _authDataFuture;
  Map<String, dynamic>? _resolvedAuthData;
  String? _resolvedAuthUid;
  late final Stream<User?> _authStateStream;
  Timer? _bootWatchdogTimer;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _profileSubscription;
  String? _listeningCanonicalUid;
  String? _profileSnapshotOwnerUid;
  bool _profileSnapshotReceived = false;
  String? _liveScreenCacheOwnerUid;

  void _ensureProfileListener(String? canonicalEmailUid) {
    final cleanOwner = (canonicalEmailUid ?? '').trim();
    if (cleanOwner.isEmpty || Firebase.apps.isEmpty) return;
    if (_listeningCanonicalUid == cleanOwner && _profileSubscription != null) {
      return;
    }
    _profileSubscription?.cancel();
    _listeningCanonicalUid = cleanOwner;
    _profileSnapshotOwnerUid = cleanOwner;
    _profileSnapshotReceived = false;
    _profileSubscription = FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .doc(cleanOwner)
        .snapshots()
        .listen(
      (snapshot) {
        _profileSnapshotOwnerUid = cleanOwner;
        _profileSnapshotReceived = true;
        if (!snapshot.exists || snapshot.data() == null) return;
        _handleProfileSnapshot(snapshot.data()!, cleanOwner);
      },
      onError: (e) {
        debugPrint('[AuthWrapper] Realtime snapshot error: $e');
      },
    );
  }

  void _handleProfileSnapshot(
    Map<String, dynamic> docData,
    String canonicalEmailUid,
  ) {
    if (!mounted) return;

    final String rawLiveScreen =
        (docData['live_screen'] ?? docData['liveScreen'] ?? '')
            .toString()
            .toLowerCase()
            .trim();

    final bool isBlocked = docData['is_blocked'] == true ||
        docData['is_blocked']?.toString().toLowerCase() == 'true' ||
        docData['is_banned'] == true ||
        docData['is_banned']?.toString().toLowerCase() == 'true' ||
        (docData['approval_status'] ?? '').toString().toLowerCase() ==
            'blocked' ||
        (docData['status'] ?? '').toString().toLowerCase() == 'blocked';

    final bool isApproved = CanonicalIdentity.isApprovedMap(docData);

    final String targetMode = isBlocked || rawLiveScreen == 'blocked'
        ? 'blocked'
        : rawLiveScreen == 'guest'
            ? 'guest'
            : rawLiveScreen == 'pending'
                ? 'pending'
                : isApproved && rawLiveScreen != 'guest'
                    ? 'main'
                    : 'pending';

    unawaited(LiveScreenCache.save(
      canonicalEmailUid,
      liveScreen: targetMode,
      isApproved: isApproved,
      isBlocked: isBlocked || targetMode == 'blocked',
    ));

    if (_resolvedAuthData != null) {
      _resolvedAuthData = {
        ...?_resolvedAuthData,
        'profile': docData,
        'effectiveUid': canonicalEmailUid,
        'liveScreen': targetMode,
      };
    }

    switch (targetMode) {
      case 'blocked':
      case 'guest':
        _verifiedApprovalOwnerUid = null;
        _verifiedApprovalProfile = null;
        _approvalTransitionLocked = false;
        MainScreenAccessGuard.clearSessionVerified();
        MainScreenAccessGuard.clearApprovedEmailUids();
        if (_resolvedAuthData != null) {
          _resolvedAuthData = {
            ...?_resolvedAuthData,
            'isApprovedLocally': false,
            'doubleApprovedAndConsented': false,
            'verificationStatus': targetMode == 'blocked' ? 'blocked' : 'guest',
          };
        }
        if (_lastResolvedStatus != targetMode) {
          setState(() {
            _lastResolvedStatus = targetMode;
          });
        }
        break;

      case 'pending':
        _verifiedApprovalOwnerUid = null;
        _verifiedApprovalProfile = null;
        _approvalTransitionLocked = false;
        MainScreenAccessGuard.clearSessionVerified();
        if (_resolvedAuthData != null) {
          _resolvedAuthData = {
            ...?_resolvedAuthData,
            'isApprovedLocally': false,
            'doubleApprovedAndConsented': false,
            'verificationStatus': 'pending',
          };
        }
        if (_lastResolvedStatus != 'pending') {
          setState(() {
            _lastResolvedStatus = 'pending';
          });
        }
        break;

      case 'main':
        if (isApproved && !isBlocked) {
          _verifiedApprovalOwnerUid = canonicalEmailUid;
          _verifiedApprovalProfile =
              Map<String, dynamic>.unmodifiable(docData);
          _approvalTransitionLocked = true;
          MainScreenAccessGuard.markApprovedEmailUid(
            canonicalEmailUid,
            profile: docData,
          );
          final user = Firebase.apps.isNotEmpty
              ? FirebaseAuth.instance.currentUser
              : null;
          MainScreenAccessGuard.markSessionVerified(
            canonicalEmailUid,
            authUid: user?.uid,
          );
          if (_resolvedAuthData != null) {
            _resolvedAuthData = {
              ...?_resolvedAuthData,
              'isApprovedLocally': true,
              'doubleApprovedAndConsented': true,
              'verificationStatus': 'approved',
            };
          }
          try {
            final userProfile = UserProfile.fromMap(docData);
            MockData().registerUser(userProfile);
          } catch (_) {}
          if (_lastResolvedStatus != 'approved') {
            setState(() {
              _lastResolvedStatus = 'approved';
            });
          }
        } else {
          _verifiedApprovalOwnerUid = null;
          _verifiedApprovalProfile = null;
          _approvalTransitionLocked = false;
          MainScreenAccessGuard.clearSessionVerified();
          final fallbackStatus = isBlocked ? 'blocked' : 'pending';
          if (_resolvedAuthData != null) {
            _resolvedAuthData = {
              ...?_resolvedAuthData,
              'isApprovedLocally': false,
              'doubleApprovedAndConsented': false,
              'verificationStatus': fallbackStatus,
            };
          }
          if (_lastResolvedStatus != fallbackStatus) {
            setState(() {
              _lastResolvedStatus = fallbackStatus;
            });
          }
        }
        break;
    }
  }

  void _onWaitingApprovalVerified(
    String canonicalEmailUid,
    Map<String, dynamic> profile,
  ) {
    if (!mounted || _approvalTransitionLocked) return;
    _approvalTransitionLocked = true;
    final resolvedUid = CanonicalIdentity.resolveEmailUid(
      email: canonicalEmailUid,
      fallbackUid: canonicalEmailUid,
    );
    _verifiedApprovalOwnerUid = resolvedUid;
    _verifiedApprovalProfile = Map<String, dynamic>.unmodifiable(profile);
    _resolvedAuthData = {
      ...?_resolvedAuthData,
      'profile': profile,
      'effectiveUid': resolvedUid,
      'isApprovedLocally': true,
      'doubleApprovedAndConsented': true,
      'verificationStatus': 'approved',
    };
    try {
      final userProfile = UserProfile.fromMap(profile);
      MockData().registerUser(userProfile);
    } catch (_) {}

    MainScreenAccessGuard.markApprovedEmailUid(
      resolvedUid,
      profile: profile,
    );
    final user =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    MainScreenAccessGuard.markSessionVerified(
      resolvedUid,
      authUid: user?.uid,
    );
    _ensureProfileListener(resolvedUid);

    setState(() {
      _lastResolvedStatus = 'approved';
    });
  }

  bool _hasVerifiedApprovalLatch({String? uid, String? email}) {
    final latchedOwner = (_verifiedApprovalOwnerUid ?? '').trim();
    if (latchedOwner.isEmpty) return false;
    final canonicalOwner = CanonicalIdentity.resolveEmailUid(
      email: ProfileEmailLookupHelper.normalizeEmail(email),
      fallbackUid: uid,
    );
    return canonicalOwner.isNotEmpty && canonicalOwner == latchedOwner;
  }

  Widget _waitingScreen() {
    _waitingUiMounted = true;
    _waitingUiUserId = _lastUserId;
    return WaitingScreen(
      key: const ValueKey('auth_waiting_screen'),
      onApprovalVerified: _onWaitingApprovalVerified,
    );
  }

  bool _hasProfileSnapshotFor(String owner) =>
      owner.isNotEmpty &&
      _profileSnapshotOwnerUid == owner &&
      _profileSnapshotReceived;

  Widget? _cachedLiveScreen(User? user) {
    if (user == null || user.isAnonymous) return null;
    final owner = CanonicalIdentity.resolveEmailUid(
      email: user.email,
      fallbackUid: user.uid,
    );
    if (owner.isEmpty || _hasProfileSnapshotFor(owner)) return null;
    final cached = LiveScreenCache.read(_prefs, owner);
    if (cached == null) return null;
    final screen = (cached['live_screen'] ?? '').toString().toLowerCase();
    final approved = cached['is_approved'] == true;
    final blocked = cached['is_blocked'] == true;
    if (blocked || screen == 'blocked') return const BannedScreen();
    if (screen == 'guest') return const GuestScreen();
    if (screen == 'main' && approved) {
      return DashboardShell(
        verifiedEmailUid: owner,
        initialProfile: _verifiedApprovalOwnerUid == owner
            ? _verifiedApprovalProfile
            : MainScreenAccessGuard.approvedProfileFor(owner),
      );
    }
    if (screen == 'pending' || !approved) return _waitingScreen();
    return null;
  }

  void _clearWaitingUiLatch() {
    _waitingUiMounted = false;
    _waitingUiUserId = null;
  }

  bool _isWaitingUiMountedFor(User? user) =>
      _waitingUiMounted &&
      user != null &&
      !user.isAnonymous &&
      _waitingUiUserId == user.uid;

  Widget _traceAuthLoopLoading(
    Widget screen, {
    required String branch,
    required User? user,
  }) {
    final verifiedEmailUid = (_verifiedApprovalOwnerUid ?? '').trim();
    final activeEmailUid = CanonicalIdentity.resolveEmailUid(
      email: user?.email,
      fallbackUid: user?.uid,
    );
    debugPrint(
      '[AUTH_LOOP] loading branch=$branch uid=${user?.uid ?? 'none'} '
      'emailUid=${activeEmailUid.isEmpty ? 'none' : activeEmailUid} '
      'waitingMounted=$_waitingUiMounted '
      'waitingForUser=${_isWaitingUiMountedFor(user)} '
      'approvalLatch=$_approvalTransitionLocked '
      'verifiedEmailUid=${verifiedEmailUid.isEmpty ? 'none' : verifiedEmailUid} '
      'bootTimedOut=$_bootTimedOut',
    );
    debugPrintStack(label: '[AUTH_LOOP] branch=$branch caller stack');
    return screen;
  }

  @override
  void initState() {
    super.initState();
    _authStateStream = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.authStateChanges().distinct(
              (prev, next) =>
                  prev?.uid == next?.uid &&
                  prev?.email == next?.email &&
                  prev?.isAnonymous == next?.isAnonymous,
            ).map((user) {
              if (user == null) {
                unawaited(LiveScreenCache.clear());
                MainScreenAccessGuard.clearApprovedEmailUids();
              }
              final owner = user == null || user.isAnonymous
                  ? ''
                  : CanonicalIdentity.resolveEmailUid(
                      email: user.email,
                      fallbackUid: user.uid,
                    );
              final previousOwner = _liveScreenCacheOwnerUid;
              if (previousOwner != null &&
                  previousOwner.isNotEmpty &&
                  previousOwner != owner) {
                unawaited(LiveScreenCache.clear(
                  canonicalEmailUid: previousOwner,
                ));
              }
              _liveScreenCacheOwnerUid = owner.isEmpty ? null : owner;
              return user;
            })
        : const Stream<User?>.empty();
    if (!KurichiyarMatrimonyApp.isTesting && Firebase.apps.isNotEmpty) {
      final initialUser = FirebaseAuth.instance.currentUser;
      _lastUserId = initialUser?.uid;
      _authDataFuture = _fetchAuthData(initialUser);
    }
    WidgetsBinding.instance.addObserver(this);
    _loadPrefs();
    _restartBootWatchdog();
  }

  void _restartBootWatchdog({bool resetTimeout = true}) {
    _bootWatchdogTimer?.cancel();
    if (_waitingUiMounted && _waitingUiUserId == _lastUserId) {
      return;
    }
    if (resetTimeout) {
      _bootTimedOut = false;
    }
    _authDataResolved =
        _resolvedAuthData != null && _resolvedAuthUid == _lastUserId;
    _bootWatchdogTimer = Timer(const Duration(seconds: 2), () {
      if (mounted &&
          !_bootTimedOut &&
          !_authDataResolved &&
          !(_waitingUiMounted && _waitingUiUserId == _lastUserId)) {
        setState(() => _bootTimedOut = true);
      }
    });
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
    _bootWatchdogTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      return;
    }
    if (state == AppLifecycleState.resumed) {
      final resumedFromBackground = _wasBackgrounded;
      _wasBackgrounded = false;
      if (RegistrationSessionGuard.shouldSuppressAutoRedirect &&
          _authDataFuture != null) {
        return;
      }
      final now = DateTime.now();
      if (!resumedFromBackground &&
          _lastResumeAt != null &&
          now.difference(_lastResumeAt!) < const Duration(seconds: 2)) {
        return;
      }
      _lastResumeAt = now;
      final currentUser =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      final activeUid = currentUser?.uid;
      if (activeUid != _lastUserId) {
        final sameApprovedOwner = _hasVerifiedApprovalLatch(
          uid: currentUser?.uid,
          email: currentUser?.email,
        );
        if (!sameApprovedOwner) {
          _verifiedApprovalOwnerUid = null;
          _verifiedApprovalProfile = null;
          _approvalTransitionLocked = false;
          MainScreenAccessGuard.clearSessionVerified();
        }
        if (activeUid == null || _lastUserId != null) {
          MockData().clearCurrentUserMemory();
        }
        _lastUserId = activeUid;
        _resolvedAuthData = null;
        _resolvedAuthUid = null;
        _clearWaitingUiLatch();
        if (mounted) {
          setState(() {
            _restartBootWatchdog(resetTimeout: true);
            _authDataFuture = _fetchAuthData(currentUser);
          });
        }
      } else if (!_authDataResolved && resumedFromBackground) {
        // Recover cleanly if initial boot paused mid-flight in the background.
        if (mounted) {
          setState(() {
            _restartBootWatchdog(
              resetTimeout: !_bootTimedOut &&
                  _resolvedAuthData == null &&
                  !_isWaitingUiMountedFor(currentUser),
            );
            _authDataFuture = _fetchAuthData(currentUser);
          });
        }
      } else if (_authDataFuture != null) {
        _silentBackgroundRefresh(currentUser);
      }
    }
  }

  Future<void> _silentBackgroundRefresh(User? user) async {
    if (_isRefreshingInBackground) return;
    _isRefreshingInBackground = true;
    try {
      final decision = await MainScreenAccessGuard.verifyAccess(
        userOverride: user,
      ).timeout(const Duration(seconds: 4));
      if (!mounted) return;
      if (_isWaitingUiMountedFor(user)) return;
      final nextStatus = decision.isAllowed
          ? 'approved'
          : (decision.status == MainScreenAccessStatus.rejected
              ? 'rejected'
              : (decision.status == MainScreenAccessStatus.deletedOrGuest
                  ? 'deleted'
                  : 'pending'));
      final statusChanged =
          _lastResolvedStatus != null && _lastResolvedStatus != nextStatus;
      final needsUserMemory =
          decision.isAllowed && MockData().currentUser == null;
      if (!decision.isAllowed && _lastResolvedStatus == 'approved') {
        MainScreenAccessGuard.clearSessionVerified();
        if (mounted) {
          setState(() {
            _authDataFuture = _fetchAuthData(user);
          });
        }
        return;
      }
      if (_lastResolvedStatus == 'pending' && decision.isAllowed) {
        // WaitingApprovalController handles /waiting -> main-screen transitions.
        return;
      }
      if (statusChanged || needsUserMemory) {
        if (mounted) {
          setState(() {
            _authDataFuture = _fetchAuthData(user);
          });
        }
      }
    } catch (e) {
      debugPrint('[AuthWrapper] Silent background refresh notice: $e');
    } finally {
      _isRefreshingInBackground = false;
    }
  }

  Future<UserRegistrationResult> _getCachedRegistrationFallback(
      User? user) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final hasCachedSession = NetworkErrorClassifier.hasAnyCachedSession(prefs);
    final canUsePrefs = SessionIdentityGuard.matchesCachedOwner(
      prefs,
      uid: user?.uid,
      email: user?.email,
    );
    final isSignedInUser = (user != null && !user.isAnonymous) ||
        (canUsePrefs && hasCachedSession);
    if (!canUsePrefs) {
      if (user != null &&
          !user.isAnonymous &&
          !RegistrationSessionGuard.shouldSuppressAutoRedirect) {
        return UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.matrimonial,
          status: 'pending',
          effectiveUid: CanonicalIdentity.resolveEmailUid(
            email: user.email,
            fallbackUid: user.uid,
          ),
        );
      }
      return const UserRegistrationResult(
        isRegistered: false,
        category: RegisteredCategory.none,
        status: 'unregistered',
      );
    }

    final approvalStatus =
        prefs.getString('approval_status')?.toLowerCase().trim() ?? '';
    final resolvedOwnerUid = NetworkErrorClassifier.resolveCachedOwnerUid(
      prefs,
      fbUser: user,
    );
    final cachedUid = resolvedOwnerUid.isNotEmpty
        ? resolvedOwnerUid
        : (user?.uid ??
            prefs.getString('pending_user_id') ??
            prefs.getString('auth_user_id') ??
            prefs.getString('user_id'));

    if (approvalStatus == 'rejected') {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'rejected',
        effectiveUid: cachedUid,
      );
    }

    final resolvedFallbackEmail = user?.email ??
        (canUsePrefs
            ? (prefs.getString('auth_user_email') ??
                prefs.getString('pending_user_email'))
            : null);
    final resolvedFallbackOwnerUid = CanonicalIdentity.resolveEmailUid(
      email: resolvedFallbackEmail,
      fallbackUid: cachedUid ?? user?.uid,
    );
    final isApprovedLocally =
        MainScreenAccessGuard.hasRecentSessionVerification(
              resolvedFallbackOwnerUid,
            ) &&
            SessionIdentityGuard.isLocalApprovalValidForUser(
              prefs,
              uid: resolvedFallbackOwnerUid.isNotEmpty
                  ? resolvedFallbackOwnerUid
                  : (cachedUid ?? user?.uid),
              email: resolvedFallbackEmail,
              requireWaitingConsent: true,
            );
    if (isApprovedLocally) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
        effectiveUid: cachedUid,
      );
    }

    final isSubmitted = prefs.getBool('registration_submitted') ?? false;
    final isPending = approvalStatus == 'pending' ||
        approvalStatus == 'adminreview' ||
        approvalStatus == 'agentreview' ||
        approvalStatus == 'under_verification' ||
        approvalStatus == 'submitted' ||
        isSubmitted ||
        (prefs.getBool('is_pending') ?? false);
    if (isPending) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: cachedUid,
      );
    }

    final isRegistered = prefs.getBool('is_registered') ?? false;
    if (isRegistered ||
        (isSignedInUser &&
            !RegistrationSessionGuard.shouldSuppressAutoRedirect)) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: cachedUid,
      );
    }

    return const UserRegistrationResult(
      isRegistered: false,
      category: RegisteredCategory.none,
      status: 'unregistered',
    );
  }

  Future<void> _loadPrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (_authDataResolved) {
        _prefs = p;
      } else {
        setState(() {
          _prefs = p;
        });
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _fetchAuthData(User? user) {
    return _fetchAuthDataImpl(user).timeout(
      const Duration(seconds: 6),
      onTimeout: () async {
        final fallbackReg = await _getCachedRegistrationFallback(user);
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        return {
          'isMaintenance': false,
          'hasAgreedTerms': _termsAgreedOverride ||
              (prefs.getBool('hasAgreedTerms') ?? false),
          'hasPin': false,
          'announcementRes': null,
          'agentProfile': null,
          'profile': null,
          'isAdmin': false,
          'verificationStatus': fallbackReg.status,
          'regResult': fallbackReg,
          'isKinshipOnly': false,
          'effectiveUid': fallbackReg.effectiveUid ??
              NetworkErrorClassifier.resolveCachedOwnerUid(prefs, fbUser: user),
          'effectiveEmail': user?.email ??
              prefs.getString('auth_user_email') ??
              prefs.getString('pending_user_email'),
          'isApprovedLocally': fallbackReg.isApproved,
          'doubleApprovedAndConsented': false,
          'doubleCheckHadTransientError': true,
          'timedOutApprovedFallback': fallbackReg.isApproved,
        };
      },
    ).then((result) {
      _lastResolvedStatus = result['verificationStatus'] as String?;
      _resolvedAuthData = result;
      _resolvedAuthUid = user?.uid;
      return result;
    }).whenComplete(() {
      _authDataResolved = true;
      _bootWatchdogTimer?.cancel();
    });
  }

  Future<Map<String, dynamic>> _fetchAuthDataImpl(User? user) async {
    try {
      final results = await Future.wait<dynamic>([
        // Maintenance check [0]
        () async {
          try {
            return await FirebaseFirestore.instance
                .collection('app_config')
                .doc('maintenance_mode')
                .get()
                .timeout(const Duration(seconds: 2));
          } catch (_) {
            return null;
          }
        }(),
        // Terms check [1]
        SharedPreferences.getInstance().timeout(const Duration(seconds: 2)),
        // Announcement check [2]
        () async {
          try {
            return await FirebaseFirestore.instance
                .collection('announcements')
                .where('target_type', isEqualTo: 'all')
                .orderBy('created_at', descending: true)
                .limit(1)
                .get()
                .timeout(const Duration(seconds: 2));
          } catch (_) {
            return null;
          }
        }(),
        // Security check [3]
        SecurityService.verifyAppIntegrity(context)
            .timeout(const Duration(seconds: 2), onTimeout: () => false),
        // Ad status check [4]
        MockData()
            .syncAdStatus()
            .timeout(const Duration(seconds: 2), onTimeout: () {}),
        // App Lock check [5]
        BiometricAuthService.instance
            .isAppLockEnabled()
            .timeout(const Duration(seconds: 2), onTimeout: () => false),
        // User Registration & Category check [6]
        () async {
          try {
            return await RegistrationRouteHelper.checkUserRegistrationDetails(
                    user ?? FirebaseAuth.instance.currentUser)
                .timeout(const Duration(seconds: 3));
          } catch (_) {
            return await _getCachedRegistrationFallback(user);
          }
        }(),
      ]).timeout(const Duration(seconds: 4));

      final configDoc = results[0] as DocumentSnapshot<Map<String, dynamic>>?;
      final prefs = results[1] as SharedPreferences;
      final announcementSnap =
          results[2] as QuerySnapshot<Map<String, dynamic>>?;
      final hasPin = results[5] as bool;
      final regResult = results[6] as UserRegistrationResult;
      final verificationStatus = regResult.status;
      final bool isKinshipOnly = regResult.isKinshipOnly ||
          regResult.category == RegisteredCategory.familyTree;

      final fbUser = FirebaseAuth.instance.currentUser;
      final activeUser = user ?? fbUser;
      final authUid = activeUser?.uid;
      final canUseAuthPrefs = activeUser == null ||
          SessionIdentityGuard.matchesCachedOwner(
            prefs,
            uid: authUid,
            email: activeUser.email,
          );
      final resolvedActiveEmail = ProfileEmailLookupHelper.normalizeEmail(
        activeUser?.email ??
            (canUseAuthPrefs
                ? (prefs.getString('auth_user_email') ??
                    prefs.getString('pending_user_email'))
                : null),
      );
      final resolvedCanonical = CanonicalIdentity.resolveEmailUid(
        email: resolvedActiveEmail,
        fallbackUid: regResult.effectiveUid ?? authUid,
        rawData: regResult.data,
      );
      final effectiveUid =
          resolvedCanonical.isNotEmpty ? resolvedCanonical : authUid;
      if (effectiveUid != null && effectiveUid.isNotEmpty) {
        _ensureProfileListener(effectiveUid);
      }
      final lookupIds = <String>{
        if (effectiveUid != null && effectiveUid.isNotEmpty) effectiveUid,
        if (authUid != null && authUid.isNotEmpty) authUid,
      };
      final identityEmail = resolvedActiveEmail.isNotEmpty
          ? resolvedActiveEmail
          : activeUser?.email;
      final currentMemUser = MockData().currentUser;
      if (currentMemUser != null &&
          activeUser != null &&
          !SessionIdentityGuard.profileMatchesIdentity(
            currentMemUser,
            uid: effectiveUid ?? activeUser.uid,
            email: identityEmail,
          )) {
        MockData().clearCurrentUserMemory();
      }

      Map<String, dynamic>? profile;
      Map<String, dynamic>? agentProfile;
      bool isAdmin = false;

      if (effectiveUid != null && effectiveUid.isNotEmpty) {
        for (final targetId in lookupIds) {
          try {
            final agentDoc = await FirebaseFirestore.instance
                .collection('agents')
                .doc(targetId)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (agentDoc.exists && agentDoc.data() != null) {
              agentProfile = agentDoc.data();
              break;
            }
          } on TimeoutException {
            // Agent data is optional for routing; don't spend another timeout
            // on an alias or cause the cached auth future to restart.
            break;
          } catch (e) {
            debugPrint('[AuthWrapper] Firestore agent check notice: $e');
          }
        }

        // Fast initial profile data from regResult (only if identity matches active user)
        if (regResult.data != null &&
            SessionIdentityGuard.profileMapMatchesIdentity(
              regResult.data!,
              uid: effectiveUid,
              email: identityEmail,
            )) {
          profile = Map<String, dynamic>.from(regResult.data!);
        }

        // Fast non-blocking enrichment from users and kurichiyar_profiles
        final resolvedEmail = resolvedActiveEmail;
        Map<String, dynamic>? firestoreUserData;
        for (final targetId in lookupIds) {
          try {
            final doc = await FirebaseFirestore.instance
                .collection('users')
                .doc(targetId)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(milliseconds: 1500));
            if (doc.exists &&
                doc.data() != null &&
                SessionIdentityGuard.profileMapMatchesIdentity(
                  doc.data()!,
                  uid: effectiveUid,
                  email: identityEmail,
                )) {
              firestoreUserData = doc.data();
              break;
            }
          } catch (_) {}
        }

        final docLookupId = SessionIdentityGuard.isRealUserEmail(resolvedEmail)
            ? resolvedEmail
            : effectiveUid;
        final alreadyCanonicalKurichiyar = profile != null &&
            (profile['_col'] ?? '').toString() == 'kurichiyar_profiles' &&
            (profile['_id'] ?? '').toString().trim().toLowerCase() ==
                docLookupId.toLowerCase();
        if (!alreadyCanonicalKurichiyar) {
          for (final candidateId in {docLookupId, ...lookupIds}) {
            try {
              final profDoc = await FirebaseFirestore.instance
                  .collection('kurichiyar_profiles')
                  .doc(candidateId)
                  .get(const GetOptions(source: Source.serverAndCache))
                  .timeout(const Duration(milliseconds: 2000));
              if (profDoc.exists &&
                  profDoc.data() != null &&
                  !CanonicalIdentity.isKinshipOnlyMap(profDoc.data()!) &&
                  SessionIdentityGuard.profileMapMatchesIdentity(
                    profDoc.data()!,
                    uid: effectiveUid,
                    email: identityEmail,
                  )) {
                final rawDoc = <String, dynamic>{
                  '_col': 'kurichiyar_profiles',
                  '_id': profDoc.id,
                  ...profDoc.data()!,
                  if ((profDoc.data()!['id'] ?? '').toString().trim().isEmpty)
                    'id': profDoc.id,
                };
                if (CanonicalIdentity.isApprovedMap(rawDoc)) {
                  for (final staleKey in const [
                    'isApproved',
                    'admin_approved',
                    'approved',
                    'is_rejected',
                    'is_blocked',
                    'isBlocked',
                    'is_banned',
                    'isBanned',
                    'screenMode',
                    'screen_mode',
                    'current_screen',
                    'app_screen_override',
                    'mode',
                    'user_mode',
                  ]) {
                    profile?.remove(staleKey);
                  }
                }
                profile = {...?profile, ...rawDoc};
                break;
              }
            } catch (_) {}
          }
        }

        // Keep `kurichiyar_profiles` strictly authoritative (never overwrite or poison
        // its approval/status/consent/role fields from stale `users` documents).
        if (profile == null &&
            firestoreUserData != null &&
            !regResult.isPending &&
            !regResult.isRejected &&
            !CanonicalIdentity.isKinshipOnlyMap(firestoreUserData)) {
          profile = Map<String, dynamic>.from(firestoreUserData);
        }

        if (profile == null &&
            SessionIdentityGuard.isRealUserEmail(resolvedEmail)) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .where('email', isEqualTo: resolvedEmail)
                .limit(1)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(milliseconds: 1500));
            if (snap.docs.isNotEmpty &&
                !CanonicalIdentity.isKinshipOnlyMap(snap.docs.first.data()) &&
                SessionIdentityGuard.profileMapMatchesIdentity(
                  snap.docs.first.data(),
                  uid: effectiveUid,
                  email: resolvedEmail,
                )) {
              final d = snap.docs.first;
              final dData = d.data();
              profile = <String, dynamic>{
                '_col': 'kurichiyar_profiles',
                '_id': d.id,
                ...dData,
                if ((dData['id'] ?? '').toString().trim().isEmpty) 'id': d.id,
              };
            }
          } catch (_) {}
        }

        bool verifiedInAdminUsers = regResult.isAdmin;
        if (!verifiedInAdminUsers) {
          for (final targetId in lookupIds) {
            try {
              final adminDoc = await FirebaseFirestore.instance
                  .collection('admin_users')
                  .doc(targetId)
                  .get(const GetOptions(source: Source.serverAndCache))
                  .timeout(const Duration(milliseconds: 1500));
              if (adminDoc.exists) {
                verifiedInAdminUsers = true;
                break;
              }
            } catch (_) {}
          }
        }

        final String? verifiedAuthPhone =
            user?.phoneNumber ?? fbUser?.phoneNumber;
        final String verifiedAuthEmail =
            ProfileEmailLookupHelper.normalizeEmail(
          user?.email ?? fbUser?.email,
        );

        final bool isSuperAdminByAuth = AdminConfig.isSuperAdmin(
          phone: verifiedAuthPhone,
          email: verifiedAuthEmail.isNotEmpty ? verifiedAuthEmail : null,
        );

        final bool isProfileAdmin =
            profile != null && CanonicalIdentity.isAdminMap(profile);

        isAdmin = isSuperAdminByAuth || verifiedInAdminUsers || isProfileAdmin;

        if (isSuperAdminByAuth || verifiedInAdminUsers) isAdmin = true;
      }

      final isMaintenanceVal = configDoc?.data()?['config_value'] == 'true' ||
          configDoc?.data()?['enabled'] == true ||
          configDoc?.data()?['value'] == true;
      final Map<String, dynamic>? announcementRes =
          announcementSnap != null && announcementSnap.docs.isNotEmpty
              ? announcementSnap.docs.first.data()
              : null;

      final bool isApprovedLocally =
          SessionIdentityGuard.isLocalApprovalValidForUser(
        prefs,
        uid: effectiveUid,
        email: identityEmail,
        requireWaitingConsent: true,
      );

      bool doubleApprovedAndConsented = false;
      bool doubleCheckHadTransientError = false;
      if (!isKinshipOnly &&
          Firebase.apps.isNotEmpty &&
          (effectiveUid ?? '').isNotEmpty &&
          profile != null &&
          CanonicalIdentity.isMainScreenEligibleMap(
            profile,
            uid: effectiveUid,
            email: identityEmail,
            requireWaitingConsent: true,
          )) {
        final check = await CanonicalIdentity.verifyDoubleApproval(
          db: FirebaseFirestore.instance,
          emailUid: effectiveUid!,
          primaryData: profile,
          requireWaitingConsent: true,
        );
        doubleApprovedAndConsented = check.approved;
        doubleCheckHadTransientError = check.hadTransientError;
        if (doubleApprovedAndConsented) {
          MainScreenAccessGuard.markSessionVerified(
            effectiveUid,
            authUid: activeUser?.uid,
          );
        } else if (!doubleCheckHadTransientError &&
            !_hasVerifiedApprovalLatch(
              uid: effectiveUid,
              email: identityEmail,
            )) {
          MainScreenAccessGuard.clearSessionVerified();
          await SessionIdentityGuard.clearLocalApprovalOnly(prefs);
        }
      } else if (!isKinshipOnly &&
          profile != null &&
          !CanonicalIdentity.isMainScreenEligibleMap(
            profile,
            uid: effectiveUid,
            email: identityEmail,
            requireWaitingConsent: true,
          )) {
        MainScreenAccessGuard.clearSessionVerified();
        await SessionIdentityGuard.clearLocalApprovalOnly(
          prefs,
          status: verificationStatus == 'rejected' ? 'rejected' : 'pending',
        );
      }

      return {
        'isMaintenance': isMaintenanceVal,
        'hasAgreedTerms':
            _termsAgreedOverride || (prefs.getBool('hasAgreedTerms') ?? false),
        'hasPin': hasPin,
        'announcementRes': announcementRes,
        'agentProfile': agentProfile,
        'profile': profile,
        'isAdmin': isAdmin,
        'verificationStatus': verificationStatus,
        'regResult': regResult,
        'isKinshipOnly': isKinshipOnly,
        'effectiveUid': effectiveUid,
        'effectiveEmail': identityEmail,
        'isApprovedLocally': isApprovedLocally,
        'doubleApprovedAndConsented': doubleApprovedAndConsented,
        'doubleCheckHadTransientError': doubleCheckHadTransientError,
        'timedOutApprovedFallback': false,
      };
    } catch (e) {
      debugPrint('[AuthWrapper] _fetchAuthData timeout / error: $e');
      final fallbackReg = await _getCachedRegistrationFallback(user);
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return {
        'isMaintenance': false,
        'hasAgreedTerms':
            _termsAgreedOverride || (prefs.getBool('hasAgreedTerms') ?? false),
        'hasPin': false,
        'announcementRes': null,
        'agentProfile': null,
        'profile': null,
        'isAdmin': false,
        'verificationStatus': fallbackReg.status,
        'regResult': fallbackReg,
        'isKinshipOnly': false,
        'effectiveUid': fallbackReg.effectiveUid ??
            NetworkErrorClassifier.resolveCachedOwnerUid(prefs, fbUser: user),
        'effectiveEmail': user?.email ??
            prefs.getString('auth_user_email') ??
            prefs.getString('pending_user_email'),
        'isApprovedLocally': fallbackReg.isApproved,
        'doubleApprovedAndConsented': false,
        'doubleCheckHadTransientError': true,
        'timedOutApprovedFallback': fallbackReg.isApproved,
      };
    }
  }

  Widget _buildInstantCachedScreen(User? user) {
    if (RegistrationSessionGuard.shouldSuppressAutoRedirect) {
      return RegistrationWizard();
    }
    final keepWaitingMounted = _isWaitingUiMountedFor(user);
    if (_prefs == null) {
      if (keepWaitingMounted) {
        return _waitingScreen();
      }
      if (_bootTimedOut) {
        if (user == null || user.isAnonymous) {
          return const GuestScreen();
        }
        return _traceAuthLoopLoading(
          const MatrimonyLoadingScreen(
            statusText: 'അംഗീകാരം പരിശോധിക്കുന്നു...',
            hasScaffold: true,
          ),
          branch: 'instant-cache-prefs-timeout',
          user: user,
        );
      }
      return _traceAuthLoopLoading(
        const MatrimonyLoadingScreen(
          statusText: 'വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
          hasScaffold: true,
        ),
        branch: 'instant-cache-prefs-loading',
        user: user,
      );
    }
    final cachedRoute = _cachedLiveScreen(user);
    if (cachedRoute != null) return cachedRoute;
    final activeOwner = CanonicalIdentity.resolveEmailUid(
      email: user?.email,
      fallbackUid: user?.uid,
    );
    if (!_hasProfileSnapshotFor(activeOwner) && !keepWaitingMounted) {
      return _traceAuthLoopLoading(
        const MatrimonyLoadingScreen(
          statusText: 'വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
          hasScaffold: true,
        ),
        branch: 'instant-cache-first-profile-snapshot',
        user: user,
      );
    }
    final canUsePrefs = _prefs != null &&
        SessionIdentityGuard.matchesCachedOwner(
          _prefs!,
          uid: user?.uid,
          email: user?.email,
        );
    final cachedUid = canUsePrefs
        ? (_prefs?.getString('auth_user_id') ??
            _prefs?.getString('pending_user_id') ??
            _prefs?.getString('user_id'))
        : null;
    final hasCachedPendingOrRegistered = canUsePrefs &&
        ((_prefs?.getBool('registration_submitted') ?? false) ||
            (_prefs?.getBool('is_pending') ?? false) ||
            (_prefs?.getBool('is_registered') ?? false) ||
            ((_prefs?.getString('approval_status') ?? '').trim().isNotEmpty) ||
            (cachedUid != null && cachedUid.isNotEmpty));

    final activeUid = user?.uid ?? cachedUid;
    if (activeUid == null ||
        activeUid.isEmpty ||
        (user != null && user.isAnonymous && !hasCachedPendingOrRegistered)) {
      return const GuestScreen();
    }

    if (!canUsePrefs) {
      if (keepWaitingMounted) {
        return _waitingScreen();
      }
      if (_bootTimedOut) {
        if ((user == null || user.isAnonymous) &&
            !hasCachedPendingOrRegistered) {
          return const GuestScreen();
        }
        return _traceAuthLoopLoading(
          const MatrimonyLoadingScreen(
            statusText: 'അംഗീകാരം പരിശോധിക്കുന്നു...',
            hasScaffold: true,
          ),
          branch: 'instant-cache-owner-mismatch-timeout',
          user: user,
        );
      }
      return _traceAuthLoopLoading(
        const MatrimonyLoadingScreen(
          statusText: 'വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
          hasScaffold: true,
        ),
        branch: 'instant-cache-owner-mismatch-loading',
        user: user,
      );
    }

    final approvalStatus =
        _prefs?.getString('approval_status')?.toLowerCase().trim() ?? '';
    if (approvalStatus == 'rejected') {
      return const AccountRejectedScreen();
    }

    final instantEmail = user?.email ??
        _prefs?.getString('auth_user_email') ??
        _prefs?.getString('pending_user_email');
    final resolvedInstantUid = CanonicalIdentity.resolveEmailUid(
      email: instantEmail,
      fallbackUid: user?.uid ?? cachedUid,
    );
    final isApprovedLocally = SessionIdentityGuard.isLocalApprovalValidForUser(
      _prefs!,
      uid: resolvedInstantUid.isNotEmpty
          ? resolvedInstantUid
          : (user?.uid ?? cachedUid),
      email: instantEmail,
      requireWaitingConsent: true,
    );
    if (isApprovedLocally) {
      if (MainScreenAccessGuard.hasRecentSessionVerification(
        resolvedInstantUid.isNotEmpty ? resolvedInstantUid : user?.uid,
      )) {
        _clearWaitingUiLatch();
        return DashboardShell(
          verifiedEmailUid: resolvedInstantUid,
          initialProfile:
              _resolvedAuthData?['profile'] as Map<String, dynamic>?,
        );
      }
      if (keepWaitingMounted) {
        return _waitingScreen();
      }
      return _traceAuthLoopLoading(
        const MatrimonyLoadingScreen(
          statusText: 'അംഗീകാരം പരിശോധിക്കുന്നു...',
          hasScaffold: true,
        ),
        branch: 'instant-cache-local-approval-without-recent-verification',
        user: user,
      );
    }

    final isSubmitted = _prefs?.getBool('registration_submitted') ?? false;
    final isPending = approvalStatus == 'pending' ||
        approvalStatus == 'adminreview' ||
        approvalStatus == 'agentreview' ||
        approvalStatus == 'under_verification' ||
        approvalStatus == 'submitted' ||
        isSubmitted ||
        (_prefs?.getBool('is_pending') ?? false);

    if (isPending) {
      return _waitingScreen();
    }

    final isRegistered = _prefs?.getBool('is_registered') ?? false;
    if (isRegistered) {
      return _waitingScreen();
    }

    if ((user != null && !user.isAnonymous) || hasCachedPendingOrRegistered) {
      return (_bootTimedOut || keepWaitingMounted)
          ? _waitingScreen()
          : _traceAuthLoopLoading(
              const MatrimonyLoadingScreen(
                statusText: 'വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
                hasScaffold: true,
              ),
              branch: 'instant-cache-registered-verification',
              user: user,
            );
    }

    return const GuestScreen();
  }

  @override
  Widget build(BuildContext context) {
    if (KurichiyarMatrimonyApp.isTesting) {
      return widget.child ?? const SizedBox.shrink();
    }
    final initialUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final approvedEmailUid = CanonicalIdentity.resolveEmailUid(
      email: ProfileEmailLookupHelper.normalizeEmail(initialUser?.email),
      fallbackUid: initialUser?.uid,
    );
    if (MainScreenAccessGuard.hasApprovedEmailUid(approvedEmailUid)) {
      return DashboardShell(
        verifiedEmailUid: approvedEmailUid,
        initialProfile: _verifiedApprovalProfile ??
            MainScreenAccessGuard.approvedProfileFor(approvedEmailUid),
      );
    }
    return StreamBuilder<User?>(
      initialData: initialUser,
      stream: _authStateStream,
      builder: (context, authSnapshot) {
        final user = authSnapshot.data ??
            (Firebase.apps.isNotEmpty
                ? FirebaseAuth.instance.currentUser
                : null);

        final cachedLiveRoute = _cachedLiveScreen(user);
        if (cachedLiveRoute != null) return cachedLiveRoute;

        if (_lastResolvedStatus == 'blocked' ||
            _lastResolvedStatus == 'guest') {
          _clearWaitingUiLatch();
          return const GuestScreen();
        }
        final activeOwner = CanonicalIdentity.resolveEmailUid(
          email: user?.email,
          fallbackUid: user?.uid,
        );
        if (_lastResolvedStatus == 'pending' &&
            _hasProfileSnapshotFor(activeOwner)) {
          return _waitingScreen();
        }

        if (_hasVerifiedApprovalLatch(uid: user?.uid, email: user?.email) ||
            (_approvalTransitionLocked &&
                (_verifiedApprovalOwnerUid ?? '').isNotEmpty)) {
          debugPrint(
            '[AUTH_LOOP] approval_route source=wrapper_latch '
            'verifiedEmailUid=$_verifiedApprovalOwnerUid',
          );
          _clearWaitingUiLatch();
          final owner = _verifiedApprovalOwnerUid;
          return DashboardShell(
            verifiedEmailUid: owner,
            initialProfile: _verifiedApprovalProfile ??
                _resolvedAuthData?['profile'] as Map<String, dynamic>?,
          );
        }
        final recentOwnerUid = CanonicalIdentity.resolveEmailUid(
          email: ProfileEmailLookupHelper.normalizeEmail(user?.email),
          fallbackUid: user?.uid,
        );
        if (MainScreenAccessGuard.hasRecentSessionVerification(
          recentOwnerUid,
        )) {
          debugPrint(
            '[AUTH_LOOP] approval_route source=waiting_screen_verified '
            'verifiedEmailUid=$recentOwnerUid',
          );
          _clearWaitingUiLatch();
          return DashboardShell(
            verifiedEmailUid: recentOwnerUid,
            initialProfile:
                _resolvedAuthData?['profile'] as Map<String, dynamic>?,
          );
        }
        if (_isWaitingUiMountedFor(user)) {
          return _waitingScreen();
        }

        if (authSnapshot.connectionState == ConnectionState.waiting &&
            user == null &&
            initialUser == null) {
          final cachedUid = _prefs?.getString('auth_user_id') ??
              _prefs?.getString('pending_user_id');
          if ((cachedUid == null || cachedUid.isEmpty) && !_bootTimedOut) {
            return _traceAuthLoopLoading(
              const MatrimonyLoadingScreen(
                statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...',
                hasScaffold: true,
              ),
              branch: 'auth-stream-initial-wait',
              user: user,
            );
          }
          if (_bootTimedOut) {
            return _buildInstantCachedScreen(null);
          }
        }

        if (_authDataFuture == null || _lastUserId != user?.uid) {
          if (_lastUserId != user?.uid) {
            _resolvedAuthData = null;
            _resolvedAuthUid = null;
            if (!_hasVerifiedApprovalLatch(
                uid: user?.uid, email: user?.email)) {
              _verifiedApprovalOwnerUid = null;
              _verifiedApprovalProfile = null;
              _approvalTransitionLocked = false;
            }
            _clearWaitingUiLatch();
          }
          _lastUserId = user?.uid;
          _restartBootWatchdog(
            resetTimeout: _resolvedAuthData == null &&
                !_bootTimedOut &&
                !_isWaitingUiMountedFor(user),
          );
          _authDataFuture = _fetchAuthData(user);
        }

        return FutureBuilder<Map<String, dynamic>>(
          future: _authDataFuture,
          builder: (context, dataSnapshot) {
            final hasStableData =
                _resolvedAuthData != null && _resolvedAuthUid == user?.uid;
            final Map<String, dynamic>? effectiveData =
                (dataSnapshot.hasData && !dataSnapshot.hasError)
                    ? dataSnapshot.data
                    : (hasStableData ? _resolvedAuthData : null);

            if (effectiveData == null) {
              return _buildInstantCachedScreen(user);
            }

            final data = effectiveData;
            final isMaintenance = data['isMaintenance'] as bool;
            final hasAgreedTerms = data['hasAgreedTerms'] as bool;
            final hasPin = data['hasPin'] as bool;
            final isAdmin = data['isAdmin'] as bool;
            final agentProfile = data['agentProfile'] as Map<String, dynamic>?;
            final profile = data['profile'] as Map<String, dynamic>?;
            final verificationStatus = data['verificationStatus'] as String;
            final regResult = data['regResult'] as UserRegistrationResult?;
            final isKinshipOnly = (data['isKinshipOnly'] as bool?) ?? false;

            // 1. Maintenance Mode
            if (isMaintenance && !isAdmin) {
              return const MaintenanceScreen();
            }

            // 2. Terms
            if (!hasAgreedTerms && !_termsAgreedOverride) {
              return TermsAndConditionsPage(
                onAgreed: () async {
                  debugPrint('[AuthWrapper] Terms onAgreed callback received.');
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('hasAgreedTerms', true);
                  if (mounted) {
                    setState(() {
                      _termsAgreedOverride = true;
                      if (_resolvedAuthData != null) {
                        _resolvedAuthData = {
                          ..._resolvedAuthData!,
                          'hasAgreedTerms': true,
                        };
                      }
                      _authDataFuture = null; // Re-fetch clean auth data
                    });
                  }
                },
              );
            }

            // 3. Biometric / Screen Lock on Cold Start
            if (hasPin && !_appLockUnlocked) {
              return AppLockScreen(
                isSetupMode: false,
                onSuccess: () {
                  if (mounted) {
                    setState(() {
                      _appLockUnlocked = true;
                    });
                  }
                },
              );
            }

            // Agent profiles also pass the shared server approval + consent gate.
            if (agentProfile != null ||
                regResult?.category == RegisteredCategory.agent) {
              final agentStatus = (agentProfile?['approval_status'] ??
                      agentProfile?['status'] ??
                      regResult?.status ??
                      'pending')
                  .toString()
                  .toLowerCase()
                  .trim();
              if (agentStatus == 'rejected') {
                return const AccountRejectedScreen();
              }
              final bool doubleOk =
                  (data['doubleApprovedAndConsented'] as bool?) ?? false;
              final bool agentApproved = agentStatus == 'approved' &&
                  agentProfile != null &&
                  ProfileEmailLookupHelper.isApprovedMap(agentProfile) &&
                  doubleOk;
              if (!agentApproved) {
                return _waitingScreen();
              }
              return DashboardShell(
                verifiedEmailUid: data['effectiveUid']?.toString() ??
                    agentProfile['email_uid']?.toString(),
                initialProfile: agentProfile,
              );
            }

            // 5b. Kinship / Family Tree Only User Routing (Strict Wall & Bypasses pending approval)
            if (FeatureToggleService.instance.isFamilyTreeEnabled &&
                (isKinshipOnly ||
                    regResult?.category == RegisteredCategory.familyTree)) {
              final ftStatus = (profile?['approval_status'] ??
                      regResult?.status ??
                      'approved')
                  .toString()
                  .toLowerCase()
                  .trim();
              if (ftStatus == 'rejected') {
                return const AccountRejectedScreen();
              }
              return const RealtimeFamilyTreeScreen();
            }

            final String rawApproval = (profile?['approval_status'] ??
                    profile?['approvalStatus'] ??
                    profile?['status'] ??
                    profile?['account_status'] ??
                    profile?['registration_status'] ??
                    '')
                .toString()
                .toUpperCase()
                .trim();

            final bool canonicalProfileApproved =
                profile != null && CanonicalIdentity.isApprovedMap(profile);

            final bool explicitUnapproved = profile != null &&
                !canonicalProfileApproved &&
                (profile['is_approved'] == false ||
                    profile['isApproved'] == false ||
                    profile['admin_approved'] == false);

            final bool isPendingStatus = (const {
                      'PENDING',
                      'PENDING_REVIEW',
                      'PENDING REVIEW',
                      'PENDING_APPROVAL',
                      'PENDING APPROVAL',
                      'VERIFICATION PENDING',
                      'VERIFICATION_PENDING',
                      'AWAITING_APPROVAL',
                      'AWAITING APPROVAL',
                      'ADMINREVIEW',
                      'AGENTREVIEW',
                      'UNDER_VERIFICATION',
                      'SUBMITTED',
                    }.contains(rawApproval) &&
                    !canonicalProfileApproved) ||
                explicitUnapproved ||
                ((verificationStatus == 'pending' ||
                        regResult?.isPending == true) &&
                    (profile == null ||
                        !canonicalProfileApproved ||
                        profile['_col'] != 'kurichiyar_profiles'));

            final bool isDeleted = (profile != null &&
                    ProfileEmailLookupHelper.isDeletedMap(profile)) ||
                (regResult != null &&
                    (regResult.isDeleted ||
                        (!regResult.isRegistered &&
                            regResult.status == 'deleted')));

            if (isDeleted) {
              unawaited(RegistrationRouteHelper.clearStaleSession());
              return const LoginPage();
            }

            final bool isApprovedLocally =
                data['isApprovedLocally'] as bool? ?? false;
            final bool doubleApprovedAndConsented =
                (data['doubleApprovedAndConsented'] as bool?) ?? false;
            final bool doubleCheckHadTransientError =
                (data['doubleCheckHadTransientError'] as bool?) ?? false;
            final String? effectiveIdentityEmail = user?.email ??
                data['effectiveEmail']?.toString() ??
                profile?['email']?.toString();
            final bool serverSaysPendingOrRejected = isPendingStatus ||
                verificationStatus == 'rejected' ||
                rawApproval == 'REJECTED';
            final String effectiveOwnerUid =
                data['effectiveUid']?.toString() ?? user?.uid ?? '';
            final bool explicitRejectedOrDeleted =
                verificationStatus == 'rejected' ||
                    rawApproval == 'REJECTED' ||
                    (profile != null && profile['is_banned'] == true);
            final bool hasRecentLatchedApproval = _hasVerifiedApprovalLatch(
                  uid: effectiveOwnerUid,
                  email: effectiveIdentityEmail,
                ) &&
                MainScreenAccessGuard.hasRecentSessionVerification(
                  effectiveOwnerUid,
                );
            final bool latchedRecentApproval =
                (doubleCheckHadTransientError || hasRecentLatchedApproval) &&
                    (isApprovedLocally || hasRecentLatchedApproval) &&
                    !explicitRejectedOrDeleted &&
                    MainScreenAccessGuard.hasRecentSessionVerification(
                      effectiveOwnerUid,
                    );
            final bool userIsApproved = (!serverSaysPendingOrRejected &&
                    profile != null &&
                    CanonicalIdentity.isMainScreenEligibleMap(
                      profile,
                      uid: effectiveOwnerUid,
                      email: effectiveIdentityEmail,
                      requireWaitingConsent: true,
                    ) &&
                    doubleApprovedAndConsented) ||
                latchedRecentApproval;

            if (userIsApproved) {
              final resolvedEmail = ProfileEmailLookupHelper.normalizeEmail(
                effectiveIdentityEmail,
              );
              final resolvedOwnerUid = CanonicalIdentity.resolveEmailUid(
                email: resolvedEmail,
                fallbackUid: data['effectiveUid']?.toString() ?? user?.uid,
                rawData: profile,
              );
              unawaited(LiveScreenCache.save(
                resolvedOwnerUid.isNotEmpty ? resolvedOwnerUid : effectiveOwnerUid,
                liveScreen: 'main',
                isApproved: true,
                isBlocked: false,
              ));
              MainScreenAccessGuard.markSessionVerified(
                resolvedOwnerUid.isNotEmpty
                    ? resolvedOwnerUid
                    : (user?.uid ?? ''),
                authUid: user?.uid,
              );
              SharedPreferences.getInstance().then((prefs) {
                SessionIdentityGuard.recordApprovedOwner(
                  prefs,
                  uid: resolvedOwnerUid.isNotEmpty
                      ? resolvedOwnerUid
                      : user?.uid,
                  email: resolvedEmail.isNotEmpty ? resolvedEmail : user?.email,
                  consentAccepted: true,
                );
              });
              if (profile != null) {
                try {
                  final userProfile = UserProfile.fromMap(profile);
                  if (SessionIdentityGuard.profileMatchesIdentity(
                    userProfile,
                    uid: resolvedOwnerUid.isNotEmpty
                        ? resolvedOwnerUid
                        : user?.uid,
                    email:
                        resolvedEmail.isNotEmpty ? resolvedEmail : user?.email,
                  )) {
                    MockData().registerUser(userProfile);
                  }
                } catch (_) {}
              }
              _clearWaitingUiLatch();
              return DashboardShell(
                verifiedEmailUid: resolvedOwnerUid.isNotEmpty
                    ? resolvedOwnerUid
                    : effectiveOwnerUid,
                initialProfile: profile,
              );
            }

            if (!doubleCheckHadTransientError &&
                (serverSaysPendingOrRejected || !userIsApproved) &&
                isApprovedLocally &&
                !_hasVerifiedApprovalLatch(
                  uid: effectiveOwnerUid,
                  email: effectiveIdentityEmail,
                )) {
              MainScreenAccessGuard.clearSessionVerified();
              SharedPreferences.getInstance().then((prefs) async {
                await SessionIdentityGuard.clearLocalApprovalOnly(
                  prefs,
                  status: verificationStatus == 'rejected' ||
                          rawApproval == 'REJECTED'
                      ? 'rejected'
                      : 'pending',
                );
              });
            }

            // 6. Explicit Verification Status Routing
            if (verificationStatus == 'rejected' || rawApproval == 'REJECTED') {
              _clearWaitingUiLatch();
              return const AccountRejectedScreen();
            }

            // Banned check
            if (profile != null && profile['is_banned'] == true) {
              _clearWaitingUiLatch();
              return const BannedScreen();
            }

            // WaitingScreen already completed the canonical double approval and
            // consent gate. Keep that result stable across partial refreshes.
            if (_hasVerifiedApprovalLatch(
              uid: data['effectiveUid']?.toString() ?? user?.uid,
              email: effectiveIdentityEmail,
            )) {
              _clearWaitingUiLatch();
              return DashboardShell(
                verifiedEmailUid: _verifiedApprovalOwnerUid ??
                    data['effectiveUid']?.toString(),
                initialProfile: _verifiedApprovalProfile ?? profile,
              );
            }

            // 7. Strict Unapproved / Pending / Non-consented Guard -> Always land on WaitingScreen
            if (RegistrationSessionGuard.shouldSuppressAutoRedirect) {
              return RegistrationWizard();
            }
            if (profile != null ||
                regResult?.isRegistered == true ||
                isPendingStatus) {
              return _waitingScreen();
            }
            return RegistrationWizard();
          },
        );
      },
    );
  }
}
