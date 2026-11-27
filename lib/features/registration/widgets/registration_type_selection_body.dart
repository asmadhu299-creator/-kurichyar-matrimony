import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../registration_wizard.dart';
import '../../agent_registration/agent_registration_screen.dart';
import '../../family_tree/family_registration_screen.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../../../core/utils/email_helper.dart';
import 'registration_option_card.dart';
import 'registration_type_header.dart';
import 'registration_mandatory_alert.dart';

/// The interactive body displaying the three registration options and login prompt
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
    final rawEmail = initialEmail ?? user?.email;
    final safeEmail = getSafeEmail(rawEmail);
    final email = safeEmail.isNotEmpty ? safeEmail : null;
    final name = initialName ?? user?.displayName;
    final phone = initialPhone ?? user?.phoneNumber;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegistrationWizard(
          initialEmail: email,
          initialName: name,
          initialPhone: phone,
        ),
      ),
    );
  }

  void _navigateToAgent(BuildContext context) {
    if (!FeatureToggleService.instance.isAgentRegEnabled) {
      FeatureToggleService.showComingSoon(
        context,
        featureName: 'ഏജന്റ് രജിസ്ട്രേഷൻ (Agent Partner)',
      );
      return;
    }

    final user = authenticatedUser ?? FirebaseAuth.instance.currentUser;
    final rawEmail = initialEmail ?? user?.email;
    final safeEmail = getSafeEmail(rawEmail);
    final email = safeEmail.isNotEmpty ? safeEmail : null;
    final name = initialName ?? user?.displayName;
    final phone = initialPhone ?? user?.phoneNumber;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AgentRegistrationScreen(
          initialEmail: email,
          initialName: name,
          initialPhone: phone,
        ),
      ),
    );
  }

  void _navigateToFamily(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      FeatureToggleService.showComingSoon(
        context,
        featureName: 'കുടുംബ വംശാവലി (Family Tree)',
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const FamilyRegistrationScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = authenticatedUser ?? FirebaseAuth.instance.currentUser;
    final rawEmail = initialEmail ?? user?.email;
    final safeEmail = getSafeEmail(rawEmail);
    final email = safeEmail.isNotEmpty ? safeEmail : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header (Logo, Titles, and Google Account pill)
        RegistrationTypeHeader(email: email),

        // Security / Mandatory Alert Banner
        if (isMandatory || alertMessage != null)
          RegistrationMandatoryAlert(alertMessage: alertMessage),

        // OPTION 1: Matrimonial Registration
        RegistrationOptionCard(
          tag: 'മാട്രിമോണി • Matrimony',
          tagColor: const Color(0xFFBE123C),
          tagBgColor: const Color(0xFFFFF1F2),
          icon: Icons.favorite_rounded,
          iconGradient: const LinearGradient(
            colors: [Color(0xFFE11D48), Color(0xFFBE123C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          titleMalayalam: 'വിവാഹാലോചന രജിസ്ട്രേഷൻ',
          titleEnglish: 'Matrimonial Registration',
          description:
              'വരൻ / വധു പ്രൊഫൈൽ രജിസ്റ്റർ ചെയ്ത് ഗോത്രാചാരപ്രകാരമുള്ള അനുയോജ്യമായ വിവാഹപൊരുത്തങ്ങൾ കണ്ടെത്താം.',
          features: const [
            'വരൻ / വധുവിന്റെ വ്യക്തിഗത വിവരങ്ങൾ',
            'തറവാട് & ഗോത്ര പൊരുത്ത പരിശോധന',
            'സുരക്ഷിത ഫോട്ടോ & ഐഡി വെരിഫിക്കേഷൻ',
          ],
          actionText: 'മാട്രിമോണി രജിസ്റ്റർ ചെയ്യാം',
          borderColor: const Color(0xFFFDA4AF),
          onTap: () => _navigateToMatrimony(context),
        ),
        const SizedBox(height: 14),

        // OPTION 2: Agent Registration
        RegistrationOptionCard(
          tag: 'ഏജന്റ് പോർട്ടൽ • Partner',
          tagColor: const Color(0xFF1D4ED8),
          tagBgColor: const Color(0xFFEFF6FF),
          icon: Icons.assignment_ind_rounded,
          iconGradient: const LinearGradient(
            colors: [Color(0xFF2563EB), Color(0xFF1E3A8A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          titleMalayalam: 'ഏജന്റ് രജിസ്ട്രേഷൻ',
          titleEnglish: 'Agent Partner Registration',
          description:
              'കുറിച്ച്യർ മാട്രിമോണിയുടെ ഔദ്യോഗിക പ്രതിനിധിയായി സമുദായ അംഗങ്ങളെ സഹായിക്കാനും പ്രൊഫൈലുകൾ കൈകാര്യം ചെയ്യാനും അപേക്ഷിക്കാം.',
          features: const [
            'ഔദ്യോഗിക ഏജന്റ് പങ്കാളിത്തം',
            'QR സ്കാനർ & ഏജന്റ് ഡാഷ്‌ബോർഡ് സൗകര്യം',
            'അഡ്മിൻ അംഗീകാരത്തിന് ശേഷം നേരിട്ടുള്ള പ്രവർത്തനം',
          ],
          actionText: 'ഏജന്റായി അപേക്ഷിക്കാം',
          borderColor: const Color(0xFFBFDBFE),
          onTap: () => _navigateToAgent(context),
        ),
        const SizedBox(height: 14),

        // OPTION 3: Family Tree Registration
        RegistrationOptionCard(
          tag: 'കുടുംബ വംശാവലി • Family Tree',
          tagColor: const Color(0xFF047857),
          tagBgColor: const Color(0xFFECFDF5),
          icon: Icons.account_tree_rounded,
          iconGradient: const LinearGradient(
            colors: [Color(0xFF059669), Color(0xFF065F46)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          titleMalayalam: 'കുടുംബ വംശാവലി (കുടുംബമാല)',
          titleEnglish: 'Family Tree & Lineage Registration',
          description:
              'തറവാട്ടു വംശാവലി (Family Tree) രേഖപ്പെടുത്താനും കുടുംബാംഗങ്ങളെയും ശാഖകളെയും പരസ്പരം കോർത്തിണക്കാനും രജിസ്റ്റർ ചെയ്യാം.',
          features: const [
            'തറവാട്ടു വംശാവലി (Family Tree) രേഖപ്പെടുത്തൽ',
            'മാതാപിതാക്കൾ, മക്കൾ, സഹോദരങ്ങൾ എന്നിവരുടെ വിവരങ്ങൾ',
            'പരമ്പരാഗത കുടുംബ ബന്ധങ്ങൾ തലമുറകളിലേക്ക് നിലനിർത്താം',
          ],
          actionText: 'കുടുംബ വിവരങ്ങൾ ചേർക്കാം',
          borderColor: const Color(0xFFA7F3D0),
          onTap: () => _navigateToFamily(context),
        ),
        const SizedBox(height: 20),

        // Already registered footer
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'ഇതിനകം രജിസ്റ്റർ ചെയ്തിട്ടുണ്ടോ?',
              style: RegistrationOptionCard.font(
                fontSize: 13,
                color: const Color(0xFF475569),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  '/login',
                  (route) => false,
                );
              },
              child: Text(
                'ലോഗിൻ ചെയ്യുക (Login)',
                style: RegistrationOptionCard.font(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF000080),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

