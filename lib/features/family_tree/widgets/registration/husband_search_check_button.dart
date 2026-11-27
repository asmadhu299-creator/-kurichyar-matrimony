import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Search button for checking existing husband profile match in Kudumbamala
class HusbandSearchCheckButton extends StatelessWidget {
  final bool isChecking;
  final VoidCallback onCheck;

  const HusbandSearchCheckButton({
    super.key,
    required this.isChecking,
    required this.onCheck,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        icon: isChecking
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: RegistrationTheme.primaryNavy,
                ),
              )
            : const Icon(
                Icons.search,
                size: 18,
                color: RegistrationTheme.primaryNavy,
              ),
        label: const Text(
          'ഭർത്താവിന്റെ പ്രൊഫൈൽ ഉണ്ടോ എന്ന് പരിശോധിക്കുക',
          style: TextStyle(
            fontSize: 13,
            color: RegistrationTheme.primaryNavy,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: isChecking ? null : onCheck,
      ),
    );
  }
}

