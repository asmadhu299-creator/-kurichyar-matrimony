import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/tharavadu_speaker_button.dart';

/// 3-column grid of tharavadus with TTS speaker icon DIRECTLY ABOVE each name.
class CommunityTharavaduGrid extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final bool isMl;

  const CommunityTharavaduGrid({
    super.key,
    required this.items,
    required this.isMl,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.92,
      ),
      itemCount: items.length,
      itemBuilder: (context, idx) {
        final t = items[idx];
        final id = t['id'] ?? (idx + 1);
        final nameMl = (t['name_ml'] ?? '').toString();
        final nameEn = (t['name'] ?? '').toString();
        final label = isMl && nameMl.isNotEmpty ? nameMl : nameEn;
        final isPandi = (t['type'] ?? '').toString().toUpperCase() == 'PANDI';
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppStrings.of(context, 'commLoginForProfiles'))),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: isPandi ? const Color(0xFFFFFBEB) : const Color(0xFFF0FDFA),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isPandi ? const Color(0xFFFCD34D) : const Color(0xFF5EEAD4),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TharavaduSpeakerButton(
                  speakKey: 'comm_$id',
                  textMl: nameMl.isNotEmpty ? nameMl : nameEn,
                  iconSize: 19,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
