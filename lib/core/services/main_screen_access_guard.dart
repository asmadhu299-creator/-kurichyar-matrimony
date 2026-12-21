import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/family_tree/realtime_family_tree_screen.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/waiting_screen.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../backend/canonical_identity.dart';
import '../widgets/banned_screen.dart';
import 'feature_toggle_service.dart';
import 'network_error_classifier.dart';
import 'registration_route_helper.dart';
import 'session_identity_guard.dart';

enum MainScreenAccessStatus {
  allowedApprovedUser,
  waitingRequired,
  rejected,
  banned,
  deletedOrGuest,
  registrationRequired,
  familyTreeRequired,
}

class MainScreenGateDecision {
  final MainScreenAccessStatus status;
  final String effectiveUid;
  final String? email;
  final Map<String, dynamic>? verifiedProfile;
  final bool hadTransientError;

  const MainScreenGateDecision({
    required this.status,
    required this.effectiveUid,
    this.email,
    this.verifiedProfile,
    this.hadTransientError = false,
  });

  bool get isAllowed => status == MainScreenAccessStatus.allowedApprovedUser;
}

/// Centralized zero-bypass gate for Main Screen (`/home` / `DashboardShell`).
/// Requires server-verified double approval and accepted waiting consent.
class MainScreenAccessGuard {
  MainScreenAccessGuard._();

  /// Process-wide one-shot approval latch, keyed by the normalized email UID.
  static final Set<String> approvedEmailUids = <String>{};
  static final Map<String, Map<String, dynamic>> approvedEmailProfiles = {};

  static final Set<int> _redirectingNavigators = <int>{};

  static String? _verifiedSessionUid;
  static String? _verifiedAuthUid;
  static DateTime? _verifiedSessionAt;

  static String normalizeApprovedEmailUid(String? value) {
    final normalized = CanonicalIdentity.normalizeEmail(value);
    return CanonicalIdentity.isRealEmail(normalized) ? normalized : '';
  }

  static void markApprovedEmailUid(
    String? value, {
    Map<String, dynamic>? profile,
  }) {
    final normalized = normalizeApprovedEmailUid(value);
    if (normalized.isEmpty) return;
    approvedEmailUids.add(normalized);
    if (profile != null) {
      approvedEmailProfiles[normalized] = Map<String, dynamic>.unmodifiable(
        profile,
      );
    }
  }

  static bool hasApprovedEmailUid(String? value) {
    final normalized = normalizeApprovedEmailUid(value);
    return normalized.isNotEmpty && approvedEmailUids.contains(normalized);
  }

  static Map<String, dynamic>? approvedProfileFor(String? value) {
    final normalized = normalizeApprovedEmailUid(value);
    return normalized.isEmpty ? null : approvedEmailProfiles[normalized];
  }

  /// Call only from an explicit sign-out action.
  static void clearApprovedEmailUids() {
    approvedEmailUids.clear();
    approvedEmailProfiles.clear();
  }

  static void markSessionVerified(String uid, {String? authUid}) {
    final clean = uid.trim();
    final cleanAuth = (authUid ?? '').trim();
    if (clean.isEmpty && cleanAuth.isEmpty) return;
    final resolvedPrimary = clean.isNotEmpty ? clean : cleanAuth;
    if (_verifiedSessionUid != null && _verifiedSessionUid != resolvedPrimary) {
      _verifiedAuthUid = null;
    }
    _verifiedSessionUid = resolvedPrimary;
    if (cleanAuth.isNotEmpty) {
      _verifiedAuthUid = cleanAuth;
    }
    _verifiedSessionAt = DateTime.now();
  }

  static void clearSessionVerified() {
    _verifiedSessionUid = null;
    _verifiedAuthUid = null;
    _verifiedSessionAt = null;
  }

  static bool hasRecentSessionVerification(String? uid, {String? altUid}) {
    if (_verifiedSessionAt == null) return false;
    if (DateTime.now().difference(_verifiedSessionAt!) >=
        const Duration(seconds: 12)) {
      return false;
    }
    final clean = (uid ?? '').trim();
    final cleanAlt = (altUid ?? '').trim();
    final matchesPrimary = clean.isNotEmpty &&
        (_verifiedSessionUid == clean || _verifiedAuthUid == clean);
    final matchesAlt = cleanAlt.isNotEmpty &&
        (_verifiedSessionUid == cleanAlt || _verifiedAuthUid == cleanAlt);
    return matchesPrimary || matchesAlt;
  }

  static Future<MainScreenGateDecision> verifyAccess({
    User? userOverride,
    FirebaseFirestore? dbOverride,
    Map<String, dynamic>? knownProfile,
  }) async {
    try {
      return await _verifyAccess(
        userOverride: userOverride,
        dbOverride: dbOverride,
        knownProfile: knownProfile,
      );
    } catch (_) {
      clearSessionVerified();
      try {
        final prefs = await SharedPreferences.getInstance();
        await SessionIdentityGuard.clearLocalApprovalOnly(
          prefs,
          status: 'pending',
        );
      } catch (_) {}
      return MainScreenGateDecision(
        status: MainScreenAccessStatus.waitingRequired,
        effectiveUid: (userOverride?.uid ?? '').trim(),
        email: CanonicalIdentity.normalizeEmail(userOverride?.email),
        hadTransientError: true,
      );
    }
  }

  static Future<MainScreenGateDecision> _verifyAccess({
    User? userOverride,
    FirebaseFirestore? dbOverride,
    Map<String, dynamic>? knownProfile,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final fbUser = userOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);

    final canUseCached = fbUser == null ||
        SessionIdentityGuard.matchesCachedOwner(
          prefs,
          uid: fbUser.uid,
          email: fbUser.email,
        );
    final rawEmail = fbUser?.email ??
        knownProfile?['email']?.toString() ??
        (canUseCached
            ? (prefs.getString('auth_user_email') ??
                prefs.getString('pending_user_email'))
            : null);
    final email = CanonicalIdentity.normalizeEmail(rawEmail);
    final resolvedEmail = CanonicalIdentity.isRealEmail(email) ? email : null;
    final fallbackUid = canUseCached
        ? NetworkErrorClassifier.resolveCachedOwnerUid(
            prefs,
            fbUser: fbUser,
            rawData: knownProfile,
          )
        : fbUser.uid.trim();
    final effectiveUid = CanonicalIdentity.resolveEmailUid(
      email: resolvedEmail,
      fallbackUid: fbUser?.uid ?? fallbackUid,
      rawData: knownProfile,
    );

    if (effectiveUid.isEmpty && resolvedEmail == null && fbUser == null) {
      clearSessionVerified();
      return const MainScreenGateDecision(
        status: MainScreenAccessStatus.deletedOrGuest,
        effectiveUid: '',
      );
    }

    final db = dbOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    if (db == null) {
      clearSessionVerified();
      await SessionIdentityGuard.clearLocalApprovalOnly(prefs,
          status: 'pending');
      return MainScreenGateDecision(
        status: MainScreenAccessStatus.waitingRequired,
        effectiveUid: effectiveUid,
        email: resolvedEmail,
        verifiedProfile: knownProfile,
        hadTransientError: true,
      );
    }

    Map<String, dynamic>? primaryData = knownProfile;
    if (dbOverride == null && primaryData == null) {
      try {
        final regResult =
            await RegistrationRouteHelper.checkUserRegistrationDetails(fbUser)
                .timeout(const Duration(seconds: 4));
        if (regResult.isDeleted) {
          clearSessionVerified();
          await RegistrationRouteHelper.clearStaleSession();
          return MainScreenGateDecision(
            status: MainScreenAccessStatus.deletedOrGuest,
            effectiveUid: effectiveUid,
            email: resolvedEmail,
          );
        }
        if (regResult.isRejected) {
          clearSessionVerified();
          await SessionIdentityGuard.clearLocalApprovalOnly(
            prefs,
            status: 'rejected',
          );
          return MainScreenGateDecision(
            status: MainScreenAccessStatus.rejected,
            effectiveUid: effectiveUid,
            email: resolvedEmail,
          );
        }
        if (regResult.data?['is_banned'] == true ||
            regResult.data?['is_blocked'] == true ||
            regResult.data?['isBlocked'] == true) {
          clearSessionVerified();
          return MainScreenGateDecision(
            status: MainScreenAccessStatus.banned,
            effectiveUid: effectiveUid,
            email: resolvedEmail,
          );
        }
        if (FeatureToggleService.instance.isFamilyTreeEnabled &&
            regResult.isKinshipOnly) {
          clearSessionVerified();
          return MainScreenGateDecision(
            status: MainScreenAccessStatus.familyTreeRequired,
            effectiveUid: effectiveUid,
            email: resolvedEmail,
          );
        }
        if (!regResult.isRegistered) {
          clearSessionVerified();
          final hasCached = NetworkErrorClassifier.hasAnyCachedSession(prefs);
          return MainScreenGateDecision(
            status: (fbUser != null && !fbUser.isAnonymous) || hasCached
                ? MainScreenAccessStatus.registrationRequired
                : MainScreenAccessStatus.deletedOrGuest,
            effectiveUid: effectiveUid,
            email: resolvedEmail,
          );
        }
        if (regResult.status != 'approved' || !regResult.isApproved) {
          clearSessionVerified();
          await SessionIdentityGuard.clearLocalApprovalOnly(
            prefs,
            status: 'pending',
          );
          return MainScreenGateDecision(
            status: MainScreenAccessStatus.waitingRequired,
            effectiveUid: regResult.effectiveUid ?? effectiveUid,
            email: resolvedEmail,
          );
        }
        primaryData = regResult.data;
      } catch (_) {}
    }

    final checkUid =
        effectiveUid.isNotEmpty ? effectiveUid : (fbUser?.uid ?? '').trim();
    final check = await CanonicalIdentity.verifyDoubleApproval(
      db: db,
      emailUid: checkUid,
      primaryData: primaryData,
      requireWaitingConsent: true,
    );

    if (check.approved) {
      await SessionIdentityGuard.recordApprovedOwner(
        prefs,
        uid: checkUid,
        email: resolvedEmail ?? check.serverData?['email']?.toString(),
        consentAccepted: true,
      );
      markSessionVerified(checkUid, authUid: fbUser?.uid);
      return MainScreenGateDecision(
        status: MainScreenAccessStatus.allowedApprovedUser,
        effectiveUid: checkUid,
        email: resolvedEmail,
        verifiedProfile: check.serverData ?? primaryData,
      );
    }

    if (!check.hadTransientError) {
      clearSessionVerified();
      final sData = check.serverData;
      if (sData != null && CanonicalIdentity.isDeletedMap(sData)) {
        await RegistrationRouteHelper.clearStaleSession();
        return MainScreenGateDecision(
          status: MainScreenAccessStatus.deletedOrGuest,
          effectiveUid: checkUid,
          email: resolvedEmail,
        );
      }
      if (sData != null &&
          (sData['is_banned'] == true ||
              sData['is_blocked'] == true ||
              sData['isBlocked'] == true)) {
        return MainScreenGateDecision(
          status: MainScreenAccessStatus.banned,
          effectiveUid: checkUid,
          email: resolvedEmail,
        );
      }
      final rawServerStatus =
          (sData?['approval_status'] ?? sData?['status'] ?? '')
              .toString()
              .toLowerCase()
              .trim();
      if (sData != null &&
          (sData['is_rejected'] == true || rawServerStatus == 'rejected')) {
        await SessionIdentityGuard.clearLocalApprovalOnly(
          prefs,
          status: 'rejected',
        );
        return MainScreenGateDecision(
          status: MainScreenAccessStatus.rejected,
          effectiveUid: checkUid,
          email: resolvedEmail,
        );
      }
      await SessionIdentityGuard.clearLocalApprovalOnly(
        prefs,
        status: 'pending',
      );
      return MainScreenGateDecision(
        status: MainScreenAccessStatus.waitingRequired,
        effectiveUid: checkUid,
        email: resolvedEmail,
      );
    }

    if (hasRecentSessionVerification(checkUid, altUid: fbUser?.uid) &&
        SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: checkUid,
          email: resolvedEmail,
          requireWaitingConsent: true,
        )) {
      return MainScreenGateDecision(
        status: MainScreenAccessStatus.allowedApprovedUser,
        effectiveUid: checkUid,
        email: resolvedEmail,
        verifiedProfile: primaryData,
        hadTransientError: true,
      );
    }

    clearSessionVerified();
    await SessionIdentityGuard.clearLocalApprovalOnly(prefs, status: 'pending');
    return MainScreenGateDecision(
      status: MainScreenAccessStatus.waitingRequired,
      effectiveUid: checkUid,
      email: resolvedEmail,
      hadTransientError: true,
    );
  }

  static Future<void> navigateIfAllowed(
    BuildContext context, {
    bool replace = false,
  }) async {
    final decision = await verifyAccess();
    if (!context.mounted) return;
    if (decision.isAllowed) {
      final currentRoute = ModalRoute.of(context);
      if (currentRoute?.isCurrent == true &&
          (currentRoute?.settings.name == '/home' ||
              currentRoute?.settings.name == '/dashboard')) {
        return;
      }
      if (replace) {
        Navigator.of(context).pushReplacementNamed('/home');
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
      }
      return;
    }
    await redirectForDecision(context, decision.status);
  }

  static Future<void> redirectForDecision(
    BuildContext context,
    MainScreenAccessStatus status,
  ) async {
    if (!context.mounted) return;
    final nav = Navigator.of(context);
    final navigatorKey = identityHashCode(nav);
    if (ModalRoute.of(context)?.isCurrent == false ||
        !_redirectingNavigators.add(navigatorKey)) {
      return;
    }
    try {
      clearSessionVerified();
      if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      switch (status) {
        case MainScreenAccessStatus.deletedOrGuest:
          try {
            await RegistrationRouteHelper.clearStaleSession();
          } catch (_) {}
          if (context.mounted) {
            _pushNamedOrFallback(context, '/guest', const GuestScreen());
          }
          return;
        case MainScreenAccessStatus.rejected:
          await _clearLocalApprovalSafely('rejected');
          if (context.mounted) {
            _pushNamedOrFallback(
              context,
              '/waiting',
              const AccountRejectedScreen(),
            );
          }
          return;
        case MainScreenAccessStatus.banned:
          await _clearLocalApprovalSafely('rejected');
          if (context.mounted) {
            _pushNamedOrFallback(context, '/guest', const BannedScreen());
          }
          return;
        case MainScreenAccessStatus.familyTreeRequired:
          if (context.mounted) {
            _pushNamedOrFallback(
              context,
              '/family_tree',
              const RealtimeFamilyTreeScreen(),
            );
          }
          return;
        case MainScreenAccessStatus.registrationRequired:
          final fbUser = Firebase.apps.isNotEmpty
              ? FirebaseAuth.instance.currentUser
              : null;
          if (context.mounted) {
            _pushNamedOrFallback(
              context,
              '/registration_type_selection',
              RegistrationTypeSelectionScreen(
                authenticatedUser: fbUser,
                initialEmail: fbUser?.email,
                initialPhone: fbUser?.phoneNumber,
                isMandatory: true,
              ),
            );
          }
          return;
        case MainScreenAccessStatus.waitingRequired:
        case MainScreenAccessStatus.allowedApprovedUser:
          await _clearLocalApprovalSafely('pending');
          if (context.mounted) {
            _pushNamedOrFallback(context, '/waiting', const WaitingScreen());
          }
          return;
      }
    } finally {
      _redirectingNavigators.remove(navigatorKey);
    }
  }

  static Future<void> _clearLocalApprovalSafely(String status) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await SessionIdentityGuard.clearLocalApprovalOnly(prefs, status: status);
    } catch (_) {}
  }

  static void _pushNamedOrFallback(
    BuildContext context,
    String routeName,
    Widget fallbackScreen,
  ) {
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
    final nav = Navigator.of(context);
    try {
      nav.pushNamedAndRemoveUntil(routeName, (_) => false);
    } catch (_) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => fallbackScreen),
        (_) => false,
      );
    }
  }
}
