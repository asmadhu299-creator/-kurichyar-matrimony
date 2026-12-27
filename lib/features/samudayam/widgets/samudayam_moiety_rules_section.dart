import 'package:flutter/material.dart';
import '../../moiety_checker/checker_screen.dart';

/// Section 3: Moiety Rules & Lineage Guide + direct link to existing MoietyCheckerScreen.
class SamudayamMoietyRulesSection extends StatelessWidget {
  const SamudayamMoietyRulesSection({super.key});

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
                  color: const Color(0xFFD97706).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.favorite_rounded, color: Color(0xFFD97706), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '3. പൊരുത്തം (Moiety) നിയമങ്ങൾ',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'ആചാരപരമായ വിവാഹ പൊരുത്ത മാർഗ്ഗരേഖ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'കുറിച്യർ ആചാരപ്രകാരം അമ്മയുടെ തറവാടാണ് വിവാഹ പൊരുത്തത്തിന് അടിസ്ഥാനം. 57 തറവാടുകൾ പന്തി (Group A), ബന്ധു (Group B) എന്നിങ്ങനെ വിഭജിച്ചിരിക്കുന്നു. വിപരീത കൂട്ടങ്ങൾ തമ്മിൽ (പന്തി ↔ ബന്ധു) മാത്രമേ വിവാഹബന്ധം അനുവദനീയമുള്ളൂ.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MoietyCheckerScreen()),
                );
              },
              icon: const Icon(Icons.favorite_border_rounded, size: 18),
              label: const Text('പൊരുത്ത പരിശോധന തുറക്കുക (Moiety Checker)'),
            ),
          ),
        ],
      ),
    );
  }
}
