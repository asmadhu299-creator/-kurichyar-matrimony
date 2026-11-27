import 'package:flutter/material.dart';
import 'family_registration_banner.dart';
import '../../../../core/services/first_use_helper_service.dart';
import '../../../../core/widgets/one_time_malayalam_helper_card.dart';

/// Clean, modular layout wrapper for FamilyRegistrationScreen composing section widgets
class FamilyRegistrationForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String? rejectionReason;
  final Widget personalSection;
  final Widget lineageSection;
  final Widget birthSiblingSection;
  final Widget marriageChildrenSection;
  final Widget submitButton;
  final VoidCallback? onSwitchToLogin;

  const FamilyRegistrationForm({
    super.key,
    required this.formKey,
    this.rejectionReason,
    required this.personalSection,
    required this.lineageSection,
    required this.birthSiblingSection,
    required this.marriageChildrenSection,
    required this.submitButton,
    this.onSwitchToLogin,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FamilyRegistrationBanner(
              rejectionReason: rejectionReason,
            ),
            if (onSwitchToLogin != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF000080).withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF000080).withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFF000080), size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'ഇതിനകം രജിസ്റ്റർ ചെയ്തവരാണോ?',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF000080),
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: onSwitchToLogin,
                      icon: const Icon(Icons.login_rounded, size: 13),
                      label: const Text('ലോഗിൻ'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                        minimumSize: const Size(0, 32),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const OneTimeMalayalamHelperCard(
              featureKey: FirstUseHelperService.familyRegistrationIntro,
              title: 'കുടുംബമാല രജിസ്ട്രേഷൻ വഴികാട്ടി (First-Time Guide)',
              description: 'നിങ്ങളുടെ വിവരങ്ങൾ കൃത്യമായി നൽകാൻ താഴെ പറയുന്നവ ശ്രദ്ധിക്കുക:',
              bulletPoints: [
                'മാതൃ തറവാട്: അമ്മ വഴിയുള്ള തറവാടാണ് നിങ്ങളുടെ പന്തി/ബന്ധു വിഭാഗം നിശ്ചയിക്കുന്നത്.',
                'പങ്കാളി വിവരങ്ങൾ: വിവാഹിതർ മാത്രം പങ്കാളിയുടെ പേരും കുട്ടികളുടെ വിവരങ്ങളും നൽകുക (ഇല്ലെങ്കിൽ നൽകേണ്ടതില്ല).',
                'ജനനക്രമം: കുടുംബത്തിലെ നിങ്ങളുടെ മൂപ്പ് ക്രമം (Parent Rank) നൽകുക.',
              ],
              icon: Icons.account_tree_outlined,
              accentColor: Color(0xFF000080),
              margin: EdgeInsets.only(bottom: 12),
            ),
            const SizedBox(height: 6),
            personalSection,
            const SizedBox(height: 16),
            lineageSection,
            const SizedBox(height: 16),
            birthSiblingSection,
            const SizedBox(height: 16),
            marriageChildrenSection,
            const SizedBox(height: 24),
            submitButton,
            if (onSwitchToLogin != null) ...[
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  onPressed: onSwitchToLogin,
                  icon: const Icon(Icons.login_rounded, size: 16, color: Color(0xFF000080)),
                  label: const Text(
                    'ഇതിനകം രജിസ്റ്റർ ചെയ്തവരാണോ? ലോഗിൻ ചെയ്യുക (Login)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF000080),
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}
