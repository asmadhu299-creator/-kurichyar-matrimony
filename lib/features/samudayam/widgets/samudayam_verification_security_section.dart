import 'package:flutter/material.dart';

/// Section 8: Profile Verification & Security Policy (പ്രൊഫൈൽ വെരിഫിക്കേഷൻ & സുരക്ഷ).
class SamudayamVerificationSecuritySection extends StatelessWidget {
  const SamudayamVerificationSecuritySection({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.verified_user_rounded, color: Color(0xFF059669), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '8. പ്രൊഫൈൽ വെരിഫിക്കേഷൻ & സുരക്ഷ',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'വ്യാജ പ്രൊഫൈലുകൾ തടയുന്നതിനുള്ള നിയമങ്ങൾ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'കുറിച്യർ മാട്രിമോണിയിൽ രജിസ്റ്റർ ചെയ്യുന്ന എല്ലാ പ്രൊഫൈലുകളും അഡ്മിൻ നേരിട്ട് പരിശോധിച്ച് വേരിഫൈ ചെയ്യും. ഫോൺ നമ്പറോ വിവരങ്ങളോ മറ്റുള്ളവർക്ക് കൈമാറില്ല. എന്തെങ്കിലും വ്യാജ വിവരങ്ങൾ ശ്രദ്ധയിൽപ്പെട്ടാൽ ഉടൻ അഡ്മിനെ അറിയിക്കുക.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4),
          ),
        ],
      ),
    );
  }
}
