import 'package:flutter/material.dart';
import '../theme/registration_theme.dart';
import '../services/registration_localizer.dart';
import 'registration_language_dialog.dart';
import 'package:kurichiyar_matrimony/core/widgets/logo_widget.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';

class RegistrationProgressHeader extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final VoidCallback onSupportTap;

  const RegistrationProgressHeader({
    super.key,
    required this.currentStep,
    this.totalSteps = 9,
    required this.onSupportTap,
  });

  static const List<Map<String, String>> _stepMetadata = [
    {
      'title_ml': 'പ്രാഥമിക വിവരങ്ങൾ',
      'title_en': 'Basic Information',
      'subtitle_ml': 'ഫോൺ നമ്പറും അടിസ്ഥാന വിവരങ്ങളും നൽകുക',
      'subtitle_en': 'Verify phone number & core personal info',
    },
    {
      'title_ml': 'കുടുംബവും തറവാടും',
      'title_en': 'Lineage & Household',
      'subtitle_ml': 'തറവാടും വീട്ടുപേരും തിരഞ്ഞെടുക്കുക',
      'subtitle_en': 'Select your clan lineage & family details',
    },
    {
      'title_ml': 'സ്ഥലവും മേൽവിലാസവും',
      'title_en': 'Location & Address',
      'subtitle_ml': 'പിൻകോഡും സ്മാർട്ട് ലൊക്കേഷനും',
      'subtitle_en': 'Pincode, GPS DIGIPIN & district',
    },
    {
      'title_ml': 'തൊഴിലും ശീലങ്ങളും',
      'title_en': 'Career & Habits',
      'subtitle_ml': 'വിദ്യാഭ്യാസം, ജോലി, താല്പര്യങ്ങൾ',
      'subtitle_en': 'Education level, sector & lifestyle habits',
    },
    {
      'title_ml': 'വൈവാഹിക വിവരങ്ങൾ',
      'title_en': 'Marital History',
      'subtitle_ml': 'വിവാഹ നിലയും മുൻഗണനകളും',
      'subtitle_en': 'Marital status, timeline & preferences',
    },
    {
      'title_ml': 'പങ്കാളിയെക്കുറിച്ചുള്ള സങ്കൽപം',
      'title_en': 'Partner Preferences',
      'subtitle_ml': 'ആഗ്രഹിക്കുന്ന പങ്കാളിയുടെ യോഗ്യതകൾ',
      'subtitle_en': 'Preferred age, education & career expectations',
    },
    {
      'title_ml': 'തിരിച്ചറിയൽ രേഖ',
      'title_en': 'Identity Verification',
      'subtitle_ml': 'സർക്കാർ അംഗീകൃത രേഖ അപ്‌ലോഡ് ചെയ്യുക',
      'subtitle_en': 'Upload govt approved ID for profile trust',
    },
    {
      'title_ml': 'ഫോട്ടോയും സുരക്ഷയും',
      'title_en': 'Photo & Security',
      'subtitle_ml': 'വ്യക്തമായ പ്രൊഫൈൽ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക',
      'subtitle_en': 'Upload clear profile photo & permissions',
    },
    {
      'title_ml': 'അന്തിമ സ്ഥിരീകരണം',
      'title_en': 'Review & Finalize',
      'subtitle_ml': 'നിയമ വ്യവസ്ഥകളും സ്വകാര്യതാ ക്രമീകരണങ്ങളും',
      'subtitle_en': 'Legal declarations & profile completion',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final progress = ((currentStep + 1) / totalSteps).clamp(0.0, 1.0);
    final percentage = (progress * 100).toInt();
    final isMl = Localizations.localeOf(context).languageCode == 'ml';
    final stepInfo = _stepMetadata[currentStep.clamp(0, _stepMetadata.length - 1)];
    final stepTitle = isMl ? stepInfo['title_ml']! : stepInfo['title_en']!;
    final stepSubtitle = isMl ? stepInfo['subtitle_ml']! : stepInfo['subtitle_en']!;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: RegistrationTheme.cardRadius,
        border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
        boxShadow: RegistrationTheme.floatingCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Brand Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
            child: Row(
              children: [
                // Logo Icon Monogram
                Container(
                  width: 38,
                  height: 38,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: RegistrationTheme.primaryNavy,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RegistrationTheme.goldPrimary,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: RegistrationTheme.goldPrimary.withValues(alpha: 0.25),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: const ClipOval(
                    child: LogoWidget(fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                // Title and Step indicator
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.createProfile,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: RegistrationTheme.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        RegistrationLocalizer.tr(
                          context,
                          ml: 'കുറിച്ച്യർ മാട്രിമോണി • ഔദ്യോഗിക രജിസ്ട്രേഷൻ',
                          en: 'Kurichiyar Matrimony • Official Registration',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: RegistrationTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                // Language Switcher Button (Top Right Header Action)
                IconButton.filledTonal(
                  onPressed: () => RegistrationLanguageDialog.show(context),
                  icon: const Icon(Icons.language_rounded, size: 20),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundColor: RegistrationTheme.primaryNavy,
                    padding: const EdgeInsets.all(8),
                    minimumSize: const Size(36, 36),
                  ),
                  tooltip: 'Language / ഭാഷ',
                ),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

          // 2. Step Title & Badge Row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Step Pill Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    gradient: RegistrationTheme.navyGradient,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: RegistrationTheme.goldPrimary.withValues(alpha: 0.6),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: RegistrationTheme.goldPrimary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        RegistrationLocalizer.stepProgress(context, currentStep + 1, totalSteps),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                // Percentage badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: RegistrationTheme.goldLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    RegistrationLocalizer.percentDone(context, percentage),
                    style: const TextStyle(
                      color: RegistrationTheme.primaryNavy,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Step Title & Microcopy
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stepTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: RegistrationTheme.primaryNavy,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stepSubtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: RegistrationTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 4. Smooth Animated Progress Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Stack(
              children: [
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
                AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  widthFactor: progress,
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      gradient: RegistrationTheme.goldGradient,
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: [
                        BoxShadow(
                          color: RegistrationTheme.goldPrimary.withValues(alpha: 0.5),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 5. 9-Segment Mini Step Dots Tracker
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              children: List.generate(totalSteps, (index) {
                final isCompleted = index < currentStep;
                final isCurrent = index == currentStep;

                return Expanded(
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(
                      right: index == totalSteps - 1 ? 0 : 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: isCurrent
                          ? RegistrationTheme.primaryNavy
                          : isCompleted
                              ? RegistrationTheme.goldAccent
                              : const Color(0xFFE2E8F0),
                      border: isCurrent
                          ? Border.all(color: RegistrationTheme.goldPrimary, width: 1)
                          : null,
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
