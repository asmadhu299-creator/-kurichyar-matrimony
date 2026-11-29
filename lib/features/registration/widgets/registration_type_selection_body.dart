import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../../../core/utils/email_helper.dart';
import '../registration_wizard.dart';
import 'registration_mandatory_alert.dart';
import 'registration_option_card.dart';
import 'registration_type_header.dart';

/// Registration body keeping Matrimony active, Family Tree Coming Soon, and Agent removed.
class RegistrationTypeSelectionBody extends StatelessWidget {
  final User? authenticatedUser;
  final String? initialEmail;
  final String? initialName;
  final String? initialPhone;
  final bool isMandatory;
  final String? alertMessage;
  final VoidCallback? onCloseRequested;

  const RegistrationTypeSelectionBody({
    super.key,
    this.authenticatedUser,
    this.initialEmail,
    this.initialName,
    this.initialPhone,
    this.isMandatory = false,
    this.alertMessage,
    this.onCloseRequested,
  });

  void _navigateToMatrimony(BuildContext context) {
    final user = authenticatedUser ?? FirebaseAuth.instance.currentUser;
    final safeEmail = getSafeEmail(initialEmail ?? user?.email);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegistrationWizard(
          initialEmail: safeEmail.isNotEmpty ? safeEmail : null,
          initialName: initialName ?? user?.displayName,
          initialPhone: initialPhone ?? user?.phoneNumber,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = authenticatedUser ?? FirebaseAuth.instance.currentUser;
    final safeEmail = getSafeEmail(initialEmail ?? user?.email);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RegistrationTypeHeader(email: safeEmail.isNotEmpty ? safeEmail : null),
        if (isMandatory || alertMessage != null) RegistrationMandatoryAlert(alertMessage: alertMessage),
        RegistrationOptionCard(
          tag: 'മാട്രിമോണി • Matrimony',
          tagColor: const Color(0xFFBE123C),
          tagBgColor: const Color(0xFFFFF1F2),
          icon: Icons.favorite_rounded,
          iconGradient: const LinearGradient(colors: [Color(0xFFE11D48), Color(0xFFBE123C)]),
          titleMalayalam: 'വിവാഹാലോചന രജിസ്ട്രേഷൻ',
          titleEnglish: 'Matrimonial Registration',
          description: 'വരൻ / വധു പ്രൊഫൈൽ രജിസ്റ്റർ ചെയ്ത് ഗോത്രാചാരപ്രകാരമുള്ള വിവാഹപൊരുത്തങ്ങൾ കണ്ടെത്താം.',
          features: const ['വ്യക്തിഗത വിവരങ്ങൾ', 'തറവാട് & ഗോത്ര പൊരുത്തം', 'സുരക്ഷിത വെരിഫിക്കേഷൻ'],
          actionText: 'മാട്രിമോണി രജിസ്റ്റർ ചെയ്യാം',
          borderColor: const Color(0xFFFDA4AF),
          onTap: () => _navigateToMatrimony(context),
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.transparent,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            leading: const Icon(Icons.account_tree_outlined, color: Colors.teal),
            title: const Text('കുടുംബമാല (Coming Soon)'),
            subtitle: const Text('കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)'),
            onTap: () => FeatureToggleService.showComingSoonDialog(
              context,
              featureName: 'കുടുംബമാല (Family Tree)',
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false),
          child: const Text('ഇതിനകം രജിസ്റ്റർ ചെയ്തിട്ടുണ്ടോ? ലോഗിൻ ചെയ്യുക'),
        ),
      ],
    );
  }
}
