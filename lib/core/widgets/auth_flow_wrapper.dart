import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../backend/canonical_identity.dart';
import '../services/main_screen_access_guard.dart';
import '../services/registration_route_helper.dart';
import '../services/session_identity_guard.dart';
import 'auth_flow_helper.dart';

typedef GuestLoginScreen = GuestScreen;
typedef RegistrationSelectionScreen = RegistrationTypeSelectionScreen;
typedef MainHomeScreen = DashboardShell;

/// Routes unauthenticated users to GuestScreen and signed-in users by approval status.
class AuthFlowWrapper extends StatefulWidget {
  final Widget? homePage;
  final Widget? guestPage;
  final Widget? registrationPage;

  const AuthFlowWrapper({
    super.key,
    this.homePage,
    this.guestPage,
    this.registrationPage,
  });

  @override
  State<AuthFlowWrapper> createState() => _AuthFlowWrapperState();
}

class _AuthFlowWrapperState extends State<AuthFlowWrapper>
    with WidgetsBindingObserver {
  String? _lastUid;
  Future<UserRegistrationResult>? _regFuture;
  UserRegistrationResult? _lastResolvedReg;
  late final Stream<User?> _authStateStream;
  SharedPreferences? _prefs;
  bool _timedOut = false;
  bool _regResolved = false;
  bool _wasBackgrounded = false;
  Timer? _watchdogTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authStateStream = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.authStateChanges().distinct(
              (prev, next) =>
                  prev?.uid == next?.uid &&
                  prev?.email == next?.email &&
                  prev?.isAnonymous == next?.isAnonymous,
            )
        : const Stream<User?>.empty();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() => _prefs = prefs);
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      return;
    }
    if (state == AppLifecycleState.resumed && _wasBackgrounded && mounted) {
      _wasBackgrounded = false;
      final current =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      if (current != null) {
        setState(() {
          _ensureFuture(current, force: true);
        });
      }
    }
  }

  UserRegistrationResult _buildCachedFallback(User firebaseUser) {
    final prefs = _prefs;
    final resolvedEmail = firebaseUser.email ??
        prefs?.getString('auth_user_email') ??
        prefs?.getString('pending_user_email');
    final canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: resolvedEmail,
      fallbackUid: firebaseUser.uid,
    );
    final isLocallyApproved = prefs != null &&
        MainScreenAccessGuard.hasRecentSessionVerification(
          canonicalUid,
          altUid: firebaseUser.uid,
        ) &&
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: canonicalUid.isNotEmpty ? canonicalUid : firebaseUser.uid,
          email: resolvedEmail,
          requireWaitingConsent: true,
        );
    final status = isLocallyApproved
        ? 'approved'
        : ((prefs?.getString('approval_status')?.toLowerCase().trim() ==
                'rejected')
            ? 'rejected'
            : 'pending');
    return UserRegistrationResult(
      isRegistered: true,
      category: RegisteredCategory.matrimonial,
      status: status,
      effectiveUid: canonicalUid.isNotEmpty ? canonicalUid : firebaseUser.uid,
    );
  }

  void _ensureFuture(User firebaseUser, {bool force = false}) {
    if (!force && _regFuture != null && _lastUid == firebaseUser.uid) return;
    if (_lastUid != firebaseUser.uid) {
      _lastResolvedReg = null;
    }
    _lastUid = firebaseUser.uid;
    _timedOut = false;
    _regResolved = false;
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && !_timedOut && !_regResolved) {
        setState(() => _timedOut = true);
      }
    });
    _regFuture = _verifyStrictRegistration(firebaseUser)
        .timeout(
      const Duration(milliseconds: 5000),
      onTimeout: () => _buildCachedFallback(firebaseUser),
    )
        .then((res) {
      _lastResolvedReg = res;
      return res;
    }).whenComplete(() {
      _regResolved = true;
      _watchdogTimer?.cancel();
    });
  }

  Future<UserRegistrationResult> _verifyStrictRegistration(
    User firebaseUser,
  ) async {
    final res = await RegistrationRouteHelper.checkUserRegistrationDetails(
      firebaseUser,
    );
    if (res.category == RegisteredCategory.familyTree || !res.isRegistered) {
      return res;
    }
    if (!res.isApproved) {
      MainScreenAccessGuard.clearSessionVerified();
      return res;
    }
    final decision = await MainScreenAccessGuard.verifyAccess(
      userOverride: firebaseUser,
      knownProfile: res.data,
    );
    if (!decision.isAllowed) {
      return UserRegistrationResult(
        isRegistered: res.isRegistered,
        category: res.category,
        status: decision.status == MainScreenAccessStatus.rejected
            ? 'rejected'
            : (decision.status == MainScreenAccessStatus.deletedOrGuest
                ? 'deleted'
                : 'pending'),
        data: res.data,
        effectiveUid: decision.effectiveUid.isNotEmpty
            ? decision.effectiveUid
            : res.effectiveUid,
      );
    }
    MainScreenAccessGuard.markSessionVerified(
      decision.effectiveUid.isNotEmpty
          ? decision.effectiveUid
          : (res.effectiveUid ?? firebaseUser.uid),
      authUid: firebaseUser.uid,
    );
    return UserRegistrationResult(
      isRegistered: res.isRegistered,
      category: res.category,
      status: res.status,
      data: res.data,
      effectiveUid: decision.effectiveUid.isNotEmpty
          ? decision.effectiveUid
          : res.effectiveUid,
      serverVerifiedApproval: true,
    );
  }

  @override
  void dispose() {
    _watchdogTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    return StreamBuilder<User?>(
      initialData: initialUser,
      stream: _authStateStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null &&
            initialUser == null &&
            !_timedOut) {
          return AuthFlowHelper.loadingScreen('ആപ്പ് സജ്ജീകരിക്കുന്നു...');
        }
        final firebaseUser = snapshot.data ??
            (Firebase.apps.isNotEmpty
                ? FirebaseAuth.instance.currentUser
                : null);
        if (firebaseUser == null) {
          return widget.guestPage ?? const GuestScreen();
        }
        _ensureFuture(firebaseUser);
        return FutureBuilder<UserRegistrationResult>(
          future: _regFuture,
          builder: (_, userSnap) {
            if (userSnap.connectionState == ConnectionState.waiting) {
              if (_lastResolvedReg != null) {
                return AuthFlowHelper.resolveDestination(
                  firebaseUser: firebaseUser,
                  regResult: _lastResolvedReg,
                  homePage: widget.homePage,
                  registrationPage: widget.registrationPage,
                );
              }
              if (_timedOut) {
                return AuthFlowHelper.resolveDestination(
                  firebaseUser: firebaseUser,
                  regResult: _buildCachedFallback(firebaseUser),
                  homePage: widget.homePage,
                  registrationPage: widget.registrationPage,
                );
              }
              return AuthFlowHelper.loadingScreen(
                  'വിവരങ്ങൾ പരിശോധിക്കുന്നു...');
            }
            if (userSnap.hasError) {
              debugPrint(
                  '[AuthFlowWrapper] Registration check error: ${userSnap.error}');
              return AuthFlowHelper.resolveDestination(
                firebaseUser: firebaseUser,
                regResult: _buildCachedFallback(firebaseUser),
                homePage: widget.homePage,
                registrationPage: widget.registrationPage,
              );
            }
            return AuthFlowHelper.resolveDestination(
              firebaseUser: firebaseUser,
              regResult: userSnap.data,
              homePage: widget.homePage,
              registrationPage: widget.registrationPage,
            );
          },
        );
      },
    );
  }
}
