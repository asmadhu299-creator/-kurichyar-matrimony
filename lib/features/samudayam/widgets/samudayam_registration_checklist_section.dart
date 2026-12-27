import 'package:flutter/material.dart';

/// Section 5: Registration Guide & Checklist (രജിസ്ട്രേഷൻ ഗൈഡ് & ചെക്ക്‌ലിസ്റ്റ്).
class SamudayamRegistrationChecklistSection extends StatelessWidget {
  const SamudayamRegistrationChecklistSection({super.key});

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
                  color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.fact_check_rounded, color: Color(0xFF0284C7), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '5. രജിസ്ട്രേഷൻ ഗൈഡ് & ചെക്ക്‌ലിസ്റ്റ്',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'പ്രൊഫൈൽ പൂർത്തിയാക്കാൻ ആവശ്യമായ വിവരങ്ങൾ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _checkItem('സാധുവായ ഇമെയിൽ വിലാസവും ലോഗിനും'),
          _checkItem('അമ്മയുടെയും അച്ഛന്റെയും തറവാട് പേരുകൾ'),
          _checkItem('ജനനത്തീയതി & വിദ്യാഭ്യാസ വിവരങ്ങൾ'),
          _checkItem('വ്യക്തമായ പ്രൊഫൈൽ ഫോട്ടോ'),
          _checkItem('തിരിച്ചറിയൽ രേഖ (ID Proof / Aadhaar) അപ്‌ലോഡ്'),
        ],
      ),
    );
  }

  Widget _checkItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
          ),
        ],
      ),
    );
  }
}
