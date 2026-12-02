import 'package:flutter/material.dart';
import '../core/models/models.dart';
import '../core/utils/mock_data.dart';
import '../core/widgets/auth_flow_wrapper.dart';
import '../core/widgets/auth_gate.dart';
import '../core/widgets/auth_wrapper.dart';
import '../features/admin/admin_pending_approvals_screen.dart';
import '../features/agent_dashboard/agent_dashboard_shell.dart';
import '../features/agent_dashboard/agent_qr_scanner_screen.dart';
import '../features/agent_dashboard/agent_waiting_screen.dart';
import '../features/agent_registration/agent_registration_screen.dart';
import '../features/auth/login_page.dart';
import '../features/auth_splash/guest_page.dart';
import '../features/auth_splash/splash_screen.dart';
import '../features/auth_splash/welcome_screen.dart';
import '../features/dashboard/dashboard_shell.dart';
import '../features/family_tree/widgets/family_tree_coming_soon_view.dart';
import '../features/matching/matches_page.dart';
import '../features/moiety_checker/checker_screen.dart';
import '../features/notifications/notification_center_screen.dart';
import '../features/public/public_download_page.dart';
import '../features/registration/correction_screen.dart';
import '../features/registration/force_photo_upload_screen.dart';
import '../features/registration/profile_completion_screen.dart';
import '../features/registration/qr_register_screen.dart';
import '../features/registration/registration_type_selection_screen.dart';
import '../features/registration/registration_wizard.dart';
import '../features/registration/waiting_screen.dart';
import '../features/registration/widgets/verification_pending_screen.dart';
import '../features/settings/guest_settings_screen.dart';
import '../features/settings/settings_page.dart';
import '../features/subscriptions/subscription_page.dart';

Map<String, WidgetBuilder> buildKurichiyarRoutes() {
  return {
    '/': (_) => const SplashScreen(),
    '/home': (_) => const AuthWrapper(child: DashboardShell()),
    '/auth_gate': (_) => const AuthGate(),
    '/auth_flow': (_) => const AuthFlowWrapper(),
    '/profile_completion': (c) => ProfileCompletionScreen(
          initialData: ModalRoute.of(c)!.settings.arguments as Map<String, dynamic>? ?? {},
        ),
    '/splash': (_) => const SplashScreen(),
    '/welcome': (_) => const WelcomeScreen(),
    '/guest': (_) => const GuestScreen(),
    '/login': (_) => const LoginPage(),
    '/login_or_register': (_) => const LoginPage(),
    '/registration_type_selection': (_) => const RegistrationTypeSelectionScreen(),
    '/register': (_) => const RegistrationWizard(),
    '/agent_register': (_) => const AgentRegistrationScreen(),
    '/family_registration': (_) => const FamilyTreeComingSoonScreen(),
    '/waiting': (_) => const WaitingScreen(),
    '/dashboard': (_) => const DashboardShell(),
    '/agent_dashboard': (_) => const AgentDashboardShell(),
    '/agent_waiting': (_) => const AgentWaitingScreen(),
    '/agent_qr_scanner': (_) => const AgentQrScannerScreen(),
    '/qr_register': (_) => const QrRegisterScreen(),
    '/download': (_) => const PublicDownloadPage(),
    '/moiety_checker': (_) => const MoietyCheckerScreen(),
    '/smart_tharavadu_registration': (_) => const FamilyTreeComingSoonScreen(),
    '/family_tree': (_) => const FamilyTreeComingSoonScreen(),
    '/realtime_family_tree': (_) => const FamilyTreeComingSoonScreen(),
    '/user_family_tree_registration': (_) => const FamilyTreeComingSoonScreen(),
    '/matches': (_) => const MatchesScreen(),
    '/verification_pending': (_) => const VerificationPendingScreen(),
    '/pending': (_) => const VerificationPendingScreen(),
    '/pending_screen': (_) => const VerificationPendingScreen(),
    '/pending_approval': (_) => const VerificationPendingScreen(),
    '/upload_photo': (_) => const ForcePhotoUploadScreen(),
    '/correction': (c) => CorrectionScreen(
          profile: ModalRoute.of(c)!.settings.arguments as UserProfile,
        ),
    '/guest_settings': (_) => const GuestSettingsScreen(),
    '/settings': (_) => const SettingsPage(),
    '/notification_center': (_) => const NotificationCenterScreen(),
    '/admin': (_) => const AdminPendingApprovalsScreen(),
    '/admin_approvals': (_) => const AdminPendingApprovalsScreen(),
    '/admin_pending': (_) => const AdminPendingApprovalsScreen(),
    '/subscription_plans': (_) => SubscriptionPage(
          currentUser: MockData().currentUser ?? UserProfile.guest(),
        ),
    '/subscriptions': (_) => SubscriptionPage(
          currentUser: MockData().currentUser ?? UserProfile.guest(),
        ),
  };
}
