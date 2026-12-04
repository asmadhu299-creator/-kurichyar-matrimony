import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../services/registration_route_helper.dart';
import 'auth_flow_helper.dart';

typedef GuestLoginScreen = GuestScreen;
typedef RegistrationSelectionScreen = RegistrationTypeSelectionScreen;
typedef MainHomeScreen = DashboardShell;

/// Routes unauthenticated users to GuestScreen and signed-in users by approval status.
class AuthFlowWrapper extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return AuthFlowHelper.loadingScreen('ആപ്പ് സജ്ജീകരിക്കുന്നു...');
        }
        if (!snapshot.hasData || snapshot.data == null) {
          return guestPage ?? const GuestScreen();
        }
        final firebaseUser = snapshot.data!;
        return FutureBuilder<UserRegistrationResult>(
          future: RegistrationRouteHelper.checkUserRegistrationDetails(
            firebaseUser,
          ).timeout(
            const Duration(seconds: 4),
            onTimeout: () => const UserRegistrationResult(
              isRegistered: true,
              category: RegisteredCategory.matrimonial,
              status: 'approved',
            ),
          ),
          builder: (_, userSnap) {
            if (userSnap.connectionState == ConnectionState.waiting) {
              return AuthFlowHelper.loadingScreen('വിവരങ്ങൾ പരിശോധിക്കുന്നു...');
            }
            if (userSnap.hasError) {
              debugPrint('[AuthFlowWrapper] Registration check error: ${userSnap.error}');
              return homePage ?? const DashboardShell();
            }
            return AuthFlowHelper.resolveDestination(
              firebaseUser: firebaseUser,
              regResult: userSnap.data,
              homePage: homePage,
              registrationPage: registrationPage,
            );
          },
        );
      },
    );
  }
}
