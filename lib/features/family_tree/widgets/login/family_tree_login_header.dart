import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Top branding header card for Family Tree Login
class FamilyTreeLoginHeader extends StatelessWidget {
  const FamilyTreeLoginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: RegistrationTheme.cardRadius,
        border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
        boxShadow: RegistrationTheme.floatingCardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF000080), Color(0xFF1E3A8A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.account_tree_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'കുടുംബമാല ലോഗിൻ',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF000080),
                    letterSpacing: -0.2,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'ഇമെയിൽ OTP വഴി നേരിട്ട് കുടുംബവൃക്ഷത്തിലേക്ക് പ്രവേശിക്കാം',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
