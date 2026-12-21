import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/family_tree/family_tree_guard.dart';
import '../../features/family_tree/realtime_family_tree_screen.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import 'auth_wrapper.dart';
import '../backend/canonical_identity.dart';
import '../services/registration_route_helper.dart';
import 'banned_screen.dart';

/// Resolves the target screen once FirebaseAuth user & registration details load.
class AuthFlowHelper {
  static Widget loadingScreen(String message) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  static Widget resolveDestination({
    required User firebaseUser,
    required UserRegistrationResult? regResult,
    Widget? homePage,
    Widget? registrationPage,
  }) {
    if (regResult == null || regResult.isUnregistered) {
      return registrationPage ??
          RegistrationTypeSelectionScreen(
            authenticatedUser: firebaseUser,
            initialEmail: firebaseUser.email,
            initialPhone: firebaseUser.phoneNumber,
            isMandatory: true,
            alertMessage:
                'നിങ്ങളുടെ അക്കൗണ്ട് രജിസ്ട്രേഷൻ പൂർത്തിയായിട്ടില്ല. തുടരാൻ രജിസ്റ്റർ ചെയ്യുക.',
          );
    }

    if (regResult.data?['is_banned'] == true ||
        regResult.data?['is_blocked'] == true ||
        regResult.data?['isBlocked'] == true) {
      return const BannedScreen();
    }

    if (regResult.status == 'rejected') {
      return const AccountRejectedScreen();
    }
    if (regResult.category == RegisteredCategory.familyTree) {
      return const FamilyTreeGuard(child: RealtimeFamilyTreeScreen());
    }
    if (!regResult.isApproved) {
      return const AuthWrapper(child: DashboardShell());
    }
    if (!regResult.serverVerifiedApproval) {
      return const AuthWrapper(child: DashboardShell());
    }
    if (regResult.category != RegisteredCategory.familyTree &&
        (regResult.data == null ||
            !CanonicalIdentity.isMainScreenEligibleMap(
              regResult.data!,
              uid: regResult.effectiveUid ?? firebaseUser.uid,
              email: firebaseUser.email,
              requireWaitingConsent: true,
            ))) {
      return const AuthWrapper(child: DashboardShell());
    }
    return homePage ?? const DashboardShell();
  }
}
