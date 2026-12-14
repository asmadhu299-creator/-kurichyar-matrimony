import 'package:flutter/material.dart';

/// Top highlight banner for the ₹100 6-month profile hide Cashfree bottom sheet.
class ProfilePrivacyPlanBanner extends StatelessWidget {
  final double amount;
  final int durationMonths;

  const ProfilePrivacyPlanBanner({
    super.key,
    required this.amount,
    this.durationMonths = 6,
  });

  @override
  Widget build(BuildContext context) {
    final fee = amount.toInt();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEEF2FF), Color(0xFFF8FAFC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF93C5FD), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF000080),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded, color: Colors.white, size: 15),
                    const SizedBox(width: 6),
                    Text(
                      '$durationMonths മാസം കാലയളവ്',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'കാലാവധി: $durationMonths മാസം (₹$fee — $durationMonths മാസത്തേക്ക്)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.visibility_off_rounded,
                  color: Color(0xFF000080),
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$durationMonths മാസത്തേക്ക് നിങ്ങളെ ആരും കാണില്ല; നിങ്ങൾക്ക് എല്ലാവരെയും കാണാം.',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$durationMonths മാസം കാലയളവിൽ നിങ്ങളുടെ പ്രൊഫൈൽ മറ്റുള്ളവർക്ക് കാണില്ല, '
            'നിങ്ങൾക്ക് എല്ലാവരെയും കാണാൻ കഴിയും; $durationMonths മാസം കഴിഞ്ഞാൽ ലോക്ക് ഓട്ടോമാറ്റിക്കായി ഒഴിവാകും.',
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF334155),
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
