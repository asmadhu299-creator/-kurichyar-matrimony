import 'package:flutter/material.dart';
import '../../../core/config/admin_config.dart';
import '../../public/widgets/portal_qr_badge.dart';

/// Section 10: App Install & QR Share Card (`https://kurichya-matrimony.web.app` + `PortalQrBadge`).
class SamudayamQrShareSection extends StatelessWidget {
  const SamudayamQrShareSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF000080),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.qr_code_2_rounded, color: Colors.amberAccent, size: 24),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '10. ആപ്പ് ഇൻസ്റ്റാൾ & QR കാർഡ്',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Text(
                      'കുടുംബാംഗങ്ങൾക്ക് ആപ്പ് പങ്കുവെക്കൂ',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const PortalQrBadge(size: 112),
          const SizedBox(height: 10),
          SelectableText(
            AdminConfig.websiteUrl,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amberAccent),
          ),
          const SizedBox(height: 4),
          const Text(
            'മുകളിലെ QR കോഡ് സ്കാൻ ചെയ്തും വെബ് ലിങ്ക് വഴിയും ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്യാം',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
