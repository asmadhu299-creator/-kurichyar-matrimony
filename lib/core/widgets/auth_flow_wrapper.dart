import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/auth_splash/guest_page.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/widgets/account_rejected_screen.dart';
import '../../features/registration/widgets/verification_pending_screen.dart';
import '../../features/family_tree/realtime_family_tree_screen.dart';
import 'banned_screen.dart';
import '../../features/agent_dashboard/agent_dashboard_shell.dart';
import '../services/registration_route_helper.dart';

/// Type alias for backward compatibility and clean naming
typedef GuestLoginScreen = GuestScreen;
typedef RegistrationSelectionScreen = RegistrationTypeSelectionScreen;
typedef MainHomeScreen = DashboardShell;

/// യൂസറുടെ സ്റ്റാറ്റസ് പരിശോധിച്ച് ശരിയായ പേജിലേക്ക് വിടുന്ന പ്രധാന റാപ്പർ (AuthFlowWrapper)
/// 
/// 1. യൂസർ ലോഗിൻ ചെയ്തിട്ടില്ലെങ്കിൽ -> ഗസ്റ്റ് / ലോഗിൻ പേജിലേക്ക് വിടുക (GuestScreen)
/// 2. യൂസർ ലോഗിൻ ചെയ്തു, രജിസ്ട്രേഷൻ പൂർത്തിയായിട്ടില്ലെങ്കിൽ -> രജിസ്ട്രേഷൻ കാർഡുകൾ (RegistrationTypeSelectionScreen)
///    (പുതിയ യൂസർ ആണ് - രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാതെ നേരെ ഹോമിലേക്ക് പോകാൻ അനുവദിക്കില്ല)
/// 3. രജിസ്ട്രേഷൻ പൂർത്തിയായ യൂസർ -> നേരെ ഹോം പേജിലേക്ക് വിടാം (DashboardShell)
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
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'ആപ്പ് സജ്ജീകരിക്കുന്നു...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // 1. യൂസർ ലോഗിൻ ചെയ്തിട്ടില്ലെങ്കിൽ ഗസ്റ്റ് / ലോഗിൻ പേജിലേക്ക് വിടുക
        if (!snapshot.hasData || snapshot.data == null) {
          return guestPage ?? GuestScreen();
        }

        // 2. യൂസർ ലോഗിൻ ചെയ്തു, രജിസ്ട്രേഷൻ പൂർത്തിയാണോ എന്ന് ഫയർസ്റ്റോറിൽ നോക്കുക
        final firebaseUser = snapshot.data!;
        return FutureBuilder<UserRegistrationResult>(
          future: RegistrationRouteHelper.checkUserRegistrationDetails(firebaseUser),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Colors.white,
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final regResult = userSnapshot.data;

            // യൂസർ ഫയർസ്റ്റോറിൽ വിവരങ്ങൾ ചേർത്തിട്ടില്ല / പുതിയ യൂസർ ആണ്
            // പുതിയ യൂസർ ആണ് - രജിസ്ട്രേഷൻ പൂർത്തിയാക്കണം (നേരെ ഹോമിലേക്ക് പോകാൻ പറ്റില്ല)
            if (regResult == null || regResult.isUnregistered) {
              return registrationPage ??
                  RegistrationTypeSelectionScreen(
                    authenticatedUser: firebaseUser,
                    initialEmail: firebaseUser.email,
                    initialPhone: firebaseUser.phoneNumber,
                    isMandatory: true,
                    alertMessage:
                        'നിങ്ങളുടെ അക്കൗണ്ട് രജിസ്ട്രേഷൻ പൂർത്തിയായിട്ടില്ല. തുടരാൻ ദയവായി താഴെയുള്ള രജിസ്ട്രേഷനുകളിൽ ഒന്ന് തിരഞ്ഞെടുക്കുക.',
                  );
            }

            // അക്കൗണ്ട് തടഞ്ഞിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുക
            if (regResult.data?['is_banned'] == true ||
                regResult.data?['is_blocked'] == true ||
                regResult.data?['isBlocked'] == true) {
              return const BannedScreen();
            }

            // വെരിഫിക്കേഷൻ സ്റ്റാറ്റസ് അനുസരിച്ചുള്ള റൂട്ടിംഗ്
            if (regResult.status == 'rejected') {
              return const AccountRejectedScreen();
            }

            // റോൾ അനുസരിച്ചുള്ള റൂട്ടിംഗ് (ഏജന്റ്, ഫാമിലി ട്രീ) - ഇവർക്ക് അഡ്മിൻ അപ്രൂവൽ കാത്തിരിക്കേണ്ടതില്ല
            if (regResult.category == RegisteredCategory.agent) {
              return const AgentDashboardShell();
            }

            if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
              return const RealtimeFamilyTreeScreen();
            }

            // CRITICAL SECURITY RULE: അഡ്മിൻ അപ്രൂവ് ചെയ്യാത്ത മാട്രിമോണിയൽ പ്രൊഫൈലുകളെ കർശനമായി ബ്ലോക്ക് ചെയ്യുന്നു
            if (!regResult.isAdmin && !regResult.isApproved) {
              return const VerificationPendingScreen();
            }

            // അഡ്മിൻ അപ്രൂവൽ ലഭിച്ച യൂസർ - മെയിൻ ഡാഷ്‌ബോർഡിലേക്ക് പോകുന്നു
            return homePage ?? const DashboardShell();
          },
        );
      },
    );
  }
}
