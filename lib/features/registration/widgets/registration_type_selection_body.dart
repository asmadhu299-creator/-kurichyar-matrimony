import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../../agent_registration/agent_registration_screen.dart';
import '../../family_tree/family_registration_screen.dart';
import '../../../core/utils/email_helper.dart';
import '../registration_wizard.dart';
import 'registration_mandatory_alert.dart';
import 'registration_option_card.dart';
import 'registration_type_header.dart';

/// Registration body keeping Matrimony active, Family Tree Coming Soon, zero-mix text.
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
    final user = authenticatedUser ??
        (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);
    final safeEmail = getSafeEmail(initialEmail ?? user?.email);
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => RegistrationWizard(
        initialEmail: safeEmail.isNotEmpty ? safeEmail : null,
        initialName: initialName ?? user?.displayName,
        initialPhone: initialPhone ?? user?.phoneNumber,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = authenticatedUser ??
        (Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null);
    final safeEmail = getSafeEmail(initialEmail ?? user?.email);
    final familyTreeName = AppStrings.of(context, 'familyTree');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RegistrationTypeHeader(email: safeEmail.isNotEmpty ? safeEmail : null),
        if (isMandatory || alertMessage != null)
          RegistrationMandatoryAlert(alertMessage: alertMessage),
        RegistrationOptionCard(
          tag: AppStrings.of(context, 'regTagMatrimony'),
          tagColor: const Color(0xFFBE123C),
          tagBgColor: const Color(0xFFFFF1F2),
          icon: Icons.favorite_rounded,
          iconGradient: const LinearGradient(colors: [Color(0xFFE11D48), Color(0xFFBE123C)]),
          titleMalayalam: AppStrings.of(context, 'regMatrimonyTitle'),
          titleEnglish: '',
          description: AppStrings.of(context, 'regMatrimonyDesc'),
          features: [
            AppStrings.of(context, 'regFeatPersonal'),
            AppStrings.of(context, 'regFeatMoiety'),
            AppStrings.of(context, 'regFeatVerification'),
          ],
          actionText: AppStrings.of(context, 'regMatrimonyAction'),
          borderColor: const Color(0xFFFDA4AF),
          onTap: () => _navigateToMatrimony(context),
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.transparent,
          child: ListTile(
            leading: const Icon(Icons.assignment_ind_outlined, color: Colors.amber),
            title: const Text('ഏജന്റായി അപേക്ഷിക്കാം'),
            onTap: () {
              if (!FeatureToggleService.instance.isAgentRegEnabled) {
                FeatureToggleService.showComingSoon(context, featureName: 'ഏജന്റ്');
                return;
              }
              Navigator.of(context).push(MaterialPageRoute(
                settings: const RouteSettings(name: '/agent_register'),
                builder: (_) => const AgentRegistrationScreen(),
              ));
            },
          ),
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
            title: const Text('കുടുംബ വിവരങ്ങൾ ചേർക്കാം'),
            subtitle: Text(familyTreeName),
            onTap: () {
              if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
                FeatureToggleService.showComingSoon(context, featureName: familyTreeName);
                return;
              }
              Navigator.of(context).push(MaterialPageRoute(
                settings: const RouteSettings(name: '/family_registration'),
                builder: (_) => const FamilyRegistrationScreen(),
              ));
            },
          ),
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false),
          child: Text(AppStrings.of(context, 'alreadyRegisteredLogin')),
        ),
      ],
    );
  }
}
