import 'package:flutter/material.dart';

/// Alert box displayed when registration is mandatory for accessing the application
class RegistrationMandatoryAlert extends StatelessWidget {
  final String? alertMessage;

  const RegistrationMandatoryAlert({
    super.key,
    this.alertMessage,
  });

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
          const Icon(
            Icons.shield_outlined,
            color: Color(0xFFDC2626),
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'രജിസ്ട്രേഷൻ നിർബന്ധമാണ് (Registration Required)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF991B1B),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  alertMessage ??
                      'പുതിയ ഉപയോക്താക്കൾക്ക് ആപ്പിലേക്ക് നേരിട്ട് പ്രവേശിക്കാൻ കഴിയില്ല. ദയവായി താഴെ പറയുന്ന മൂന്ന് രജിസ്ട്രേഷനുകളിൽ ഒന്ന് പൂർത്തിയാക്കുക.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB91C1C),
                    height: 1.35,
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

