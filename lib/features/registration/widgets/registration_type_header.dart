import 'package:flutter/material.dart';
import '../theme/registration_theme.dart';
import '../../../core/widgets/logo_widget.dart';
import 'registration_option_card.dart';

/// Header section with heritage logo, title, and connected Google account pill
class RegistrationTypeHeader extends StatelessWidget {
  final String? email;

  const RegistrationTypeHeader({
    super.key,
    this.email,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Heritage Header Logo
        Center(
          child: Container(
            width: 72,
            height: 72,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: RegistrationTheme.primaryNavy,
              shape: BoxShape.circle,
              border: Border.all(
                color: RegistrationTheme.goldPrimary,
                width: 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: RegistrationTheme.goldPrimary.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const ClipOval(
              child: LogoWidget(fit: BoxFit.cover),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Title
        Text(
          'രജിസ്ട്രേഷൻ തിരഞ്ഞെടുക്കുക',
          textAlign: TextAlign.center,
          style: RegistrationOptionCard.font(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Select Registration Type to Continue',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 16),

        // Google Account Connected Pill (if authenticated)
        if (email != null && email!.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF4285F4),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ബന്ധിപ്പിച്ച അക്കൗണ്ട്: $email',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF16A34A),
                  size: 16,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

