import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Reusable gender toggle (Male / Female) in Family Registration
class FamilyGenderToggle extends StatelessWidget {
  final String selectedGender;
  final ValueChanged<String> onChanged;

  const FamilyGenderToggle({
    super.key,
    required this.selectedGender,
    required this.onChanged,
  });

  bool get isFemale => selectedGender == 'Female';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RegistrationTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ലിംഗം (Gender)',
            style: TextStyle(
              fontSize: 12.5,
              color: RegistrationTheme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => onChanged('Male'),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: !isFemale
                          ? RegistrationTheme.primaryNavy
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: !isFemale
                            ? RegistrationTheme.primaryNavy
                            : RegistrationTheme.cardBorder,
                      ),
                      boxShadow: !isFemale
                          ? [
                              BoxShadow(
                                color: RegistrationTheme.primaryNavy
                                    .withValues(alpha: 0.25),
                                blurRadius: 6,
                              )
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.male_rounded,
                          size: 18,
                          color: !isFemale
                              ? RegistrationTheme.goldPrimary
                              : RegistrationTheme.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'പുരുഷൻ (Male)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: !isFemale
                                ? Colors.white
                                : RegistrationTheme.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => onChanged('Female'),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isFemale
                          ? RegistrationTheme.primaryNavy
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isFemale
                            ? RegistrationTheme.primaryNavy
                            : RegistrationTheme.cardBorder,
                      ),
                      boxShadow: isFemale
                          ? [
                              BoxShadow(
                                color: RegistrationTheme.primaryNavy
                                    .withValues(alpha: 0.25),
                                blurRadius: 6,
                              )
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.female_rounded,
                          size: 18,
                          color: isFemale
                              ? RegistrationTheme.goldPrimary
                              : RegistrationTheme.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'സ്ത്രീ (Female)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isFemale
                                ? Colors.white
                                : RegistrationTheme.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

