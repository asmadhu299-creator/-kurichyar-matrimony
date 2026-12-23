import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Alert box displayed when registration is mandatory for accessing the app.
class RegistrationMandatoryAlert extends StatelessWidget {
  final String? alertMessage;
  const RegistrationMandatoryAlert({super.key, this.alertMessage});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: Color(0xFFDC2626), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.of(context, 'regRequiredTitle'),
                  style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  alertMessage ?? AppStrings.of(context, 'regRequiredDesc'),
                  style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C), height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
