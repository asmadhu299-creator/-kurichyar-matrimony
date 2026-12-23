import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/localization/app_strings.dart';
import 'theme/registration_theme.dart';
import '../../core/utils/email_helper.dart';
import 'widgets/registration_type_selection_body.dart';
import 'widgets/registration_type_selection_sheet.dart';

export 'widgets/registration_option_card.dart';
export 'widgets/registration_type_header.dart';
export 'widgets/registration_mandatory_alert.dart';
export 'widgets/registration_type_selection_body.dart';
export 'widgets/registration_type_selection_sheet.dart';

/// Modal bottom sheet or full-screen widget that displays the three official registration types:
/// 1. Matrimonial Registration (വിവാഹാലോചന രജിസ്ട്രേഷൻ)
/// 2. Agent Registration (ഏജന്റ് രജിസ്ട്രേഷൻ)
/// 3. Agent Family Registration (കുടുംബമാല രജിസ്ട്രേഷൻ)
class RegistrationTypeSelectionScreen extends StatelessWidget {
  final User? authenticatedUser;
  final String? initialEmail;
  final String? initialName;
  final String? initialPhone;
  final bool isMandatory;
  final String? alertMessage;

  const RegistrationTypeSelectionScreen({
    super.key,
    this.authenticatedUser,
    this.initialEmail,
    this.initialName,
    this.initialPhone,
    this.isMandatory = false,
    this.alertMessage,
  });

  /// Displays this selector as an interactive Modal Bottom Sheet
  static Future<void> show(
    BuildContext context, {
    User? authenticatedUser,
    String? initialEmail,
    String? initialName,
    String? initialPhone,
    bool isMandatory = false,
    String? alertMessage,
  }) {
    final user = authenticatedUser ?? FirebaseAuth.instance.currentUser;
    final rawEmail = initialEmail ?? user?.email;
    final safeEmail = getSafeEmail(rawEmail);
    final email = safeEmail.isNotEmpty ? safeEmail : null;
    final name = initialName ?? user?.displayName;
    final phone = initialPhone ?? user?.phoneNumber;

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: !isMandatory,
      isDismissible: !isMandatory,
      builder: (ctx) => PopScope(
        canPop: !isMandatory,
        child: RegistrationTypeSelectionSheet(
          authenticatedUser: user,
          initialEmail: email,
          initialName: name,
          initialPhone: phone,
          isMandatory: isMandatory,
          alertMessage: alertMessage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !isMandatory,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(
            AppStrings.of(context, 'chooseRegistrationTitle'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              letterSpacing: -0.2,
            ),
          ),
          backgroundColor: RegistrationTheme.primaryNavy,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: isMandatory
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).pop(),
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: AppStrings.of(context, 'logout'),
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: RegistrationTypeSelectionBody(
              authenticatedUser: authenticatedUser ?? FirebaseAuth.instance.currentUser,
              initialEmail: initialEmail,
              initialName: initialName,
              initialPhone: initialPhone,
              isMandatory: isMandatory,
              alertMessage: alertMessage,
              onCloseRequested: isMandatory ? null : () => Navigator.pop(context),
            ),
          ),
        ),
      ),
    );
  }
}
