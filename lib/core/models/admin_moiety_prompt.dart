/// Represents a single voice prompt & dialogue entry configured in the Admin database.
class AdminMoietyPrompt {
  final String id;
  final String text; // Malayalam dialogue text / subtitle
  final String? audioUrl; // Remote audio URL (HTTPS only for http client), or null if TTS
  final bool isMatch; // true: Yes Match, false: No Match
  final bool isActive;
  final String source; // Firestore collection / document source

  const AdminMoietyPrompt({
    required this.id,
    required this.text,
    this.audioUrl,
    required this.isMatch,
    this.isActive = true,
    this.source = 'firestore',
  });

  factory AdminMoietyPrompt.fromMap(
    String docId,
    Map<String, dynamic> data, {
    String source = 'firestore',
    bool? forcedMatch,
  }) {
    final text = (data['text'] ??
            data['dialogue'] ??
            data['prompt'] ??
            data['dialogue_text'] ??
            data['text_ml'] ??
            data['malayalam_text'] ??
            data['title'] ??
            data['message'] ??
            data['subtitle'] ??
            '')
        .toString()
        .trim();

    final rawUrl = (data['audio_url'] ??
            data['audioUrl'] ??
            data['url'] ??
            data['voice_url'] ??
            data['sound_url'])
        ?.toString()
        .trim();

    final audioUrl = (rawUrl != null &&
            rawUrl.isNotEmpty &&
            (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')))
        ? rawUrl
        : null;

    bool isMatch = true;
    if (forcedMatch != null) {
      isMatch = forcedMatch;
    } else if (data.containsKey('is_match')) {
      final val = data['is_match'];
      isMatch = val is bool ? val : val.toString().toLowerCase() == 'true';
    } else {
      final rawType = (data['type'] ??
              data['category'] ??
              data['match_type'] ??
              data['result_type'] ??
              'yes')
          .toString()
          .trim()
          .toLowerCase();

      final isNoMatch = rawType.contains('no') ||
          rawType.contains('mismatch') ||
          rawType.contains('incompatible') ||
          rawType.contains('fail') ||
          rawType.contains('restriction') ||
          rawType == 'false';

      isMatch = !isNoMatch;
    }

    // Safety guard ensuring positive vs negative text phrases never invert
    final lowerText = text.toLowerCase();
    if (forcedMatch == null && !data.containsKey('is_match')) {
      if (lowerText.contains('ക്ഷമിക്കണം') ||
          lowerText.contains('നോ മാച്ച്') ||
          lowerText.contains('നിഷിദ്ധം') ||
          lowerText.contains('പൊരുത്തക്കേട്') ||
          lowerText.contains('അനുവദനീയമല്ല') ||
          lowerText.contains('ശരിയാകില്ല') ||
          lowerText.contains('വിലക്കു') ||
          lowerText.contains('പൊരുത്തമില്ല')) {
        isMatch = false;
      } else if (lowerText.contains('സന്തോഷവാർത്ത') ||
          lowerText.contains('യെസ് മാച്ച്') ||
          lowerText.contains('ധൈര്യമായി') ||
          lowerText.contains('പൊരുത്തമുണ്ട്') ||
          lowerText.contains('അനുമതിയുണ്ട്') ||
          lowerText.contains('ഗ്രീൻ സിഗ്നൽ')) {
        isMatch = true;
      }
    }

    final activeVal = data['is_active'] ?? data['isActive'] ?? data['active'] ?? data['enabled'];
    final isActive = activeVal == null || activeVal == true || activeVal.toString().toLowerCase() == 'true';

    return AdminMoietyPrompt(
      id: docId,
      text: text,
      audioUrl: audioUrl,
      isMatch: isMatch,
      isActive: isActive,
      source: source,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'audio_url': audioUrl,
      'is_match': isMatch,
      'is_active': isActive,
      'source': source,
    };
  }

  @override
  String toString() =>
      'AdminMoietyPrompt(id: $id, isMatch: $isMatch, text: "$text", audioUrl: $audioUrl, source: $source)';
}
