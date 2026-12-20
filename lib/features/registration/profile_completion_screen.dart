import 'package:flutter/material.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/services/main_screen_access_guard.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import 'registration_wizard.dart';

/// Legacy ProfileCompletionScreen wrapper that safely routes Users without blocking:
/// - Approved users -> Main Dashboard
/// - Pending users -> Waiting Screen
/// - Unregistered users -> Matrimony Registration Page (RegistrationWizard)
class ProfileCompletionScreen extends StatefulWidget {
  final Map<String, dynamic> initialData;

  const ProfileCompletionScreen({super.key, required this.initialData});

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final data = widget.initialData;

      final bool isApprovedWithConsent =
          CanonicalIdentity.isMainScreenEligibleMap(
        data,
        requireWaitingConsent: true,
      );

      if (isApprovedWithConsent) {
        await MainScreenAccessGuard.navigateIfAllowed(context);
        return;
      }

      final bool isPendingOrSubmitted = data['is_submitted'] == true ||
          data['registration_submitted'] == true ||
          data['is_profile_completed'] == true ||
          ProfileEmailLookupHelper.isApprovedMap(data) ||
          (data['approval_status'] ?? '').toString().toLowerCase() ==
              'pending' ||
          (data['status'] ?? '').toString().toLowerCase() == 'pending';

      if (isPendingOrSubmitted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/waiting', (_) => false);
        return;
      }

      // Unregistered user -> Navigate to Matrimony Registration Page with full form & dropdowns
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RegistrationWizard(
            initialEmail: data['email']?.toString(),
            initialName:
                data['name']?.toString() ?? data['full_name']?.toString(),
            initialPhone:
                data['phone']?.toString() ?? data['guardian_phone']?.toString(),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: CircularProgressIndicator(color: Color(0xFF000080)),
      ),
    );
  }
}
