import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'email_registration_lookup.dart';
import 'feature_toggle_service.dart';
import 'local_cache_service.dart';
import 'profile_email_lookup_helper.dart';
import '../config/admin_config.dart';
import '../utils/mock_data.dart';
import '../../features/registration/registration_type_selection_screen.dart';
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

  const UserRegistrationResult({
    required this.isRegistered,
    required this.category,
    required this.status,
    this.data,
    this.effectiveUid,
  });

  bool get isApproved =>
      status == 'approved' || status == 'live' || status == 'verified';
  bool get isPending =>
      status == 'pending' ||
      status == 'adminreview' ||
      status == 'agentreview';
  bool get isRejected => status == 'rejected';
  bool get isDeleted => status == 'deleted' || data?['is_deleted'] == true || data?['isDeleted'] == true;
  bool get isUnregistered => !isRegistered || status == 'unregistered' || isDeleted;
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
      await prefs.remove('pending_user_id');
      await prefs.remove('pending_user_email');
      await prefs.remove('pending_user_phone');
    } catch (_) {}
    try {
      await LocalCacheService.instance.clearAllProfileCaches();
    } catch (_) {}
  }

  /// Persists session data locally to survive Web reloads
  static Future<void> persistWebSession({
    required String uid,
    String? email,
    String? status,
    bool isSubmitted = true,
    RegisteredCategory? category,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_user_id', uid);
      await prefs.setString('pending_user_id', uid);
      if (email != null && email.isNotEmpty) {
        await prefs.setString('auth_user_email', email);
        await prefs.setString('pending_user_email', email);
      }
      if (status != null && status.isNotEmpty) {
        await prefs.setString('approval_status', status.toLowerCase());
      }
      if (category != null) {
        await prefs.setString('registered_category', category.name);
      }
      await prefs.setBool('registration_submitted', isSubmitted);
      debugPrint('[RegistrationRouteHelper] Persisted session for uid: $uid, status: $status, category: ${category?.name}');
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
      final cachedUid = prefs.getString('pending_user_id') ??
          prefs.getString('auth_user_id') ??
          prefs.getString('user_id');
      final uid = user?.uid ?? cachedUid;
      final rawEmail = user?.email ??
          prefs.getString('auth_user_email') ??
          prefs.getString('pending_user_email');
      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(rawEmail);
      final email = cleanEmail.isNotEmpty ? cleanEmail : null;
      final phone = user?.phoneNumber ?? prefs.getString('pending_user_phone');

      if ((uid == null || uid.isEmpty) &&
          (email == null || email.isEmpty) &&
          (phone == null || phone.isEmpty)) {
        return const UserRegistrationResult(
          isRegistered: false,
          category: RegisteredCategory.none,
          status: 'unregistered',
        );
      }

      // Fast path for approved users: avoid network delays or re-verification loops
      final bool isApprovedLocally =
          (prefs.getString('approval_status')?.toLowerCase() == 'approved') ||
          (prefs.getBool('is_approved') == true) ||
          (prefs.getBool('isApproved') == true);

      if (isApprovedLocally) {
        final cachedCategoryStr = prefs.getString('registered_category');
        RegisteredCategory fallbackCategory = RegisteredCategory.matrimonial;
        if (cachedCategoryStr == 'familyTree' || (prefs.getBool('ft_is_registered') ?? false)) {
          fallbackCategory = RegisteredCategory.familyTree;
        } else if (cachedCategoryStr == 'agent') {
          fallbackCategory = RegisteredCategory.agent;
        } else if (cachedCategoryStr == 'admin') {
          fallbackCategory = RegisteredCategory.admin;
        }
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'approved',
          effectiveUid: uid,
        );
      }

      // 1. Check Super Admin / Admin
      final bool isSuperAdmin = AdminConfig.isSuperAdmin(
        phone: phone,
        email: email,
      ) || email?.toLowerCase() == 'kuricha8@gmail.com';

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
        if (uid != null && uid.isNotEmpty) {
          try {
            final adminDoc = await FirebaseFirestore.instance
                .collection('admin_users')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (adminDoc.exists) {
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.admin,
                status: 'approved',
                data: adminDoc.data(),
                effectiveUid: uid,
              );
            }
          } catch (_) {}
        }

        // 2. Check 'agents' collection
        if (uid != null && uid.isNotEmpty) {
          try {
            final agentDoc = await FirebaseFirestore.instance
                .collection('agents')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (agentDoc.exists && agentDoc.data() != null) {
              final data = agentDoc.data()!;
              final raw = (data['approval_status'] ?? data['status'] ?? 'PENDING')
                  .toString()
                  .toLowerCase()
                  .trim();
              final status = raw == 'approved' ? 'approved' : (raw == 'rejected' ? 'rejected' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.agent,
                status: status,
                data: data,
                effectiveUid: uid,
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
              final raw = (data['approval_status'] ?? data['status'] ?? 'PENDING')
                  .toString()
                  .toLowerCase()
                  .trim();
              final status = raw == 'approved' ? 'approved' : (raw == 'rejected' ? 'rejected' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.agent,
                status: status,
                data: data,
                effectiveUid: snap.docs.first.id,
              );
            }
          } catch (_) {}
        }

        // 3. Server-authoritative UID + normalized email lookup (kurichiyar_profiles, users, profiles)
        final outcome = await EmailRegistrationLookup.resolveMatrimonial(
          db: FirebaseFirestore.instance,
          prefs: prefs,
          uid: uid,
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
                final raw = (data['approval_status'] ?? 'verified').toString().toLowerCase().trim();
                final status = (raw == 'rejected')
                    ? 'rejected'
                    : ((raw == 'verified' || raw == 'approved') ? 'approved' : 'pending');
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
                final raw = (data['approval_status'] ?? 'verified').toString().toLowerCase().trim();
                final status = (raw == 'rejected')
                    ? 'rejected'
                    : ((raw == 'verified' || raw == 'approved') ? 'approved' : 'pending');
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

      // Check local cache flag as fallback first before declaring unregistered
      final localSubmitted = prefs.getBool('registration_submitted') ?? false;
      final cachedStatus = prefs.getString('approval_status')?.toLowerCase();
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

      if (cachedStatus == 'approved' || (isFtRegistered && cachedStatus == null)) {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'approved',
          effectiveUid: uid,
        );
      }

      if (cachedStatus == 'rejected') {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'rejected',
          effectiveUid: uid,
        );
      }

      if (localSubmitted || cachedStatus == 'pending') {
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

      if (cachedStatus == 'approved' || (isFtRegistered && cachedStatus == null)) {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'approved',
        );
      }
      if (cachedStatus == 'rejected') {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'rejected',
        );
      }
      if (localSubmitted || cachedStatus == 'pending') {
        return UserRegistrationResult(
          isRegistered: true,
          category: fallbackCategory,
          status: 'pending',
        );
      }
    } catch (e) {
      debugPrint('[RegistrationRouteHelper] Error in checkUserRegistrationDetails: $e');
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
    if (result.isDeleted || result.isUnregistered || result.status == 'deleted' || result.status == 'unregistered') {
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
      final status = await getUserVerificationStatus().timeout(
        const Duration(milliseconds: 1000),
        onTimeout: () => 'unregistered',
      );
      if (!context.mounted) return;

      if (status == 'pending' || status == 'rejected') {
        Navigator.pushNamed(context, '/verification_pending');
        return;
      }
      if (status == 'approved') {
        Navigator.pushNamed(context, '/home');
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
