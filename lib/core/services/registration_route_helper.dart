import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'email_registration_lookup.dart';
import 'feature_toggle_service.dart';
import 'local_cache_service.dart';
import 'network_error_classifier.dart';
import 'profile_email_lookup_helper.dart';
import 'session_identity_guard.dart';
import '../backend/canonical_identity.dart';
import '../config/admin_config.dart';
import '../../features/registration/registration_wizard.dart';

enum RegisteredCategory {
  none,
  matrimonial,
  agent,
  familyTree,
  admin,
}

class UserRegistrationResult {
  final bool isRegistered;
  final RegisteredCategory category;
  final String status; // 'approved', 'pending', 'rejected', or 'unregistered'
  final Map<String, dynamic>? data;
  final String? effectiveUid;
  final bool serverVerifiedApproval;

  const UserRegistrationResult({
    required this.isRegistered,
    required this.category,
    required this.status,
    this.data,
    this.effectiveUid,
    this.serverVerifiedApproval = false,
  });

  bool get isApproved =>
      status == 'approved' || status == 'live' || status == 'verified';
  bool get isPending =>
      status == 'pending' || status == 'adminreview' || status == 'agentreview';
  bool get isRejected => status == 'rejected';
  bool get isDeleted =>
      status == 'deleted' ||
      data?['is_deleted'] == true ||
      data?['isDeleted'] == true;
  bool get isUnregistered =>
      !isRegistered || status == 'unregistered' || isDeleted;
  bool get isKinshipOnly =>
      category == RegisteredCategory.familyTree ||
      data?['is_kinship_only'] == true ||
      data?['registration_type'] == 'family_tree' ||
      data?['role'] == 'family_tree';
  bool get isMatrimonial => category == RegisteredCategory.matrimonial;
  bool get isAgent => category == RegisteredCategory.agent;
  bool get isAdmin => category == RegisteredCategory.admin;
}

/// Centralized Helper to handle smart routing, strict registration enforcement,
/// and verification status across all three registration types:
/// 1. Matrimonial Registration (kurichiyar_profiles)
/// 2. Agent Registration (agents)
/// 3. Agent Family Registration (ft_members)
class RegistrationRouteHelper {
  /// Clears stale local cache / preferences when a profile is deleted or logged out
  static Future<void> clearStaleSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const sessionKeys = [
        'pending_user_id',
        'pending_user_email',
        'pending_user_phone',
        'auth_user_id',
        'auth_user_email',
        'firebase_auth_uid',
        'user_id',
        'uid',
        'approval_status',
        'is_approved',
        'isApproved',
        'is_registered',
        'is_pending',
        'is_verified',
        'registration_submitted',
        'registered_category',
        'approved_owner_uid',
        'approved_owner_email',
      ];
      for (final key in sessionKeys) {
        await prefs.remove(key);
      }
      final lockedKeys = prefs
          .getKeys()
          .where((k) => k.startsWith('locked_profile_json_'))
          .toList();
      for (final k in lockedKeys) {
        await prefs.remove(k);
      }
    } catch (_) {}
    try {
      await LocalCacheService.instance.clearAllProfileCaches();
    } catch (_) {}
  }

  /// Persists session data locally with canonical email-UID scoping
  static Future<void> persistWebSession({
    required String uid,
    String? email,
    String? authUid,
    String? status,
    bool isSubmitted = true,
    RegisteredCategory? category,
    bool? consentAccepted,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final normalizedStatus = (status ?? '').toLowerCase().trim();
      final cleanEmail = SessionIdentityGuard.cleanEmail(email);
      final canonicalUid = CanonicalIdentity.resolveEmailUid(
        email: cleanEmail,
        fallbackUid: uid,
      );
      final rawAuthUid = (authUid ??
              (Firebase.apps.isNotEmpty
                  ? FirebaseAuth.instance.currentUser?.uid
                  : null) ??
              (!CanonicalIdentity.isRealEmail(uid) ? uid : ''))
          .trim();
      if (canonicalUid.isNotEmpty) {
        await prefs.setString('auth_user_id', canonicalUid);
        await prefs.setString('pending_user_id', canonicalUid);
      }
      if (rawAuthUid.isNotEmpty &&
          rawAuthUid != canonicalUid &&
          !CanonicalIdentity.isRealEmail(rawAuthUid)) {
        await prefs.setString('firebase_auth_uid', rawAuthUid);
      }
      if (cleanEmail.isNotEmpty) {
        await prefs.setString('auth_user_email', cleanEmail);
        await prefs.setString('pending_user_email', cleanEmail);
      }
      if (category != null) {
        await prefs.setString('registered_category', category.name);
      }
      if (normalizedStatus == 'approved') {
        final effectiveConsent = consentAccepted ??
            SessionIdentityGuard.hasLocalWaitingConsentForUser(
              prefs,
              uid: canonicalUid,
              email: cleanEmail,
            );
        await SessionIdentityGuard.recordApprovedOwner(
          prefs,
          uid: canonicalUid,
          email: cleanEmail,
          consentAccepted: effectiveConsent,
        );
      } else {
        await prefs.remove('approved_owner_uid');
        await prefs.remove('approved_owner_email');
        await prefs.setBool('is_approved', false);
        await prefs.setBool('isApproved', false);
        await prefs.setBool('is_registered', false);
        if (normalizedStatus.isNotEmpty) {
          await prefs.setString('approval_status', normalizedStatus);
        }
        await prefs.setBool('registration_submitted', isSubmitted);
        await prefs.setBool(
            'is_pending', normalizedStatus == 'pending' || isSubmitted);
      }
      debugPrint(
          '[RegistrationRouteHelper] Persisted session for uid: $canonicalUid, status: $status, category: ${category?.name}');
    } catch (e) {
      debugPrint('[RegistrationRouteHelper] Error persisting web session: $e');
    }
  }

  /// Exhaustively inspects Firestore across all registration collections:
  /// - Admin users (admin_users / AdminConfig)
  /// - Matrimonial profiles (kurichiyar_profiles)
  /// - Agents (agents)
  /// - Family tree members (ft_members)
  /// - General users (users)
  ///
  /// Returns a detailed [UserRegistrationResult] indicating whether the user
  /// has actually completed their registration or is a brand-new user.
  static Future<UserRegistrationResult> checkUserRegistrationDetails([
    User? userOverride,
  ]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      User? user = userOverride;
      if (user == null && Firebase.apps.isNotEmpty) {
        try {
          user = FirebaseAuth.instance.currentUser;
        } catch (_) {}
      }
      final canUseCached = user == null ||
          SessionIdentityGuard.matchesCachedOwner(
            prefs,
            uid: user.uid,
            email: user.email,
          );
      final cachedUid = canUseCached
          ? (prefs.getString('pending_user_id') ??
              prefs.getString('auth_user_id') ??
              prefs.getString('user_id'))
          : null;
      final authUid = user?.uid ??
          (canUseCached ? prefs.getString('firebase_auth_uid') : null);
      final rawEmail = user?.email ??
          (canUseCached
              ? (prefs.getString('auth_user_email') ??
                  prefs.getString('pending_user_email'))
              : null);
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
      final email = cleanEmail.isNotEmpty ? cleanEmail : null;
      final canonicalUid = CanonicalIdentity.resolveEmailUid(
        email: email,
        fallbackUid: cachedUid ?? authUid,
      );
      final uid =
          canonicalUid.isNotEmpty ? canonicalUid : (authUid ?? cachedUid);
      final lookupUid = (authUid != null && authUid.isNotEmpty) ? authUid : uid;
      final phone = user?.phoneNumber ??
          (canUseCached ? prefs.getString('pending_user_phone') : null);

      if ((uid == null || uid.isEmpty) &&
          (email == null || email.isEmpty) &&
          (phone == null || phone.isEmpty)) {
        return const UserRegistrationResult(
          isRegistered: false,
          category: RegisteredCategory.none,
          status: 'unregistered',
        );
      }

      // 1. Check Super Admin strictly from verified FirebaseAuth phone/email
      final verifiedAuthEmail =
          ProfileEmailLookupHelper.normalizeEmail(user?.email);
      final bool isSuperAdmin = AdminConfig.isSuperAdmin(
            phone: user?.phoneNumber,
            email: verifiedAuthEmail.isNotEmpty ? verifiedAuthEmail : null,
          ) ||
          verifiedAuthEmail == 'kurichar8@gmail.com';

      if (isSuperAdmin) {
        return UserRegistrationResult(
          isRegistered: true,
          category: RegisteredCategory.admin,
          status: 'approved',
          effectiveUid: uid,
        );
      }

      bool serverChecked = false;
      if (Firebase.apps.isNotEmpty) {
        // Check 'admin_users'
        final lookupIds = <String>{
          if (uid != null && uid.isNotEmpty) uid,
          if (lookupUid != null && lookupUid.isNotEmpty) lookupUid,
        };
        for (final targetId in lookupIds) {
          try {
            final adminDoc = await FirebaseFirestore.instance
                .collection('admin_users')
                .doc(targetId)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (adminDoc.exists) {
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.admin,
                status: 'approved',
                data: adminDoc.data(),
                effectiveUid: uid ?? targetId,
              );
            }
          } catch (_) {}
        }

        // 2. Check 'agents' collection
        for (final targetId in lookupIds) {
          try {
            final agentDoc = await FirebaseFirestore.instance
                .collection('agents')
                .doc(targetId)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (agentDoc.exists && agentDoc.data() != null) {
              final data = agentDoc.data()!;
              final raw =
                  (data['approval_status'] ?? data['status'] ?? 'PENDING')
                      .toString()
                      .toLowerCase()
                      .trim();
              final explicitFlag =
                  data['is_approved'] == true || data['isApproved'] == true;
              final status = (raw == 'approved' && explicitFlag)
                  ? 'approved'
                  : (raw == 'rejected' ? 'rejected' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.agent,
                status: status,
                data: data,
                effectiveUid: CanonicalIdentity.resolveEmailUid(
                  email: email,
                  fallbackUid: uid ?? targetId,
                  rawData: data,
                ),
              );
            }
          } catch (_) {}
        }

        // Query 'agents' by normalized email fallback
        if (email != null && email.isNotEmpty) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection('agents')
                .where('email', isEqualTo: email)
                .limit(1)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (snap.docs.isNotEmpty) {
              final data = snap.docs.first.data();
              final raw =
                  (data['approval_status'] ?? data['status'] ?? 'PENDING')
                      .toString()
                      .toLowerCase()
                      .trim();
              final explicitFlag =
                  data['is_approved'] == true || data['isApproved'] == true;
              final status = (raw == 'approved' && explicitFlag)
                  ? 'approved'
                  : (raw == 'rejected' ? 'rejected' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.agent,
                status: status,
                data: data,
                effectiveUid: CanonicalIdentity.resolveEmailUid(
                  email: email,
                  fallbackUid: snap.docs.first.id,
                  rawData: data,
                ),
              );
            }
          } catch (_) {}
        }

        // 3. Server-authoritative UID + normalized email lookup (kurichiyar_profiles, users, profiles)
        final outcome = await EmailRegistrationLookup.resolveMatrimonial(
          db: FirebaseFirestore.instance,
          prefs: prefs,
          uid: lookupUid,
          rawEmail: email,
        );
        serverChecked = serverChecked || outcome.serverChecked;
        if (outcome.result != null) {
          return outcome.result!;
        }

        // 4. Check 'ft_members' collection (Agent Family / Family Tree) - Skipped if disabled
        if (FeatureToggleService.instance.isFamilyTreeEnabled) {
          if (uid != null && uid.isNotEmpty) {
            try {
              final ftDoc = await FirebaseFirestore.instance
                  .collection('ft_members')
                  .doc(uid)
                  .get(const GetOptions(source: Source.serverAndCache))
                  .timeout(const Duration(seconds: 2));
              if (ftDoc.exists && ftDoc.data() != null) {
                final data = ftDoc.data()!;
                final raw = (data['approval_status'] ?? 'pending')
                    .toString()
                    .toLowerCase()
                    .trim();
                final approvedFt = raw == 'approved' &&
                    (data['is_approved'] == true || data['isApproved'] == true);
                final status = (raw == 'rejected')
                    ? 'rejected'
                    : (approvedFt ? 'approved' : 'pending');
                return UserRegistrationResult(
                  isRegistered: true,
                  category: RegisteredCategory.familyTree,
                  status: status,
                  data: data,
                  effectiveUid: uid,
                );
              }
            } catch (_) {}
          }

          if (email != null && email.isNotEmpty) {
            try {
              final snap = await FirebaseFirestore.instance
                  .collection('ft_members')
                  .where('email', isEqualTo: email)
                  .limit(1)
                  .get(const GetOptions(source: Source.serverAndCache))
                  .timeout(const Duration(seconds: 2));
              if (snap.docs.isNotEmpty) {
                final data = snap.docs.first.data();
                final raw = (data['approval_status'] ?? 'pending')
                    .toString()
                    .toLowerCase()
                    .trim();
                final approvedFt = raw == 'approved' &&
                    (data['is_approved'] == true || data['isApproved'] == true);
                final status = (raw == 'rejected')
                    ? 'rejected'
                    : (approvedFt ? 'approved' : 'pending');
                return UserRegistrationResult(
                  isRegistered: true,
                  category: RegisteredCategory.familyTree,
                  status: status,
                  data: data,
                  effectiveUid: snap.docs.first.id,
                );
              }
            } catch (_) {}
          }
        }
      }

      if (!canUseCached) {
        if (Firebase.apps.isNotEmpty && !serverChecked && !user.isAnonymous) {
          return UserRegistrationResult(
            isRegistered: true,
            category: RegisteredCategory.matrimonial,
            status: 'pending',
            effectiveUid: uid,
          );
        }
        return const UserRegistrationResult(
          isRegistered: false,
          category: RegisteredCategory.none,
          status: 'unregistered',
        );
      }

      // Offline fallback ONLY when Firestore lookup did not succeed for the matching owner
      final localSubmitted = prefs.getBool('registration_submitted') ?? false;
      final cachedStatus =
          prefs.getString('approval_status')?.toLowerCase().trim() ?? '';
      final cachedCategoryStr = prefs.getString('registered_category');
      final isFtRegistered = prefs.getBool('ft_is_registered') ?? false;

      RegisteredCategory fallbackCategory = RegisteredCategory.matrimonial;
      if (FeatureToggleService.instance.isFamilyTreeEnabled &&
          (cachedCategoryStr == 'familyTree' || isFtRegistered)) {
        fallbackCategory = RegisteredCategory.familyTree;
      } else if (cachedCategoryStr == 'agent') {
        fallbackCategory = RegisteredCategory.agent;
      } else if (cachedCategoryStr == 'admin') {
        fallbackCategory = RegisteredCategory.admin;
      }

      if (cachedStatus == 'rejected') {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'rejected',
          effectiveUid: uid,
        );
      }

      // Explicit owner-scoped approval supersedes stale submission flags left
      // behind by older registration sessions.
      if (SessionIdentityGuard.isLocalApprovalValidForUser(
        prefs,
        uid: uid,
        email: email,
        requireWaitingConsent: true,
      )) {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'approved',
          effectiveUid: uid,
        );
      }

      if (localSubmitted ||
          cachedStatus == 'pending' ||
          (prefs.getBool('is_pending') ?? false)) {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'pending',
          effectiveUid: uid,
        );
      }

      if (Firebase.apps.isNotEmpty && serverChecked) {
        await clearStaleSession();
        return const UserRegistrationResult(
          isRegistered: false,
          category: RegisteredCategory.none,
          status: 'unregistered',
        );
      }

      if (fallbackCategory == RegisteredCategory.familyTree &&
              FeatureToggleService.instance.isFamilyTreeEnabled &&
              isFtRegistered &&
              cachedStatus == 'approved') {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'approved',
          effectiveUid: uid,
        );
      }

      if (Firebase.apps.isNotEmpty &&
          !serverChecked &&
          ((user != null && !user.isAnonymous) ||
              (prefs.getBool('is_registered') ?? false) ||
              NetworkErrorClassifier.hasAnyCachedSession(prefs))) {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'pending',
          effectiveUid: uid,
        );
      }
    } catch (e) {
      debugPrint(
          '[RegistrationRouteHelper] Error in checkUserRegistrationDetails: $e');
      try {
        final prefs = await SharedPreferences.getInstance();
        final fbUser = userOverride ??
            (Firebase.apps.isNotEmpty
                ? FirebaseAuth.instance.currentUser
                : null);
        final resolvedUid = NetworkErrorClassifier.resolveCachedOwnerUid(
          prefs,
          fbUser: fbUser,
        );
        final resolvedEmail = ProfileEmailLookupHelper.normalizeEmail(
          fbUser?.email ??
              prefs.getString('pending_user_email') ??
              prefs.getString('auth_user_email'),
        );
        if (SessionIdentityGuard.isLocalApprovalValidForUser(
          prefs,
          uid: resolvedUid,
          email: resolvedEmail,
          requireWaitingConsent: true,
        )) {
          return UserRegistrationResult(
            isRegistered: true,
            category: RegisteredCategory.matrimonial,
            status: 'approved',
            effectiveUid: resolvedUid.isNotEmpty ? resolvedUid : fbUser?.uid,
          );
        }
        if ((fbUser != null && !fbUser.isAnonymous) ||
            NetworkErrorClassifier.hasAnyCachedSession(prefs)) {
          return UserRegistrationResult(
            isRegistered: true,
            category: RegisteredCategory.matrimonial,
            status: 'pending',
            effectiveUid: resolvedUid.isNotEmpty ? resolvedUid : fbUser?.uid,
          );
        }
      } catch (_) {}
    }

    return const UserRegistrationResult(
      isRegistered: false,
      category: RegisteredCategory.none,
      status: 'unregistered',
    );
  }

  /// Determines the user's verification status:
  /// Returns: 'pending', 'approved', 'rejected', or 'unregistered'
  static Future<String> getUserVerificationStatus() async {
    final result = await checkUserRegistrationDetails();
    return result.status;
  }

  /// Checks if the current user has an active, non-deleted registration application
  static Future<bool> isUserRegisteredOrPending() async {
    final result = await checkUserRegistrationDetails();
    if (result.isDeleted ||
        result.isUnregistered ||
        result.status == 'deleted' ||
        result.status == 'unregistered') {
      await clearStaleSession();
      return false;
    }
    return result.isRegistered &&
        (result.status == 'pending' ||
            result.status == 'approved' ||
            result.status == 'rejected');
  }

  /// Opens the Matrimony Registration Page directly for unregistered users,
  /// avoiding any Family Tree "Coming Soon", network loading stalls, or wrong intermediate screens.
  static Future<void> openMatrimonyRegistration(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    // Instant Fast Path: Unregistered guests navigate immediately without network waiting
    if (user == null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RegistrationWizard()),
      );
      return;
    }

    try {
      final reg = await checkUserRegistrationDetails().timeout(
        const Duration(milliseconds: 1800),
        onTimeout: () => const UserRegistrationResult(
          isRegistered: false,
          category: RegisteredCategory.none,
          status: 'unregistered',
        ),
      );
      if (!context.mounted) return;

      if (reg.isPending || reg.isRejected) {
        Navigator.pushNamed(context, '/waiting');
        return;
      }
      if (reg.isApproved) {
        final doubleOk = reg.data != null &&
            CanonicalIdentity.hasWaitingConsentAccepted(reg.data!) &&
            await CanonicalIdentity.isDoubleApproved(
              db: FirebaseFirestore.instance,
              emailUid: reg.effectiveUid ?? (user.email ?? user.uid),
              primaryData: reg.data!,
              requireWaitingConsent: true,
            );
        if (!context.mounted) return;
        Navigator.pushNamed(context, doubleOk ? '/home' : '/waiting');
        return;
      }
    } catch (_) {}

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegistrationWizard()),
    );
  }

  static Future<void> handleRegisterNavigation(BuildContext context) async {
    await openMatrimonyRegistration(context);
  }
}
