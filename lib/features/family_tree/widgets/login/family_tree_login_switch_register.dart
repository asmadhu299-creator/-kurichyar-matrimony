import 'package:flutter/material.dart';

/// Prompt card inviting users to register if they haven't joined yet
class FamilyTreeLoginSwitchRegister extends StatelessWidget {
  final VoidCallback onSwitchToRegister;

  const FamilyTreeLoginSwitchRegister({
    super.key,
    required this.onSwitchToRegister,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF000080).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF000080).withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        children: [
          const Text(
            'പുതിയ കുടുംബാംഗമാണോ?',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFF000080),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'ഇതുവരെ കുടുംബമാലയിൽ ചേർന്നിട്ടില്ലെങ്കിൽ രജിസ്റ്റർ ചെയ്യുക',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF4B5563)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onSwitchToRegister,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
            label: const Text(
              'കുടുംബമാല രജിസ്ട്രേഷൻ (Register Now)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF000080),
              side: const BorderSide(color: Color(0xFF000080), width: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
