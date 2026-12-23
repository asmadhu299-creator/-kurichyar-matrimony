import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/logo_widget.dart';
import '../theme/registration_theme.dart';
import 'registration_option_card.dart';

/// Header section with heritage logo, localized title, and connected account pill.
class RegistrationTypeHeader extends StatelessWidget {
  final String? email;
  const RegistrationTypeHeader({super.key, this.email});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72, height: 72, padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: RegistrationTheme.primaryNavy,
              shape: BoxShape.circle,
              border: Border.all(color: RegistrationTheme.goldPrimary, width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: RegistrationTheme.goldPrimary.withValues(alpha: 0.25),
                  blurRadius: 10, offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const ClipOval(child: LogoWidget(fit: BoxFit.cover)),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          AppStrings.of(context, 'chooseRegistrationTitle'),
          textAlign: TextAlign.center,
          style: RegistrationOptionCard.font(
            fontSize: 21, fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A), height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppStrings.of(context, 'chooseRegistrationSub'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 16),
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
                const Icon(Icons.verified_user_outlined, color: Color(0xFF16A34A), size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppStrings.of(context, 'connectedAccount', args: {'email': email!}),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 16),
              ],
            ),
          ),
      ],
    );
  }
}
