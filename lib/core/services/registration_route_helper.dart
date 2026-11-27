import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/admin_config.dart';
import '../../features/registration/registration_type_selection_screen.dart';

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
  bool get isUnregistered => !isRegistered || status == 'unregistered';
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
      final email = user?.email ?? prefs.getString('auth_user_email');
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

      if (Firebase.apps.isNotEmpty) {
        // Check 'admin_users'
        if (uid != null && uid.isNotEmpty) {
          try {
            final adminDoc = await FirebaseFirestore.instance
                .collection('admin_users')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache));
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
                .get(const GetOptions(source: Source.serverAndCache));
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

        // Query 'agents' by email fallback
        if (email != null && email.isNotEmpty) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection('agents')
                .where('email', isEqualTo: email)
                .limit(1)
                .get();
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

        // 3. Check 'kurichiyar_profiles' collection (Matrimonial)
        if (uid != null && uid.isNotEmpty) {
          try {
            final profDoc = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache));
            if (profDoc.exists && profDoc.data() != null) {
              final data = profDoc.data()!;
              final raw = (data['approval_status'] ??
                      data['approvalStatus'] ??
                      data['status'] ??
                      data['registration_status'] ??
                      data['account_status'] ??
                      'pending')
                  .toString()
                  .toLowerCase()
                  .trim();
              final bool isApprovedBool = data['isApproved'] == true ||
                  data['isApproved']?.toString().toLowerCase() == 'true' ||
                  data['isApproved'] == 1 ||
                  data['is_approved'] == true ||
                  data['is_approved']?.toString().toLowerCase() == 'true' ||
                  data['is_approved'] == 1 ||
                  data['admin_approved'] == true ||
                  data['approved'] == true ||
                  data['verified'] == true;
              final bool isApprovedString = raw == 'approved' ||
                  raw == 'live' ||
                  raw == 'active' ||
                  raw == 'verified';

              bool isApproved = isApprovedBool || isApprovedString;

              // Fallback: If kurichiyar_profiles still says pending, check users collection or local prefs
              if (!isApproved) {
                try {
                  final userDoc = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .get();
                  if (userDoc.exists && userDoc.data() != null) {
                    final uData = userDoc.data()!;
                    final uRaw = (uData['approval_status'] ??
                            uData['status'] ??
                            uData['registration_status'] ??
                            uData['account_status'] ??
                            '')
                        .toString()
                        .toLowerCase()
                        .trim();
                    if (uData['is_approved'] == true ||
                        uData['isApproved'] == true ||
                        uData['admin_approved'] == true ||
                        uData['approved'] == true ||
                        uData['verified'] == true ||
                        uRaw == 'approved' ||
                        uRaw == 'verified' ||
                        uRaw == 'live' ||
                        uRaw == 'active') {
                      isApproved = true;
                    }
                  }
                } catch (_) {}
              }

              if (!isApproved) {
                if (prefs.getString('approval_status')?.toLowerCase() == 'approved' ||
                    prefs.getBool('is_approved') == true ||
                    prefs.getBool('isApproved') == true) {
                  isApproved = true;
                }
              }

              final status = (raw == 'rejected' || data['is_rejected'] == true)
                  ? 'rejected'
                  : (isApproved ? 'approved' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.matrimonial,
                status: status,
                data: data,
                effectiveUid: uid,
              );
            }
          } catch (_) {}
        }

        // Query 'kurichiyar_profiles' by email or phone fallback
        if (email != null && email.isNotEmpty) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .where('email', isEqualTo: email)
                .limit(1)
                .get();
            if (snap.docs.isNotEmpty) {
              final data = snap.docs.first.data();
              final raw = (data['approval_status'] ?? data['status'] ?? 'pending').toString().toLowerCase().trim();
              final bool isApprovedBool = data['isApproved'] == true ||
                  data['isApproved']?.toString().toLowerCase() == 'true' ||
                  data['isApproved'] == 1 ||
                  data['is_approved'] == true ||
                  data['is_approved']?.toString().toLowerCase() == 'true' ||
                  data['is_approved'] == 1 ||
                  data['admin_approved'] == true ||
                  data['approved'] == true ||
                  data['verified'] == true;
              final bool isApprovedString = raw == 'approved' || raw == 'live' || raw == 'active' || raw == 'verified';
              final status = (raw == 'rejected' || data['is_rejected'] == true)
                  ? 'rejected'
                  : ((isApprovedBool || isApprovedString) ? 'approved' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.matrimonial,
                status: status,
                data: data,
                effectiveUid: snap.docs.first.id,
              );
            }
          } catch (_) {}
        }

        if (phone != null && phone.isNotEmpty) {
          try {
            final snap = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .where('phone', isEqualTo: phone)
                .limit(1)
                .get();
            if (snap.docs.isNotEmpty) {
              final data = snap.docs.first.data();
              final raw = (data['approval_status'] ?? data['status'] ?? 'pending').toString().toLowerCase().trim();
              final bool isApprovedBool = data['isApproved'] == true ||
                  data['isApproved']?.toString().toLowerCase() == 'true' ||
                  data['isApproved'] == 1 ||
                  data['is_approved'] == true ||
                  data['is_approved']?.toString().toLowerCase() == 'true' ||
                  data['is_approved'] == 1 ||
                  data['admin_approved'] == true ||
                  data['approved'] == true ||
                  data['verified'] == true;
              final bool isApprovedString = raw == 'approved' || raw == 'live' || raw == 'active' || raw == 'verified';
              final status = (raw == 'rejected' || data['is_rejected'] == true)
                  ? 'rejected'
                  : ((isApprovedBool || isApprovedString) ? 'approved' : 'pending');
              return UserRegistrationResult(
                isRegistered: true,
                category: RegisteredCategory.matrimonial,
                status: status,
                data: data,
                effectiveUid: snap.docs.first.id,
              );
            }
          } catch (_) {}
        }

        // 4. Check 'ft_members' collection (Agent Family / Family Tree)
        if (uid != null && uid.isNotEmpty) {
          try {
            final ftDoc = await FirebaseFirestore.instance
                .collection('ft_members')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache));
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
                .get();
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

        // 5. Check 'users' collection
        if (uid != null && uid.isNotEmpty) {
          try {
            final userDoc = await FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache));
            if (userDoc.exists && userDoc.data() != null) {
              final data = userDoc.data()!;
              final raw = (data['status'] ??
                      data['approval_status'] ??
                      data['approvalStatus'] ??
                      data['registration_status'] ??
                      data['account_status'] ??
                      '')
                  .toString()
                  .toLowerCase()
                  .trim();
              final role = (data['role'] ?? '').toString().toLowerCase().trim();
              final isApproved = (raw == 'approved' ||
                      raw == 'live' ||
                      raw == 'verified' ||
                      data['is_approved'] == true ||
                      data['isApproved'] == true ||
                      data['admin_approved'] == true ||
                      data['approved'] == true ||
                      data['verified'] == true) &&
                  raw != 'pending';
              final isRejected = raw == 'rejected';

              RegisteredCategory cat = RegisteredCategory.matrimonial;
              if (role == 'agent') {
                cat = RegisteredCategory.agent;
              } else if (role == 'admin' || role == 'super_admin' || data['isAdmin'] == true) {
                cat = RegisteredCategory.admin;
              } else if (role == 'family_tree' ||
                  role == 'kinship' ||
                  data['registration_type'] == 'family_tree' ||
                  data['is_kinship_only'] == true ||
                  data['category'] == 'familyTree') {
                cat = RegisteredCategory.familyTree;
              }

              final status = isRejected
                  ? 'rejected'
                  : (isApproved ? 'approved' : (raw.isNotEmpty ? 'pending' : 'unregistered'));

              if (status != 'unregistered') {
                return UserRegistrationResult(
                  isRegistered: true,
                  category: cat,
                  status: status,
                  data: data,
                  effectiveUid: uid,
                );
              }
            }
          } catch (_) {}
        }
      }

      // Check local cache flag as fallback
      final localSubmitted = prefs.getBool('registration_submitted') ?? false;
      final cachedStatus = prefs.getString('approval_status')?.toLowerCase();
      final cachedCategoryStr = prefs.getString('registered_category');
      final isFtRegistered = prefs.getBool('ft_is_registered') ?? false;

      RegisteredCategory fallbackCategory = RegisteredCategory.matrimonial;
      if (cachedCategoryStr == 'familyTree' || isFtRegistered) {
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

  /// Checks if the current user has already registered or has a pending application
  static Future<bool> isUserRegisteredOrPending() async {
    final result = await checkUserRegistrationDetails();
    return result.isRegistered &&
        (result.status == 'pending' ||
            result.status == 'approved' ||
            result.status == 'rejected');
  }

  /// Smart navigation when clicking any "Register / Create Profile" button:
  /// -> If pending: opens the "Verification Pending" screen
  /// -> If approved: opens the Dashboard
  /// -> If rejected: opens the "Verification Pending / Rejected" screen
  /// -> If unregistered: opens the Registration Type Selection sheet
  static Future<void> handleRegisterNavigation(BuildContext context) async {
    final result = await checkUserRegistrationDetails();
    if (!context.mounted) return;

    if (result.category == RegisteredCategory.agent) {
      if (result.status == 'rejected') {
        Navigator.pushNamed(context, '/verification_pending');
      } else {
        Navigator.pushNamed(context, '/agent_dashboard');
      }
      return;
    }

    if (result.category == RegisteredCategory.familyTree || result.isKinshipOnly) {
      if (result.status == 'rejected') {
        Navigator.pushNamed(context, '/verification_pending');
      } else {
        Navigator.pushNamed(context, '/family_tree');
      }
      return;
    }

    if (result.status == 'pending' || result.status == 'rejected') {
      Navigator.pushNamed(context, '/verification_pending');
    } else if (result.status == 'approved') {
      Navigator.pushNamed(context, '/home');
    } else {
      // Unregistered guest: display the three registration types
      RegistrationTypeSelectionScreen.show(context);
    }
  }
}
