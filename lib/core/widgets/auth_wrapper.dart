import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/admin_config.dart';
import 'banned_screen.dart';
import 'maintenance_screen.dart';
import '../services/security_service.dart';
import '../../features/auth_splash/terms_and_conditions_page.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../services/biometric_auth_service.dart';
import '../services/profile_email_lookup_helper.dart';
import '../services/registration_route_helper.dart';
import '../services/feature_toggle_service.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/security/app_lock_screen.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/registration/profile_completion_screen.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/registration_wizard.dart';
import '../../features/registration/widgets/verification_pending_screen.dart';

import '../../features/agent_dashboard/agent_dashboard_shell.dart';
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
  bool _hasRouted = false;
  bool _termsAgreedOverride = false;
  bool _appLockUnlocked = false;
  SharedPreferences? _prefs;
  String? _lastUserId;
  Future<Map<String, dynamic>>? _authDataFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPrefs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final activeUid = FirebaseAuth.instance.currentUser?.uid;
      // If user session hasn't changed on resume, keep current screen immediately visible!
      // Do NOT reset _authDataFuture or show a loading UI.
      if (activeUid == _lastUserId && _authDataFuture != null) {
        _silentBackgroundRefresh(FirebaseAuth.instance.currentUser);
      } else if (activeUid != _lastUserId) {
        _lastUserId = activeUid;
        if (mounted) {
          setState(() {
            _authDataFuture = _fetchAuthData(FirebaseAuth.instance.currentUser);
          });
        }
      }
    }
  }

  Future<void> _silentBackgroundRefresh(User? user) async {
    try {
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails(user)
          .timeout(const Duration(seconds: 3));
      if (mounted && regResult.isApproved) {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        await prefs.setString('approval_status', 'approved');
        await prefs.setBool('is_approved', true);
        await prefs.setBool('isApproved', true);
      }
    } catch (e) {
      debugPrint('[AuthWrapper] Silent background refresh notice: $e');
    }
  }

  Future<UserRegistrationResult> _getCachedRegistrationFallback(User? user) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final approvalStatus = prefs.getString('approval_status')?.toLowerCase().trim() ?? '';
    final isApprovedLocally = (approvalStatus == 'approved') ||
        (prefs.getBool('is_approved') == true) ||
        (prefs.getBool('isApproved') == true);

    final cachedUid = user?.uid ??
        prefs.getString('pending_user_id') ??
        prefs.getString('auth_user_id') ??
        prefs.getString('user_id');

    if (isApprovedLocally) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
        effectiveUid: cachedUid,
      );
    }

    if (approvalStatus == 'rejected') {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'rejected',
        effectiveUid: cachedUid,
      );
    }

    final isSubmitted = prefs.getBool('registration_submitted') ?? false;
    final isPending = approvalStatus == 'pending' || isSubmitted || (prefs.getBool('is_pending') ?? false);
    if (isPending) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'pending',
        effectiveUid: cachedUid,
      );
    }

    final isRegistered = prefs.getBool('is_registered') ?? false;
    if (isRegistered) {
      return UserRegistrationResult(
        isRegistered: true,
        category: RegisteredCategory.matrimonial,
        status: 'approved',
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
      if (mounted) {
        setState(() {
          _prefs = p;
        });
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _fetchAuthData(User? user) async {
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
        MockData().syncAdStatus().timeout(const Duration(seconds: 2), onTimeout: () {}),
        // App Lock check [5]
        BiometricAuthService.instance.isAppLockEnabled()
            .timeout(const Duration(seconds: 2), onTimeout: () => false),
        // User Registration & Category check [6]
        () async {
          try {
            return await RegistrationRouteHelper.checkUserRegistrationDetails(user ?? FirebaseAuth.instance.currentUser)
                .timeout(const Duration(seconds: 3));
          } catch (_) {
            return await _getCachedRegistrationFallback(user);
          }
        }(),
      ]).timeout(const Duration(seconds: 4));

    final configDoc = results[0] as DocumentSnapshot<Map<String, dynamic>>?;
    final prefs = results[1] as SharedPreferences;
    final announcementSnap = results[2] as QuerySnapshot<Map<String, dynamic>>?;
    final hasPin = results[5] as bool;
    final regResult = results[6] as UserRegistrationResult;
    final verificationStatus = regResult.status;
    final bool isKinshipOnly = regResult.isKinshipOnly || regResult.category == RegisteredCategory.familyTree;

    final fbUser = FirebaseAuth.instance.currentUser;
    final activeUser = user ?? fbUser;
    final effectiveUid = activeUser?.uid;

    Map<String, dynamic>? profile;
    Map<String, dynamic>? agentProfile;
    bool isAdmin = false;

    if (effectiveUid != null && effectiveUid.isNotEmpty) {
      try {
        final agentDoc = await FirebaseFirestore.instance
            .collection('agents')
            .doc(effectiveUid)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 2));
        if (agentDoc.exists && agentDoc.data() != null) {
          agentProfile = agentDoc.data();
        }
      } catch (e) {
        debugPrint('[AuthWrapper] Firestore agent check notice: $e');
      }

      // Fast initial profile data from regResult
      if (regResult.data != null) {
        profile = Map<String, dynamic>.from(regResult.data!);
      }

      // Fast non-blocking enrichment from users and kurichiyar_profiles
      Map<String, dynamic>? firestoreUserData;
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(effectiveUid)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(milliseconds: 1500));
        if (doc.exists && doc.data() != null) {
          firestoreUserData = doc.data();
        }
      } catch (_) {}

      try {
        final profDoc = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(effectiveUid)
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(milliseconds: 1500));
        if (profDoc.exists && profDoc.data() != null) {
          profile = {...?profile, ...profDoc.data()!};
        }
      } catch (_) {}

      if (firestoreUserData != null) {
        profile = {...firestoreUserData, ...?profile};
      }

      if ((profile == null || !ProfileEmailLookupHelper.isApprovedMap(profile!)) && activeUser?.email != null && activeUser!.email!.isNotEmpty) {
        final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(activeUser.email);
        for (final col in const ['kurichiyar_profiles', 'users']) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection(col)
                .where('email', isEqualTo: cleanEmail)
                .limit(1)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(milliseconds: 1500));
            if (snap.docs.isNotEmpty) {
              profile = {...?profile, ...snap.docs.first.data()};
              if (ProfileEmailLookupHelper.isApprovedMap(profile!)) break;
            }
          } catch (_) {}
        }
      }

      final String? profilePhone = profile?['phone'] ??
          profile?['guardian_phone'] ??
          profile?['public_display_number'];
      final String? firestorePhone =
          firestoreUserData?['phone'] ?? firestoreUserData?['guardian_phone'];
      final String? role = (profile?['role'] ?? firestoreUserData?['role'])
          ?.toString()
          .toLowerCase()
          .trim();

      final bool isSuperAdminByPhone = AdminConfig.isSuperAdmin(
        phone: user?.phoneNumber ??
            fbUser?.phoneNumber ??
            profilePhone ??
            firestorePhone,
        email:
            user?.email ?? fbUser?.email ?? prefs.getString('auth_user_email'),
      );

      isAdmin = isSuperAdminByPhone ||
          role == 'admin' ||
          role == 'super_admin' ||
          firestoreUserData?['isAdmin'] == true;

      if (isSuperAdminByPhone || isAdmin) {
        isAdmin = true;
        // Automatically sync admin role to Firestore
        unawaited(AdminConfig.ensureAdminRecord(
          effectiveUid,
          phone: profilePhone ??
              firestorePhone ??
              user?.phoneNumber ??
              fbUser?.phoneNumber,
          email: user?.email ?? fbUser?.email,
        ));
      }
    }

    final isMaintenanceVal = configDoc?.data()?['config_value'] == 'true' ||
        configDoc?.data()?['enabled'] == true ||
        configDoc?.data()?['value'] == true;
    final Map<String, dynamic>? announcementRes =
        announcementSnap != null && announcementSnap.docs.isNotEmpty
            ? announcementSnap.docs.first.data()
            : null;

    final bool isApprovedLocally =
        (prefs.getString('approval_status')?.toLowerCase() == 'approved') ||
        (prefs.getBool('is_approved') == true) ||
        (prefs.getBool('isApproved') == true);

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
      'isApprovedLocally': isApprovedLocally,
    };
    } catch (e) {
      debugPrint('[AuthWrapper] _fetchAuthData timeout / error: $e');
      final fallbackReg = await _getCachedRegistrationFallback(user);
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      return {
        'isMaintenance': false,
        'hasAgreedTerms': _termsAgreedOverride || (prefs.getBool('hasAgreedTerms') ?? false),
        'hasPin': false,
        'announcementRes': null,
        'agentProfile': null,
        'profile': null,
        'isAdmin': false,
        'verificationStatus': fallbackReg.status,
        'regResult': fallbackReg,
        'isKinshipOnly': false,
        'effectiveUid': user?.uid,
        'isApprovedLocally': fallbackReg.isApproved,
      };
    }
  }

  void _routeOnce(String routeName, {Object? arguments, Widget? page}) {
    if (_hasRouted) return;
    _hasRouted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (page != null) {
        Navigator.of(context)
            .pushReplacement(MaterialPageRoute(builder: (_) => page));
      } else {
        Navigator.of(context)
            .pushReplacementNamed(routeName, arguments: arguments);
      }
    });
  }

  void _handleUnauthenticated() async {
    MockData().logout();
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_user_id');
      await prefs.remove('pending_user_id');
      await prefs.remove('user_id');
      await prefs.remove('approval_status');
      await prefs.remove('is_approved');
      await prefs.remove('registration_submitted');
    } catch (_) {}
  }

  Widget _buildInstantCachedScreen(User? user) {
    final cachedUid = _prefs?.getString('auth_user_id') ??
        _prefs?.getString('pending_user_id') ??
        _prefs?.getString('user_id');

    final activeUid = user?.uid ?? cachedUid;
    if (activeUid == null || activeUid.isEmpty || (user != null && user.isAnonymous)) {
      return widget.child ?? const GuestScreen();
    }

    final approvalStatus = _prefs?.getString('approval_status')?.toLowerCase().trim() ?? '';
    final isApprovedLocally = (approvalStatus == 'approved') ||
        (_prefs?.getBool('is_approved') == true) ||
        (_prefs?.getBool('isApproved') == true);

    if (isApprovedLocally) {
      if (widget.child != null) return widget.child!;
      return const DashboardShell();
    }

    if (approvalStatus == 'rejected') {
      return const AccountRejectedScreen();
    }

    final isSubmitted = _prefs?.getBool('registration_submitted') ?? false;
    final isPending = approvalStatus == 'pending' || isSubmitted || (_prefs?.getBool('is_pending') ?? false);

    if (isPending) {
      return const VerificationPendingScreen();
    }

    final isRegistered = _prefs?.getBool('is_registered') ?? false;
    if (!isRegistered) {
      return const GuestScreen();
    }

    if (widget.child != null) return widget.child!;
    return const DashboardShell();
  }

  @override
  Widget build(BuildContext context) {
    if (KurichiyarMatrimonyApp.isTesting) {
      return widget.child ?? const SizedBox.shrink();
    }
    final initialUser = FirebaseAuth.instance.currentUser;
    return StreamBuilder<User?>(
      initialData: initialUser,
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data ?? FirebaseAuth.instance.currentUser;

        if (authSnapshot.connectionState == ConnectionState.waiting &&
            user == null &&
            initialUser == null) {
          final cachedUid = _prefs?.getString('auth_user_id') ?? _prefs?.getString('pending_user_id');
          if (cachedUid == null || cachedUid.isEmpty) {
            return const MatrimonyLoadingScreen(
              statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...',
              hasScaffold: true,
            );
          }
        }

        if (_authDataFuture == null || _lastUserId != user?.uid) {
          _lastUserId = user?.uid;
          _authDataFuture = _fetchAuthData(user);
        }

        return FutureBuilder<Map<String, dynamic>>(
          future: _authDataFuture,
          builder: (context, dataSnapshot) {
            if (dataSnapshot.connectionState == ConnectionState.waiting || !dataSnapshot.hasData) {
              return _buildInstantCachedScreen(user);
            }

            if (dataSnapshot.hasError || dataSnapshot.data == null) {
              return _buildInstantCachedScreen(user);
            }

            final data = dataSnapshot.data!;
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

            // 4. Super Admin / Admin Role Routing
            if (isAdmin) {
              if (profile != null) {
                try {
                  final userProfile = UserProfile.fromMap(profile);
                  MockData().registerUser(userProfile);
                } catch (_) {}
              }
              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            // 5. Agent Profile Routing (Directs to Matrimony Dashboard)
            if (agentProfile != null || regResult?.category == RegisteredCategory.agent) {
              final agentStatus = (agentProfile?['approval_status'] ?? agentProfile?['status'] ?? regResult?.status ?? 'approved').toString().toLowerCase().trim();
              if (agentStatus == 'rejected') {
                return const AccountRejectedScreen();
              }
              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            // 5b. Kinship / Family Tree Only User Routing (Strict Wall & Bypasses pending approval)
            if (FeatureToggleService.instance.isFamilyTreeEnabled &&
                (isKinshipOnly || regResult?.category == RegisteredCategory.familyTree)) {
              final ftStatus = (profile?['approval_status'] ?? regResult?.status ?? 'approved').toString().toLowerCase().trim();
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

            final bool isApprovedInProfile = profile != null &&
                ProfileEmailLookupHelper.isApprovedMap(profile);

            final bool isPendingStatus = rawApproval == 'PENDING' ||
                rawApproval == 'ADMINREVIEW' ||
                rawApproval == 'AGENTREVIEW' ||
                rawApproval == 'UNDER_VERIFICATION' ||
                rawApproval == 'SUBMITTED' ||
                verificationStatus == 'pending' ||
                regResult?.isPending == true;

            final bool isDeleted = (profile != null &&
                    ProfileEmailLookupHelper.isDeletedMap(profile)) ||
                (regResult != null && (regResult.isDeleted || (!regResult.isRegistered && regResult.status == 'deleted')));

            if (isDeleted) {
              unawaited(RegistrationRouteHelper.clearStaleSession());
              return const GuestScreen();
            }

            final bool isApprovedLocally = data['isApprovedLocally'] as bool? ?? false;
            final bool hasServerProfile = profile != null || (regResult?.isRegistered == true);
            final bool userIsApproved = isApprovedLocally ||
                (hasServerProfile && (regResult?.isApproved == true || isApprovedInProfile));

            if (userIsApproved) {
              SharedPreferences.getInstance().then((prefs) {
                prefs.setString('approval_status', 'approved');
                prefs.setBool('is_approved', true);
                prefs.setBool('isApproved', true);
              });
              if (profile != null) {
                try {
                  final userProfile = UserProfile.fromMap(profile);
                  MockData().registerUser(userProfile);
                } catch (_) {}
              }
              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            // 6. Explicit Verification Status Routing
            if (verificationStatus == 'rejected' || rawApproval == 'REJECTED') {
              return const AccountRejectedScreen();
            }

            // Banned check
            if (profile != null && profile['is_banned'] == true) {
              return const BannedScreen();
            }

            // 7. Strict Unapproved / Pending / New User Guard
            if (!userIsApproved) {
              if (profile != null || regResult?.isRegistered == true || isPendingStatus) {
                return const VerificationPendingScreen();
              }
              return RegistrationWizard();
            }

            // 8. Approved User Routing
            if (profile != null) {
              try {
                final userProfile = UserProfile.fromMap(profile);
                MockData().registerUser(userProfile);
              } catch (_) {}
            }

            if (FeatureToggleService.instance.isFamilyTreeEnabled &&
                (isKinshipOnly || regResult?.category == RegisteredCategory.familyTree)) {
              return const RealtimeFamilyTreeScreen();
            }
            if (regResult?.category == RegisteredCategory.agent) {
              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            if (widget.child != null) return widget.child!;
            return const DashboardShell();
          },
        );
      },
    );
  }
}

