const fs = require('fs');

const path = 'lib/core/utils/gemini_helper.dart';
let code = fs.readFileSync(path, 'utf8');

// Add import
if (!code.includes("import '../../firebase_options.dart';")) {
  code = code.replace(
    "import 'package:flutter_dotenv/flutter_dotenv.dart';",
    "import 'package:flutter_dotenv/flutter_dotenv.dart';\nimport '../../firebase_options.dart';"
  );
}

// Update _apiKey
const oldKey = "  static String get _apiKey => dotenv.env['GEMINI_API_KEY'] ?? '';";
const newKey = `  static String get _apiKey {
    final envKey = dotenv.env['GEMINI_API_KEY']?.trim();
    if (envKey != null && envKey.isNotEmpty) return envKey;
    return DefaultFirebaseOptions.currentPlatform.apiKey;
  }`;
code = code.replace(oldKey, newKey);

// Update transcribeMalayalamAudio
const targetOldStt = `  static Future<String?> transcribeMalayalamAudio(
    Uint8List audioBytes, {
    String mimeType = 'audio/mp4',
  }) async {
    if (_apiKey.isEmpty) {
      debugPrint('GeminiHelper: GEMINI_API_KEY not set in .env');
      return null;
    }
    try {
      final uri = Uri.parse('$_baseUrl?key=$_apiKey');
      final base64Audio = base64Encode(audioBytes);
      final Map<String, dynamic> bodyMap = {
        'contents': [
          {
            'parts': [
              {
                'inline_data': {
                  'mime_type': mimeType,
                  'data': base64Audio,
                },
              },
              {
                'text':
                    'Listen carefully to this voice recording and transcribe it accurately into natural Malayalam text (മലയാളം ലിപിയിൽ മാത്രം). Output ONLY the transcribed Malayalam words, without any timestamps, English translations, or quotes.',
              },
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.2,
          'maxOutputTokens': 300,
        },
      };

      final body = jsonEncode(bodyMap);
      final response = await http
          .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final text = json['candidates']?[0]?['content']?['parts']?[0]?['text']
            as String?;
        return text?.trim();
      } else {
        debugPrint(
          'Gemini audio transcription error \${response.statusCode}: \${response.body}',
        );
        return null;
      }
    } catch (e) {
      debugPrint('GeminiHelper audio transcription error: $e');
      return null;
    }
  }`;

const newStt = `  static Future<String?> transcribeMalayalamAudio(
    Uint8List audioBytes, {
    String mimeType = 'audio/mp4',
  }) async {
    final key = _apiKey;
    if (key.isEmpty) {
      debugPrint('GeminiHelper: No API key available for audio transcription');
      return null;
    }

    const promptText =
        'You are an expert speech recognition model for the Malayalam language (മലയാളം ഭാഷാ സ്പീച്ച്-ടു-ടെക്സ്റ്റ്). '
        'Listen attentively to this voice audio of a user speaking in Malayalam (frequently discussing family, matrimony, names of tharavadus, questions, or yes/no answers). '
        'Transcribe the speech accurately into natural Malayalam script (മലയാളം ലിപിയിൽ മാത്രം). '
        'Filter out background noise, room echo, static hum, and breathing. '
        'If English words like "yes", "no", "card", "profile", "match" are spoken, transcribe their Malayalam equivalent or phonetic Malayalam script (e.g., "അതെ", "ഇല്ല", "പ്രൊഫൈൽ", "മാച്ച്"). '
        'Output strictly ONLY the transcribed Malayalam words. Do NOT include any explanations, timestamps, quotation marks, or English translations.';

    final models = ['gemini-2.0-flash', 'gemini-1.5-flash'];
    for (final model in models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$key',
        );
        final base64Audio = base64Encode(audioBytes);
        final Map<String, dynamic> bodyMap = {
          'contents': [
            {
              'parts': [
                {
                  'inline_data': {
                    'mime_type': mimeType,
                    'data': base64Audio,
                  },
                },
                {
                  'text': promptText,
                },
              ],
            },
          ],
          'generationConfig': {
            'temperature': 0.1,
            'maxOutputTokens': 350,
          },
        };

        final body = jsonEncode(bodyMap);
        final response = await http
            .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
            .timeout(const Duration(seconds: 14));

        if (response.statusCode == 200) {
          final json = jsonDecode(response.body) as Map<String, dynamic>;
          final text = json['candidates']?[0]?['content']?['parts']?[0]?['text']
              as String?;
          if (text != null && text.trim().isNotEmpty) {
            var clean = text.trim();
            if ((clean.startsWith('"') && clean.endsWith('"')) ||
                (clean.startsWith('“') && clean.endsWith('”'))) {
              clean = clean.substring(1, clean.length - 1).trim();
            }
            return clean;
          }
        } else {
          debugPrint(
            'Gemini STT ($model) status \${response.statusCode}: \${response.body}',
          );
        }
      } catch (e) {
        debugPrint('Gemini STT ($model) error: $e');
      }
    }
    return null;
  }`;

code = code.replace(targetOldStt, newStt);
fs.writeFileSync(path, code, 'utf8');
console.log('Updated gemini_helper.dart');

