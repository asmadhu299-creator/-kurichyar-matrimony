import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/config/admin_config.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';

class AdminVerificationResult {
  final bool isAuthorized;
  final bool isAdmin;
  final bool isAgent;
  final UserProfile? user;

  const AdminVerificationResult({
    required this.isAuthorized,
    required this.isAdmin,
    required this.isAgent,
    this.user,
  });
}

/// Database & admin role helper for AgentDashboardShell.
class AgentDashboardDataHelper {
  static bool isAdminUser(UserProfile? user) {
    final fbUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final authEmail = fbUser?.email?.toLowerCase().trim();
    final authPhone = fbUser?.phoneNumber;
    final role = (user?.role ?? '').toLowerCase().trim();
    final userApproved = user != null &&
        (user.rawProfileData != null
            ? CanonicalIdentity.isAdminMap(user.rawProfileData) ||
                CanonicalIdentity.isApprovedMap(user.rawProfileData!)
            : (user.isApproved && user.accountStatus == AccountStatus.approved));

    return (user?.isAdmin == true && userApproved) ||
        ((role == 'admin' || role == 'super_admin') && userApproved) ||
        AdminConfig.isSuperAdmin(phone: authPhone, email: authEmail) ||
        authEmail == 'kuricha8@gmail.com';
  }

  static Future<AdminVerificationResult> verifyAdminOrAgentAccess([UserProfile? existingUser]) async {
    UserProfile? resolvedUser = existingUser ?? MockData().currentUser;
    final fbUser = Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
    final prefs = await SharedPreferences.getInstance();

    final String? rawEmail = fbUser?.email ?? resolvedUser?.email ?? prefs.getString('auth_user_email') ?? prefs.getString('pending_user_email');
    final String cleanEmail = CanonicalIdentity.normalizeEmail(rawEmail);
    final String canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: cleanEmail,
      fallbackUid: fbUser?.uid ??
          resolvedUser?.id ??
          prefs.getString('auth_user_id') ??
          prefs.getString('pending_user_id') ??
          prefs.getString('user_id'),
    );
    final String? effectiveUid = canonicalUid.isNotEmpty
        ? canonicalUid
        : (fbUser?.uid ?? resolvedUser?.id);

    final String? verifiedAuthEmail = fbUser?.email?.toLowerCase().trim();
    final String? verifiedAuthPhone = fbUser?.phoneNumber;

    // 1. Super Admin check strictly against verified FirebaseAuth credentials
    final bool isSuperAdmin = AdminConfig.isSuperAdmin(
          phone: verifiedAuthPhone,
          email: verifiedAuthEmail,
        ) ||
        verifiedAuthEmail == 'kuricha8@gmail.com' ||
        verifiedAuthEmail == 'support@kurichiyar.com';

    if (isSuperAdmin) {
      final user = resolvedUser ?? UserProfile.fromMap({
        'id': effectiveUid ?? 'admin_super',
        'name': 'റിനീഷ് (Super Admin)',
        'email': cleanEmail.isNotEmpty ? cleanEmail : 'kuricha8@gmail.com',
        'guardian_phone': verifiedAuthPhone ?? '+918129057934',
        'phone': verifiedAuthPhone ?? '+918129057934',
        'isAdmin': true,
        'is_admin': true,
        'is_agent': true,
        'role': 'admin',
        'account_status': 'APPROVED',
        'father_tharavadu': 'കണിയാമ്പറ്റ',
        'mother_tharavadu': 'പുച്ചേരി ചായമിൽ',
      });
      MockData().registerUser(user);
      return AdminVerificationResult(isAuthorized: true, isAdmin: true, isAgent: true, user: user);
    }

    // 2. Synchronous user flag check (requires explicit approval for agents)
    if (resolvedUser != null &&
        resolvedUser.isApproved &&
        (resolvedUser.isAdmin ||
            resolvedUser.isAgent ||
            resolvedUser.role == 'admin' ||
            resolvedUser.role == 'super_admin' ||
            resolvedUser.role == 'agent')) {
      final isAdmin = resolvedUser.isAdmin || resolvedUser.role == 'admin' || resolvedUser.role == 'super_admin';
      return AdminVerificationResult(
        isAuthorized: true,
        isAdmin: isAdmin,
        isAgent: resolvedUser.isAgent || !isAdmin,
        user: resolvedUser,
      );
    }

    // 3. Async Firestore check by canonical UID and FirebaseAuth UID
    if (Firebase.apps.isNotEmpty && effectiveUid != null && effectiveUid.isNotEmpty) {
      try {
        final db = FirebaseFirestore.instance;

        final adminDoc = await db.collection('admin_users').doc(effectiveUid).get();
        if (adminDoc.exists) {
          final profile = resolvedUser ?? UserProfile.fromMap({'id': effectiveUid, 'email': cleanEmail, 'isAdmin': true, 'role': 'admin', ...?adminDoc.data()});
          MockData().registerUser(profile);
          return AdminVerificationResult(isAuthorized: true, isAdmin: true, isAgent: true, user: profile);
        }

        final userDoc = await db.collection('users').doc(effectiveUid).get();
        if (userDoc.exists && userDoc.data() != null) {
          final data = userDoc.data()!;
          final role = (data['role'] ?? '').toString().toLowerCase().trim();
          final bool isAdmin = CanonicalIdentity.isAdminMap(data);
          final bool isAgent = (data['is_agent'] == true || data['isAgent'] == true || role == 'agent') &&
              CanonicalIdentity.isApprovedMap(data);

          if (isAdmin || isAgent) {
            final profile = UserProfile.fromMap({'id': effectiveUid, 'email': cleanEmail, ...data});
            MockData().registerUser(profile);
            return AdminVerificationResult(
              isAuthorized: true,
              isAdmin: isAdmin,
              isAgent: isAgent,
              user: profile,
            );
          }
        }

        final agentDoc = await db.collection('agents').doc(effectiveUid).get();
        if (agentDoc.exists && agentDoc.data() != null) {
          final data = agentDoc.data()!;
          if (CanonicalIdentity.isApprovedMap(data)) {
            final profile = resolvedUser ?? UserProfile.fromMap({'id': effectiveUid, 'email': cleanEmail, 'isAgent': true, 'role': 'agent', ...data});
            MockData().registerUser(profile);
            return AdminVerificationResult(isAuthorized: true, isAdmin: false, isAgent: true, user: profile);
          }
        }
      } catch (e) {
        debugPrint('verifyAdminOrAgentAccess Firestore check error: $e');
      }
    }

    // 4. Async Firestore check by Email
    if (Firebase.apps.isNotEmpty && cleanEmail.isNotEmpty) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('users')
            .where('email', isEqualTo: cleanEmail)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final data = snap.docs.first.data();
          final role = (data['role'] ?? '').toString().toLowerCase().trim();
          final bool isAdmin = CanonicalIdentity.isAdminMap(data);
          final bool isAgent = (data['is_agent'] == true || data['isAgent'] == true || role == 'agent') &&
              CanonicalIdentity.isApprovedMap(data);

          if (isAdmin || isAgent) {
            final profile = UserProfile.fromMap({'id': snap.docs.first.id, 'email': cleanEmail, ...data});
            MockData().registerUser(profile);
            return AdminVerificationResult(isAuthorized: true, isAdmin: isAdmin, isAgent: isAgent, user: profile);
          }
        }
      } catch (_) {}
    }

    return AdminVerificationResult(isAuthorized: false, isAdmin: false, isAgent: false, user: resolvedUser);
  }

  static Future<int> fetchWalletPoints() async {
    if (Firebase.apps.isEmpty) return 0;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 0;
      final db = FirebaseFirestore.instance;
      final doc = await db.collection('agent_rewards').doc(user.uid).get();
      if (doc.exists) return (doc.data()?['total_points'] as num?)?.toInt() ?? 0;
      final q = await db.collection('agent_rewards').where('agent_id', isEqualTo: user.uid).limit(1).get();
      if (q.docs.isNotEmpty) return (q.docs.first.data()['total_points'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    return 0;
  }

  static Future<String> fetchActiveNotice() async {
    if (Firebase.apps.isEmpty) return '';
    try {
      final query = await FirebaseFirestore.instance
          .collection('agent_notices')
          .where('is_active', isEqualTo: true)
          .orderBy('created_at', descending: true)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) return query.docs.first.data()['message']?.toString() ?? '';
    } catch (_) {}
    return '';
  }
}
