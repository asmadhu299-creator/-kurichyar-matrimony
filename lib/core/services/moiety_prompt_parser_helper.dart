import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/admin_moiety_prompt.dart';

/// Helper class to extract AdminMoietyPrompt objects from various Firestore collection structures.
class MoietyPromptParserHelper {
  MoietyPromptParserHelper._();

  /// Parses list of QueryDocumentSnapshots into AdminMoietyPrompt objects.
  static List<AdminMoietyPrompt> parseQueryDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    required String source,
    bool? forcedMatch,
  }) {
    final List<AdminMoietyPrompt> list = [];
    for (final doc in docs) {
      final prompt = AdminMoietyPrompt.fromMap(
        doc.id,
        doc.data(),
        source: source,
        forcedMatch: forcedMatch,
      );
      if (prompt.isActive && prompt.text.isNotEmpty) {
        list.add(prompt);
      }
    }
    return list;
  }

  /// Extracts prompts from app_settings/moiety_voices document (20 Yes Match and 20 No Match lines).
  static void extractFromAppSettingsMap(
    String parentId,
    Map<String, dynamic> data,
    List<AdminMoietyPrompt> output,
  ) {
    void processList(dynamic list, {required bool isMatch}) {
      if (list is List) {
        for (int i = 0; i < list.length; i++) {
          final item = list[i]?.toString().trim();
          if (item != null && item.isNotEmpty) {
            output.add(AdminMoietyPrompt(
              id: '${parentId}_${isMatch ? "yes" : "no"}_$i',
              text: item,
              audioUrl: null,
              isMatch: isMatch,
              source: 'app_settings/moiety_voices',
            ));
          }
        }
      }
    }

    processList(data['match_voices'] ?? data['yes_voices'], isMatch: true);
    processList(data['no_match_voices'] ?? data['no_voices'], isMatch: false);
  }

  /// Extracts prompts from system_config config map structure.
  static void extractFromConfigMap(
    String parentId,
    Map<String, dynamic> data,
    List<AdminMoietyPrompt> output,
  ) {
    void processList(dynamic list, {bool? forcedMatch}) {
      if (list is List) {
        for (int i = 0; i < list.length; i++) {
          final item = list[i];
          if (item is Map<String, dynamic>) {
            final prompt = AdminMoietyPrompt.fromMap(
              '${parentId}_item_$i',
              item,
              source: 'system_config',
              forcedMatch: forcedMatch,
            );
            if (prompt.isActive && prompt.text.isNotEmpty) {
              output.add(prompt);
            }
          } else if (item is String && item.trim().isNotEmpty) {
            output.add(AdminMoietyPrompt(
              id: '${parentId}_item_$i',
              text: item.trim(),
              audioUrl: null,
              isMatch: forcedMatch ?? true,
              source: 'system_config',
            ));
          }
        }
      }
    }

    processList(data['yes_matches'] ?? data['yes_prompts'] ?? data['yes_dialogues'], forcedMatch: true);
    processList(data['no_matches'] ?? data['no_prompts'] ?? data['no_dialogues'], forcedMatch: false);
    processList(data['dialogues'] ?? data['prompts'] ?? data['items']);
  }
}
