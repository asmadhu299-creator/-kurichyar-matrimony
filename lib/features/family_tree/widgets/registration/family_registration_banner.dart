import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'package:kurichiyar_matrimony/core/widgets/logo_widget.dart';

/// Top branding and rejection notice banner for Family Registration
class FamilyRegistrationBanner extends StatelessWidget {
  final String? rejectionReason;

  const FamilyRegistrationBanner({
    super.key,
    this.rejectionReason,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: RegistrationTheme.cardRadius,
            border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
            boxShadow: RegistrationTheme.floatingCardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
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
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'കുടുംബമാല രജിസ്ട്രേഷൻ',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: RegistrationTheme.primaryNavy,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      '57 പാരമ്പര്യ തറവാടുകളിലെയും വംശാവലി രേഖപ്പെടുത്തൽ',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: RegistrationTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: RegistrationTheme.goldLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: RegistrationTheme.goldPrimary.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'Heritage',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: RegistrationTheme.primaryNavy,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (rejectionReason != null && rejectionReason!.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'തിരുത്തലുകൾ ആവശ്യമുണ്ട്: $rejectionReason',
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

