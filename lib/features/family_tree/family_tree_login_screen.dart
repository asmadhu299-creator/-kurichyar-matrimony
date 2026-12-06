import 'package:flutter/material.dart';
import '../auth/login_page.dart';
import 'family_tree_auth_service.dart';
import '../registration/theme/registration_theme.dart';
import '../../core/widgets/logo_widget.dart';
import '../../core/services/feature_toggle_service.dart';
import 'disabled_family_tree_placeholder.dart';

/// Dedicated Login & Entry Screen for the Kurichiyar Family Tree (കുടുംബമാല)
class FamilyTreeLoginScreen extends StatelessWidget {
  const FamilyTreeLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return const DisabledFamilyTreePlaceholder(showAppBar: true);
    }
    return Theme(
      data: RegistrationTheme.theme(context),
      child: Scaffold(
        backgroundColor: RegistrationTheme.canvasBackground,
        appBar: AppBar(
          title: const Text(
            'കുടുംബമാല എൻട്രി (Family Tree)',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              letterSpacing: -0.2,
            ),
          ),
          backgroundColor: RegistrationTheme.canvasBackground,
          foregroundColor: RegistrationTheme.primaryNavy,
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo / Heritage Monogram Badge
                  Container(
                    width: 96,
                    height: 96,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: RegistrationTheme.primaryNavy,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: RegistrationTheme.goldPrimary,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: RegistrationTheme.goldPrimary.withValues(alpha: 0.3),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const ClipOval(
                      child: LogoWidget(fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Title & Subtitle
                  const Text(
                    'കുറിച്ച്യർ കുടുംബമാല',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: RegistrationTheme.primaryNavy,
                      letterSpacing: -0.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '57 പാരമ്പര്യ തറവാടുകളിലെയും പന്തി/ബന്ധു ബന്ധങ്ങൾ ഒരു കുടക്കീഴിൽ കാണാനും രേഖപ്പെടുത്താനും പ്രവേശിക്കുക.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: RegistrationTheme.textMuted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 36),

                  // ─── 1. CONTINUE WITH GOOGLE BUTTON (PRIMARY) ───
                  GoogleSignInButton(
                    label: 'Google വഴി തുടരുക (Continue with Google)',
                    onPressed: () =>
                        FamilyTreeAuthService.handleContinueWithGoogle(context),
                  ),

                  const SizedBox(height: 20),

                  // Divider (OR)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'അല്ലെങ്കിൽ (OR)',
                            style: TextStyle(color: RegistrationTheme.textMuted, fontSize: 12),
                          ),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ─── 2. ALTERNATIVE EMAIL / PASSWORD LOGIN ───
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RegistrationTheme.primaryNavy,
                        side: const BorderSide(
                          color: RegistrationTheme.primaryNavy,
                          width: 1.3,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.mail_outline_rounded, size: 20),
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                        );
                      },
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'ഇമെയിൽ / ഫോൺ വഴി ലോഗിൻ',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Info Card
                  Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: Color(0xFF16A34A),
                          size: 24,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'സുരക്ഷിതവും വിശ്വസനീയവുമായ കമ്മ്യൂണിറ്റി പരിശോധന ഉറപ്പാക്കുന്നു.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF15803D),
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}