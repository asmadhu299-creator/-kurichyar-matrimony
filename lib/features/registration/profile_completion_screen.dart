import 'package:flutter/material.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final data = widget.initialData;

      final bool isApproved = data['isApproved'] == true ||
          data['is_approved'] == true ||
          (data['approval_status'] ?? '').toString().toLowerCase() == 'approved' ||
          (data['status'] ?? '').toString().toLowerCase() == 'approved';

      if (isApproved) {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
        return;
      }

      final bool isPendingOrSubmitted = data['is_submitted'] == true ||
          data['registration_submitted'] == true ||
          data['is_profile_completed'] == true ||
          (data['approval_status'] ?? '').toString().toLowerCase() == 'pending' ||
          (data['status'] ?? '').toString().toLowerCase() == 'pending';

      if (isPendingOrSubmitted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/verification_pending', (_) => false);
        return;
      }

      // Unregistered user -> Navigate to Matrimony Registration Page with full form & dropdowns
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RegistrationWizard(
            initialEmail: data['email']?.toString(),
            initialName: data['name']?.toString() ?? data['full_name']?.toString(),
            initialPhone: data['phone']?.toString() ?? data['guardian_phone']?.toString(),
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
