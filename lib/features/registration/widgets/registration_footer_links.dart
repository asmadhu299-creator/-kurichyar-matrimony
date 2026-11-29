import 'package:flutter/material.dart';
import '../services/registration_localizer.dart';

/// Centered footer links for registration screen with single-language localization.
/// Uses Wrap to prevent any horizontal RenderFlex overflow on small screens.
class RegistrationFooterLinks extends StatelessWidget {
  const RegistrationFooterLinks({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: [
        Text(
          RegistrationLocalizer.alreadyHaveAccount(context),
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        GestureDetector(
          onTap: () {
            Navigator.pushNamedAndRemoveUntil(
              context,
              '/login',
              (route) => false,
            );
          },
          child: Text(
            RegistrationLocalizer.logIn(context),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0A1128),
              decoration: TextDecoration.underline,
              decorationColor: Color(0xFFFFD700),
              decorationThickness: 2,
            ),
          ),
        ),
        const Text(
          '•',
          style: TextStyle(color: Color(0xFF94A3B8), fontWeight: FontWeight.bold),
        ),
        GestureDetector(
          onTap: () {
            Navigator.pushNamedAndRemoveUntil(
              context,
              '/guest',
              (route) => false,
            );
          },
          child: Text(
            RegistrationLocalizer.guestPage(context),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF000080),
              decoration: TextDecoration.underline,
              decorationColor: Color(0xFF000080),
              decorationThickness: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
