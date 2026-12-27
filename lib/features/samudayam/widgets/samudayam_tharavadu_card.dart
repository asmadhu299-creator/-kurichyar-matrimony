import 'package:flutter/material.dart';
import 'samudayam_tts_service.dart';

/// Card item for Section 2: Tharavadu directory preview.
/// Features a Speaker icon button DIRECTLY ABOVE each tharavadu name to speak it aloud via TTS.
class SamudayamTharavaduCard extends StatelessWidget {
  final Map<String, dynamic> clanData;
  final VoidCallback onStateChanged;

  const SamudayamTharavaduCard({
    super.key,
    required this.clanData,
    required this.onStateChanged,
  });

  @override
  Widget build(BuildContext context) {
    final nameMl = (clanData['name_ml'] ?? clanData['name'] ?? '').toString().trim();
    final nameEn = (clanData['name'] ?? clanData['name_en'] ?? '').toString().trim();
    final subName = (clanData['sub_name'] ?? clanData['subName'] ?? '').toString().trim();
    final type = (clanData['type'] ?? '').toString().toUpperCase();

    final bool isPanthi = type == 'PANDI' || (clanData['clanGroup'] ?? '').toString().contains('പന്തി');
    final String groupLabel = isPanthi ? 'പന്തി' : 'ബന്ധു';
    final Color groupColor = isPanthi ? const Color(0xFF16A34A) : const Color(0xFFD97706);

    final bool isSpeaking = SamudayamTtsService.instance.currentlySpeakingName == nameMl;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSpeaking ? groupColor : const Color(0xFFE2E8F0), width: isSpeaking ? 1.8 : 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Speaker icon button DIRECTLY ABOVE tharavadu name
          IconButton(
            icon: Icon(
              isSpeaking ? Icons.volume_up_rounded : Icons.volume_mute_rounded,
              color: isSpeaking ? groupColor : const Color(0xFF000080),
              size: 22,
            ),
            tooltip: 'പേര് ഉച്ചരിക്കുക (TTS)',
            onPressed: () => SamudayamTtsService.instance.speakTharavaduName(nameMl, onStateChanged),
          ),
          Text(
            nameMl,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          if (nameEn.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              nameEn,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: groupColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: groupColor.withValues(alpha: 0.5)),
            ),
            child: Text(
              groupLabel,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: groupColor),
            ),
          ),
          if (subName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'ശാഖ: $subName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Color(0xFF475569)),
            ),
          ],
        ],
      ),
    );
  }
}
