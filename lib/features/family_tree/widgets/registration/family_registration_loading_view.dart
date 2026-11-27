import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Loading indicator view for Family Tree registration actions
class FamilyRegistrationLoadingView extends StatelessWidget {
  final String title;
  final String? subtitle;

  const FamilyRegistrationLoadingView({
    super.key,
    required this.title,
    this.subtitle,
  });

  factory FamilyRegistrationLoadingView.fetchingData() {
    return const FamilyRegistrationLoadingView(
      title: 'മാട്രിമോണി വിവരങ്ങൾ ശേഖരിക്കുന്നു...',
      subtitle: 'ദയവായി അല്പം കാത്തിരിക്കൂ',
    );
  }

  factory FamilyRegistrationLoadingView.submitting() {
    return const FamilyRegistrationLoadingView(
      title: 'രജിസ്ട്രേഷൻ സമർപ്പിക്കുന്നു...',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: RegistrationTheme.primaryNavy),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: RegistrationTheme.primaryNavy,
              fontSize: 15,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 12,
                color: RegistrationTheme.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

