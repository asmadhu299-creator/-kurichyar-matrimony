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
import '../services/registration_route_helper.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/security/app_lock_screen.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/registration/profile_completion_screen.dart';
import '../../features/registration/registration_type_selection_screen.dart';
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

class _AuthWrapperState extends State<AuthWrapper> {
  bool _hasRouted = false;
  bool _termsAgreedOverride = false;
  bool _appLockUnlocked = false;

  Future<Map<String, dynamic>> _fetchAuthData(User? user) async {
    final results = await Future.wait<dynamic>([
      // Maintenance check [0]
      () async {
        try {
          return await FirebaseFirestore.instance
              .collection('app_config')
              .doc('maintenance_mode')
              .get();
        } catch (_) {
          return null;
        }
      }(),
      // Terms check [1]
      SharedPreferences.getInstance(),
      // Announcement check [2]
      () async {
        try {
          return await FirebaseFirestore.instance
              .collection('announcements')
              .where('target_type', isEqualTo: 'all')
              .orderBy('created_at', descending: true)
              .limit(1)
              .get();
        } catch (_) {
          return null;
        }
      }(),
      // Security check [3]
      SecurityService.verifyAppIntegrity(context),
      // Ad status check [4]
      MockData().syncAdStatus(),
      // App Lock check [5]
      BiometricAuthService.instance.isAppLockEnabled(),
      // User Registration & Category check [6]
      RegistrationRouteHelper.checkUserRegistrationDetails(user ?? FirebaseAuth.instance.currentUser),
    ]);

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
            .get();
        if (agentDoc.exists && agentDoc.data() != null) {
          agentProfile = agentDoc.data();
        }
      } catch (e) {
        debugPrint('[AuthWrapper] Firestore agent check notice: $e');
      }

      // Check Firestore user record for isAdmin / role / profile data
      Map<String, dynamic>? firestoreUserData;
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(effectiveUid)
            .get()
            .timeout(const Duration(seconds: 4));
        if (doc.exists && doc.data() != null) {
          firestoreUserData = doc.data();
        }
      } catch (e) {
        debugPrint('[AuthWrapper] Firestore users check fallback to cache/notice: $e');
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(effectiveUid)
              .get(const GetOptions(source: Source.cache));
          if (doc.exists && doc.data() != null) {
            firestoreUserData = doc.data();
          }
        } catch (_) {}
      }

      try {
        final profDoc = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(effectiveUid)
            .get()
            .timeout(const Duration(seconds: 4));
        if (profDoc.exists && profDoc.data() != null) {
          profile = profDoc.data();
        }
      } catch (e) {
        debugPrint('[AuthWrapper] Firestore kurichiyar_profiles check fallback to cache/notice: $e');
        try {
          final profDoc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(effectiveUid)
              .get(const GetOptions(source: Source.cache));
          if (profDoc.exists && profDoc.data() != null) {
            profile = profDoc.data();
          }
        } catch (_) {}
      }

      if (profile != null && firestoreUserData != null) {
        profile = {...firestoreUserData, ...profile};
      } else {
        profile ??= firestoreUserData;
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
    await FirebaseAuth.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  String? _lastUserId;
  Future<Map<String, dynamic>>? _authDataFuture;

  @override
  Widget build(BuildContext context) {
    if (KurichiyarMatrimonyApp.isTesting) {
      return widget.child ?? const SizedBox.shrink();
    }
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const MatrimonyLoadingScreen(
            statusText: 'ആപ്പ് സജ്ജീകരിക്കുന്നു...',
            hasScaffold: true,
          );
        }

        final user = authSnapshot.data ?? FirebaseAuth.instance.currentUser;
        if (_authDataFuture == null || _lastUserId != user?.uid) {
          _lastUserId = user?.uid;
          _authDataFuture = _fetchAuthData(user);
        }

        return FutureBuilder<Map<String, dynamic>>(
          future: _authDataFuture,
          builder: (context, dataSnapshot) {
            if (dataSnapshot.connectionState == ConnectionState.waiting) {
              return const MatrimonyLoadingScreen(
                statusText: 'പ്രൊഫൈലുകൾ ശേഖരിക്കുന്നു...',
                hasScaffold: true,
              );
            }

            if (dataSnapshot.hasError) {
              if (dataSnapshot.error is TimeoutException) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Connection timeout. Please check your network.'), backgroundColor: Colors.red),
                  );
                });
                _routeOnce('/guest');
              } else {
                _handleUnauthenticated();
              }
              return const Scaffold(body: Center(child: CircularProgressIndicator(color: Colors.red)));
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

            // 5. Agent Profile Routing (Bypasses pending approval screen)
            if (agentProfile != null || regResult?.category == RegisteredCategory.agent) {
              final agentStatus = (agentProfile?['approval_status'] ?? agentProfile?['status'] ?? regResult?.status ?? 'approved').toString().toLowerCase().trim();
              if (agentStatus == 'rejected') {
                return const AccountRejectedScreen();
              }
              return const AgentDashboardShell();
            }

            // 5b. Kinship / Family Tree Only User Routing (Strict Wall & Bypasses pending approval)
            // Kinship-only users MUST NEVER enter DashboardShell or Matrimony feed!
            if (isKinshipOnly || regResult?.category == RegisteredCategory.familyTree) {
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
                (profile['isApproved'] == true ||
                    profile['isApproved']?.toString().toLowerCase() == 'true' ||
                    profile['isApproved'] == 1 ||
                    profile['is_approved'] == true ||
                    profile['is_approved']?.toString().toLowerCase() == 'true' ||
                    profile['is_approved'] == 1 ||
                    profile['admin_approved'] == true ||
                    profile['approved'] == true ||
                    profile['verified'] == true ||
                    rawApproval == 'APPROVED' ||
                    rawApproval == 'VERIFIED' ||
                    rawApproval == 'LIVE');

            final bool isApprovedLocally = (data['isApprovedLocally'] as bool?) ?? false;

            final bool userIsApproved = regResult?.isApproved == true || isApprovedInProfile || isApprovedLocally;

            // 6. Explicit Verification Status Routing
            if (verificationStatus == 'rejected' || rawApproval == 'REJECTED') {
              return const AccountRejectedScreen();
            }

            // Only block and route to pending screen if the user is truly NOT approved
            if (!userIsApproved && profile == null && (verificationStatus == 'pending' || regResult?.isPending == true)) {
              return const VerificationPendingScreen();
            }

            // 7. Profile-based check if available
            if (profile != null) {
              if (profile['is_banned'] == true) {
                return const BannedScreen();
              }

              if (rawApproval == 'REJECTED') {
                return const AccountRejectedScreen();
              }

              final role = (profile['role'] ?? '').toString().toLowerCase().trim();
              if (role == 'family_tree' ||
                  role == 'kinship' ||
                  profile['registration_type'] == 'family_tree' ||
                  profile['is_kinship_only'] == true) {
                return const RealtimeFamilyTreeScreen();
              }

              final bool hasClan = profile['father_clan_id'] != null ||
                  profile['fatherClanId'] != null ||
                  profile['father_tharavadu'] != null ||
                  profile['fatherTharavadu'] != null ||
                  profile['father_clan'] != null ||
                  profile['fatherClan'] != null ||
                  profile['father_tharavadu_name'] != null ||
                  profile['mother_clan_id'] != null ||
                  profile['motherClanId'] != null ||
                  profile['mother_tharavadu'] != null ||
                  profile['motherTharavadu'] != null ||
                  profile['mother_clan'] != null ||
                  profile['motherClan'] != null ||
                  profile['mother_tharavadu_name'] != null ||
                  profile['tharavadu'] != null ||
                  profile['primary_tharavadu'] != null ||
                  profile['primaryTharavadu'] != null ||
                  profile['panthi_tharavadu'] != null ||
                  profile['bandhu_tharavadu'] != null;

              final bool hasHeight = profile['height_cm'] != null ||
                  profile['heightCm'] != null ||
                  profile['height'] != null;

              final bool isExplicitlyIncomplete = profile['status'] == 'incomplete' ||
                  profile['account_status'] == 'incomplete';

              final bool isSubmitted = profile['is_submitted'] == true ||
                  profile['has_submitted'] == true ||
                  profile['is_profile_completed'] == true ||
                  profile['registration_submitted'] == true ||
                  verificationStatus == 'pending' ||
                  rawApproval == 'PENDING';

              final bool isIncomplete = isExplicitlyIncomplete || (!hasClan && !hasHeight && !isSubmitted);

              if (isIncomplete && !userIsApproved && !isSubmitted) {
                return ProfileCompletionScreen(initialData: profile);
              }

              // CRITICAL SECURITY RULE: Strict Admin Approval Enforcement
              if (!userIsApproved && !isApprovedInProfile) {
                debugPrint('[AuthWrapper] Strict Admin Approval Check: Profile not approved yet ($rawApproval). Blocking access to main app and routing to VerificationPendingScreen.');
                return const VerificationPendingScreen();
              }

              try {
                final userProfile = UserProfile.fromMap(profile);
                MockData().registerUser(userProfile);
              } catch (_) {}

              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            // 8. Approved Verification Status without full local profile
            if (verificationStatus == 'approved' || userIsApproved) {
              if (isKinshipOnly || regResult?.category == RegisteredCategory.familyTree) {
                return const RealtimeFamilyTreeScreen();
              }
              if (regResult?.category == RegisteredCategory.agent) {
                return const AgentDashboardShell();
              }
              if (widget.child != null) return widget.child!;
              return const DashboardShell();
            }

            // If matrimonial profile has a pending verification status, block them from main app
            if (!userIsApproved &&
                (verificationStatus == 'pending' || regResult?.isPending == true) &&
                !isKinshipOnly &&
                regResult?.category != RegisteredCategory.familyTree &&
                regResult?.category != RegisteredCategory.agent) {
              return const VerificationPendingScreen();
            }

            // 9. State 1: When an authenticated user has not submitted their profile details or is not registered,
            // always route them directly to the Registration Screen. Do not allow them onto the guest home screen.
            final effectiveUid = data['effectiveUid'] as String?;
            if (effectiveUid != null && effectiveUid.isNotEmpty) {
              return const RegistrationTypeSelectionScreen(isMandatory: true);
            }

            // 10. Truly unauthenticated Guest fallback
            return GuestScreen();
          },
        );
      },
    );
  }
}

