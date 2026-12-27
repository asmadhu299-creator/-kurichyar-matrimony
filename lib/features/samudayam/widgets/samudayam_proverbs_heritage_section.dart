import 'package:flutter/material.dart';

/// Section 4: Community Proverbs & Cultural Heritage Notes (സമുദായ പഴഞ്ചൊല്ലുകളും പൈതൃകവും).
class SamudayamProverbsHeritageSection extends StatelessWidget {
  const SamudayamProverbsHeritageSection({super.key});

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
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7C3AED), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '4. സമുദായ പഴഞ്ചൊല്ലുകളും പൈതൃകവും',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'പാരമ്പര്യവും സംസ്കാര കുറിപ്പുകളും',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _proverbTile('തറവാട് മഹിമ', 'അമ്മ വഴി മാഹാത്മ്യം, പന്തി-ബന്ധു മാഹാത്മ്യം.'),
          const SizedBox(height: 8),
          _proverbTile('വംശ മാഹാത്മ്യം', 'വിപരീത കൂട്ട ബന്ധം വംശ വർദ്ധനവിന് ആധാരം.'),
          const SizedBox(height: 8),
          _proverbTile('സമുദായ ഐക്യം', 'മൂപ്പൻ വചനവും തറവാട് നിയമവും ഒന്നാണ്.'),
        ],
      ),
    );
  }

  Widget _proverbTile(String title, String quote) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote_rounded, color: Color(0xFF7C3AED), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                const SizedBox(height: 2),
                Text(quote, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Color(0xFF475569))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
