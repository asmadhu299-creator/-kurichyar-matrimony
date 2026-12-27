import 'package:flutter/material.dart';

/// Section 1: Community Announcements & Public Meetings (അറിയിപ്പുകളും പൊതുയോഗങ്ങളും).
class SamudayamHeaderCard extends StatelessWidget {
  const SamudayamHeaderCard({super.key});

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
                  color: const Color(0xFF000080).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.campaign_rounded, color: Color(0xFF000080), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1. അറിയിപ്പുകളും പൊതുയോഗങ്ങളും',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'സമുദായ പൊതുസഭകളും യോഗവിവരങ്ങളും',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _meetingTile(
            title: 'കുറിച്യർ സമുദായ വാർഷിക മഹാസഭ',
            dateLocation: 'തീയതി: മെയ് 15, 2025 • സ്ഥലം: മാനന്തവാടി ടൗൺ ഹാൾ',
            desc: 'തറവാട് കസ്റ്റോഡിയൻമാരുടെയും സമുദായാംഗങ്ങളുടെയും വാർഷിക സമ്മേളനവും കുടുംബസംഗമവും.',
          ),
          const SizedBox(height: 8),
          _meetingTile(
            title: 'മേഖലാ തല തറവാട് കൗൺസിൽ യോഗം',
            dateLocation: 'തീയതി: ഏപ്രിൽ 10, 2025 • സ്ഥലം: സുൽത്താൻ ബത്തേരി',
            desc: 'പന്തി-ബന്ധു തറവാട് രജിസ്ട്രേഷൻ കാര്യങ്ങളും എഐ വിവരശേഖരണവും സംബന്ധിച്ച കൂടിയാലോചന.',
          ),
        ],
      ),
    );
  }

  Widget _meetingTile({required String title, required String dateLocation, required String desc}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
          const SizedBox(height: 4),
          Text(dateLocation, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF000080))),
          const SizedBox(height: 4),
          Text(desc, style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.3)),
        ],
      ),
    );
  }
}
