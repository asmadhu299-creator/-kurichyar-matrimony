import 'package:flutter/material.dart';

/// Exact Malayalam copy & structured sections for the waiting-screen consent notice card.
class WaitingConsentNoticeContent extends StatelessWidget {
  const WaitingConsentNoticeContent({super.key});

  static const String titleText = 'പ്രൊഫൈൽ പരിശോധന പുരോഗമിക്കുന്നു';
  static const String mainMessage =
      'ഇതൊരു പ്ലാറ്റ്‌ഫോം മാത്രമാണ് — അനുയോജ്യമായ പങ്കാളിയെ കണ്ടെത്താൻ നിങ്ങളെ സഹായിക്കുന്ന ഒരു വേദി.';
  static const String highlightNote =
      'വീട്ടുകാരോട് പറഞ്ഞ്, പരസ്പരം സംസാരിച്ച്, കാര്യങ്ങൾ നേരിട്ട് ഉറപ്പിക്കേണ്ടത് നിങ്ങളാണ്.';
  static const List<String> points = [
    '1. അനുയോജ്യമായ പ്രൊഫൈലുകൾ കണ്ടെത്താനും ബന്ധപ്പെടാനും ഈ പ്ലാറ്റ്‌ഫോം സഹായിക്കുന്നു.',
    '2. കുടുംബാംഗങ്ങളുമായി തുറന്നു സംസാരിക്കുക, വീട്ടുകാരെ അറിയിക്കുക, ആവശ്യമായ പരിശോധനകൾക്ക് ശേഷം തീരുമാനം ഉറപ്പിക്കുക — ഇതെല്ലാം നിങ്ങളുടെയും കുടുംബത്തിന്റെയും തീരുമാനമാണ്.',
    '3. പ്രൊഫൈൽ പരിശോധന പൂർത്തിയാകുന്നതുവരെ ദയവായി കാത്തിരിക്കുക.',
  ];
  static const String consentLabel =
      'മുകളിൽ നൽകിയിരിക്കുന്ന വിവരങ്ങൾ ഞാൻ വായിച്ച് മനസ്സിലാക്കി (ടിക്ക് ചെയ്താൽ ഈ അറിയിപ്പ് മറയും)';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFFE0E7FF),
              child: Icon(Icons.info_outline_rounded, color: Color(0xFF1E3A8A), size: 20),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                titleText,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          mainMessage,
          style: TextStyle(fontSize: 13.5, color: Color(0xFF334155), height: 1.45, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFB923C), width: 1.2),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.priority_high_rounded, color: Color(0xFFC2410C), size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  highlightNote,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF9A3412),
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final item in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              item,
              style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), height: 1.45),
            ),
          ),
      ],
    );
  }
}
