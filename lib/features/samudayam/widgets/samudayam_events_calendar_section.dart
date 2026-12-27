import 'package:flutter/material.dart';

/// Section 6: Ceremonies & Calendar (ചടങ്ങുകളും കലണ്ടറും).
class SamudayamEventsCalendarSection extends StatelessWidget {
  const SamudayamEventsCalendarSection({super.key});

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
                  color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.calendar_month_rounded, color: Color(0xFFDC2626), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '6. ചടങ്ങുകളും കലണ്ടറും',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'വരാനിരിക്കുന്ന സാംസ്കാരിക പരിപാടികൾ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _eventItem('വയനാട് സമുദായ കലോത്സവം', 'തീയതി: മാർച്ച് 28, 2025 • കൽപ്പറ്റ'),
          const SizedBox(height: 6),
          _eventItem('തറവാട് കസ്റ്റോഡിയൻ സ്മരണാഞ്ജലി', 'തീയതി: ഏപ്രിൽ 20, 2025 • മാനന്തവാടി'),
        ],
      ),
    );
  }

  Widget _eventItem(String title, String date) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_note_rounded, color: Color(0xFFDC2626), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF991B1B))),
                Text(date, style: const TextStyle(fontSize: 11.5, color: Color(0xFFB91C1C))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
