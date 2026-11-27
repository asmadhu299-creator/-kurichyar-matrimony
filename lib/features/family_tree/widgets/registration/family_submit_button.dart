import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Primary submission button with gradient and gold accent for Family Registration
class FamilySubmitButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onSubmit;

  const FamilySubmitButton({
    super.key,
    required this.isLoading,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RegistrationTheme.navyGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RegistrationTheme.goldPrimary, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: RegistrationTheme.primaryNavy.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: isLoading ? null : onSubmit,
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: RegistrationTheme.goldPrimary,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline_rounded,
                      color: RegistrationTheme.goldPrimary),
                  SizedBox(width: 8),
                  Text(
                    'വിവരങ്ങൾ സമർപ്പിക്കുക',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

