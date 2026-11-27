import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Reusable toggle switch for deceased family members in Family Registration
class DeceasedMemberToggle extends StatelessWidget {
  final bool isDeceased;
  final ValueChanged<bool> onChanged;
  final String title;
  final String subtitle;
  final String emoji;

  const DeceasedMemberToggle({
    super.key,
    required this.isDeceased,
    required this.onChanged,
    required this.title,
    required this.subtitle,
    this.emoji = '🕊️ ',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDeceased ? const Color(0xFFF1F5F9) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDeceased
              ? const Color(0xFF94A3B8)
              : RegistrationTheme.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Text(isDeceased ? emoji : '👤 ', style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: RegistrationTheme.textDark,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: RegistrationTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: isDeceased,
            activeThumbColor: const Color(0xFF455A64),
            activeTrackColor: const Color(0xFF90A4AE),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

