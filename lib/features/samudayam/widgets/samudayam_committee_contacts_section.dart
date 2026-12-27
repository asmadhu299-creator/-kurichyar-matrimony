import 'package:flutter/material.dart';
import '../../../core/services/support_contact_service.dart';

/// Section 7: Committee & Office Bearers (കമ്മിറ്റി & ഭാരവാഹികൾ).
class SamudayamCommitteeContactsSection extends StatelessWidget {
  const SamudayamCommitteeContactsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final contact = SupportContactService.instance.current;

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
                  color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.people_alt_rounded, color: Color(0xFF2563EB), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '7. കമ്മിറ്റി & ഭാരവാഹികൾ',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      'ഔദ്യോഗിക വിലാസവും ഹെൽപ്പ് ലൈനും',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _contactRow(Icons.phone_rounded, 'സപ്പോർട്ട് ഫോൺ', contact.phone),
          const SizedBox(height: 6),
          _contactRow(Icons.email_rounded, 'സപ്പോർട്ട് ഇമെയിൽ', contact.email),
          const SizedBox(height: 6),
          _contactRow(Icons.language_rounded, 'ഔദ്യോഗിക വെബ്സൈറ്റ്', contact.websiteDisplay),
          const SizedBox(height: 6),
          _contactRow(Icons.access_time_filled_rounded, 'പ്രവർത്തന സമയം', 'രാവിലെ 9:00 - വൈകുന്നേരം 7:00'),
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF2563EB)),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
        Expanded(
          child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)), overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
