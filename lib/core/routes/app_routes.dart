import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../features/admin/admin_web_portal_screen.dart';
import '../../features/admin/public_hub_memberships_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth_splash/guest_page.dart';
import '../../features/auth_splash/splash_screen.dart';
import '../../features/auth_splash/welcome_screen.dart';
import '../../features/dashboard/dashboard_shell.dart';
import '../../features/family_tree/family_tree_disabled_view.dart';
import '../../features/family_tree/family_tree_guard.dart';
import '../../features/family_tree/realtime_family_tree_screen.dart';
import '../../features/family_tree/user_family_tree_registration_screen.dart';
import '../../features/matching/matches_page.dart';
import '../../features/moiety_checker/checker_screen.dart';
import '../../features/notifications/notification_center_screen.dart';
import '../../features/public/public_download_page.dart';
import '../../features/registration/correction_screen.dart';
import '../../features/registration/force_photo_upload_screen.dart';
import '../../features/registration/profile_completion_screen.dart';
import '../../features/registration/qr_register_screen.dart';
import '../../features/registration/registration_type_selection_screen.dart';
import '../../features/registration/registration_wizard.dart';
import '../../features/registration/waiting_screen.dart';
import '../../features/registration/widgets/verification_pending_screen.dart';
import '../../features/settings/guest_settings_screen.dart';
import '../../features/settings/settings_page.dart';
import '../../features/subscriptions/subscription_page.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import '../widgets/auth_flow_wrapper.dart';
import '../widgets/auth_gate.dart';
import '../widgets/auth_wrapper.dart';

/// App route table keeping Guest default entry, Family Tree Coming Soon, and Agent Reg removed.
Map<String, WidgetBuilder> buildAppRoutes() => {
      '/': (_) => const SplashScreen(),
      '/home': (_) => const AuthWrapper(child: DashboardShell()),
      '/auth_gate': (_) => const AuthGate(),
      '/auth_flow': (_) => const AuthFlowWrapper(),
      '/profile_completion': (c) => ProfileCompletionScreen(
            initialData: ModalRoute.of(c)?.settings.arguments as Map<String, dynamic>? ?? {},
          ),
      '/splash': (_) => const SplashScreen(),
      '/welcome': (_) => const WelcomeScreen(),
      '/guest': (_) => const GuestScreen(),
      '/login': (_) => const LoginPage(),
      '/login_or_register': (_) => const LoginPage(),
      '/registration_type_selection': (_) => const RegistrationTypeSelectionScreen(),
      '/register': (_) => const RegistrationWizard(),
      '/agent_register': (_) => const GuestScreen(),
      '/agent_dashboard': (_) => const AuthWrapper(child: DashboardShell()),
      '/admin': (_) => const AdminWebPortalScreen(initialTabIndex: 0),
      '/admin_web': (_) => const AdminWebPortalScreen(initialTabIndex: 0),
      '/admin_public_hub_memberships': (_) => const PublicHubMembershipsPage(),
      '/waiting': (_) => const WaitingScreen(),
      '/dashboard': (_) => const AuthWrapper(child: DashboardShell()),
      '/qr_register': (_) => const QrRegisterScreen(),
      '/download': (_) => const PublicDownloadPage(),
      '/moiety_checker': (_) => const MoietyCheckerScreen(),
      '/family_registration': (_) => const FamilyTreeDisabledView(),
      '/smart_tharavadu_registration': (_) => const FamilyTreeDisabledView(),
      '/family_tree': (_) => const FamilyTreeGuard(child: RealtimeFamilyTreeScreen()),
      '/realtime_family_tree': (_) => const FamilyTreeGuard(child: RealtimeFamilyTreeScreen()),
      '/user_family_tree_registration': (c) {
        final arg = ModalRoute.of(c)?.settings.arguments;
        final uid = arg is String ? arg : (FirebaseAuth.instance.currentUser?.uid ?? '');
        return FamilyTreeGuard(child: UserFamilyTreeRegistrationScreen(userId: uid));
      },
      '/matches': (_) => const MatchesScreen(),
      '/verification_pending': (_) => const VerificationPendingScreen(),
      '/pending': (_) => const VerificationPendingScreen(),
      '/pending_screen': (_) => const VerificationPendingScreen(),
      '/pending_approval': (_) => const VerificationPendingScreen(),
      '/upload_photo': (_) => const ForcePhotoUploadScreen(),
      '/correction': (c) => CorrectionScreen(profile: ModalRoute.of(c)!.settings.arguments as UserProfile),
      '/guest_settings': (_) => const GuestSettingsScreen(),
      '/settings': (_) => const SettingsPage(),
      '/notification_center': (_) => const NotificationCenterScreen(),
      '/subscription_plans': (_) => SubscriptionPage(currentUser: MockData().currentUser ?? UserProfile.guest()),
      '/subscriptions': (_) => SubscriptionPage(currentUser: MockData().currentUser ?? UserProfile.guest()),
    };
