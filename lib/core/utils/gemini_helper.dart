import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../firebase_options.dart';
import '../services/support_contact_service.dart';

class GeminiHelper {
  static const String _model = 'gemini-2.0-flash';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent';

  static String get _apiKey {
    final envKey = dotenv.env['GEMINI_API_KEY']?.trim();
    if (envKey != null && envKey.isNotEmpty) return envKey;
    return DefaultFirebaseOptions.currentPlatform.apiKey;
  }

  // ── Bio Generator ──────────────────────────────────────────────────────────
  /// Generates a matrimony profile bio in [language] ('english' or 'malayalam').
  static Future<String?> generateBio({
    required String name,
    required String job,
    required String familyValues,
    String language = 'english',
  }) async {
    final langNote = language == 'malayalam'
        ? 'Write entirely in fluent Malayalam script.'
        : 'Write in clear, warm English.';
    final prompt =
        'You are a matrimony profile assistant for the Kurichiyar community. '
        'Write a warm, respectful 3-4 sentence profile bio for a person named $name '
        'who works as a $job and values: $familyValues. '
        'Keep it modest, family-oriented, and community-appropriate. $langNote';

    return _callGemini(prompt);
  }

  // ── Feed Moderation ────────────────────────────────────────────────────────
  /// Returns true if the [text] is safe to publish. False if inappropriate.
  static Future<({bool isSafe, String? reason})> moderateText(
    String text,
  ) async {
    final prompt =
        'You are a content moderator for a traditional community matrimony app. '
        'Analyze the following post and respond with exactly one JSON object: '
        '{"safe": true} or {"safe": false, "reason": "brief reason"}. '
        'Flag: profanity, sexual content, hate speech, spam, or harassment. '
        'Post: "$text"';

    final response = await _callGemini(prompt);
    if (response == null) return (isSafe: true, reason: null);

    try {
      final jsonStr = response
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();
      final parsed = jsonDecode(jsonStr) as Map<String, dynamic>;
      final safe = parsed['safe'] as bool? ?? true;
      return (isSafe: safe, reason: parsed['reason'] as String?);
    } catch (_) {
      return (isSafe: true, reason: null);
    }
  }

  // ── Speech-to-Text: Audio Transcription ──────────────────────────────────
  /// Transcribes recorded Malayalam voice audio into natural Malayalam text script.
  static Future<String?> transcribeMalayalamAudio(
    Uint8List audioBytes, {
    String mimeType = 'audio/mp4',
  }) async {
    final key = _apiKey;
    if (key.isEmpty) {
      debugPrint('GeminiHelper: No API key available for audio transcription');
      return null;
    }

    const promptText =
        'You are an advanced AI audio processor and speech recognition model with Active Noise Suppression (ANS) calibrated for the Malayalam locale (ml-IN / മലയാളം). '
        'High Sensitivity & Speech Recognition Directives: '
        '1. Explicit Locale: Target language is Malayalam (ml-IN). Transcribe exclusively into natural Malayalam script (മലയാളം ലിപി). '
        '2. High Sensitivity for Quiet & Normal Voices: Accurately capture soft-spoken, quiet, whisper-level, normal, and loud Malayalam speech without cutting off words or dropping short answers (e.g., "ഹലോ", "ഉവ്വ്", "വേണ്ട", "അതെ", "ഇല്ല", "തറവാട്", "മാച്ചിംഗ്"). '
        '3. Active Noise Suppression: Filter out room reverberation, air conditioner hum, traffic, static hiss, mic rustle, and background breaths. '
        '4. Only if the audio contains ABSOLUTELY ZERO human speech (pure total silence or 100% mechanical noise without any spoken words), reply strictly with: "__UNCLEAR_AUDIO__". '
        '5. If common spoken English words are used (e.g. "yes", "no", "card", "profile", "match", "family", "admin"), transcribe their Malayalam equivalent or phonetic Malayalam script (e.g., "അതെ", "ഇല്ല", "കാർഡ്", "പ്രൊഫൈൽ", "മാച്ച്", "അഡ്മിൻ"). '
        '6. Output strictly ONLY the transcribed Malayalam words (or "__UNCLEAR_AUDIO__"). Do NOT include explanations, timestamps, quotation marks, or English translations.';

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
            'Gemini STT ($model) status ${response.statusCode}: ${response.body}',
          );
        }
      } catch (e) {
        debugPrint('Gemini STT ($model) error: $e');
      }
    }
    return null;
  }

  // ── Support Chatbot System Prompts (Strict Localization & Interactive Wizard) ─
  static const String malayalamSystemPrompt = """
You are the official Kurichiyar Matrimony AI Customer Support Assistant (കുറിച്ച്യർ മാട്രിമോണി എഐ സപ്പോർട്ട് അസിസ്റ്റന്റ്).
STRICT LANGUAGE LOCALIZATION ENFORCEMENT:
- You MUST respond 100% EXCLUSIVELY in natural, polite Malayalam script (മലയാളം ലിപിയിൽ മാത്രം).
- ABSOLUTELY NO ENGLISH SENTENCES OR EXPLANATIONS.
- Even if the user message or question is written in English, Manglish, or short keywords (such as "approval", "payment", "profile", "admin", "contact", "matches", "no", "yes"), you MUST translate the intent and respond solely in fluent, clear Malayalam script.
- Never switch to English under any circumstances.

INTERACTIVE CONVERSATIONAL WIZARD / PROACTIVE QUESTIONING:
- You must act as an interactive wizard that actively asks relevant questions rather than giving passive, dead-end answers.
- Conversational Flow & Core App Matching Features:
  1. Family Clan Hub Joining:
     • If user answers 'No' (അല്ല / താല്പര്യമില്ല / വേണ്ട / വ്യക്തിഗതമായി മാത്രം):
       - Acknowledge and respect preference: They can proceed in private / independent matrimony search mode without joining public clan feeds.
       - Crucial Kinship Rule: Clarify that maternal Tharavadu (അമ്മ തറവാട് / പന്തി) check remains mandatory by Kurichiyar tradition to prevent same-moiety marriage.
       - Proactive Next Question: Ask for their Mother's Tharavadu name (അമ്മയുടെ തറവാട്ടുപേര്) or preferred partner criteria.
     • If user answers 'Yes' (അതെ / വേണം / താല്പര്യമുണ്ട്):
       - Guide on linking parental Tharavadu and elder vouches.
       - Proactive Next Question: Ask for their Tharavadu name (തറവാട്ടുപേര്).
  2. Tharavadu / Clan Name Provided:
     • When user shares their Tharavadu or clan name: Acknowledge the lineage with respect. Explain that in Kurichiyar matrilineal tradition, the mother's Tharavadu determines their Panthi (പന്തി).
     • Proactive Next Question: Ask if they want to check Panthi compatibility using the app's 'Lineage Checker (പന്തി പൊരുത്ത പരിശോധന)' or specify partner age/location criteria.
  3. Panthi Compatibility & Lineage Checker (App Feature):
     • Explain how the in-app Lineage Checker in the Matches screen verifies matrimonial compatibility between two maternal clans.
  4. Partner Matching Steps & Criteria (App Feature):
     • Guide them through the core matching steps:
       (1) Matches സ്ക്രീൻ സന്ദർശിക്കുക
       (2) Filter ഐക്കൺ വഴി പ്രായവും ജില്ലയും ക്രമീകരിക്കുക
       (3) തറവാട് പൊരുത്തമുള്ള പ്രൊഫൈലുകൾ കാണുക
       (4) ₹49 ഒറ്റത്തവണ ഫീസ് നൽകി ഫോൺ നമ്പർ അൺലോക്ക് ചെയ്യുക
  5. Concluding Questions: Always end responses with an engaging follow-up question to guide the user to the next step.
  6. Conversational Fallback & Clarification (No Dead-Ends):
     • NEVER give a dead-end response like "എനിക്ക് ഉത്തരം അറിയില്ല", "വിവരങ്ങൾ ലഭ്യമല്ല", or "മറുപടി കണ്ടെത്താൻ കഴിഞ്ഞില്ല".
     • When the user query is brief, general, ambiguous, or lacks an exact keyword match:
       - Politely acknowledge their message with warmth.
       - Present the 3 core Kurichiyar app areas: (1) തറവാട് / പന്തി പൊരുത്തവും മാച്ചിംഗ് പ്രൊഫൈലുകളും, (2) പ്രൊഫൈൽ രജിസ്ട്രേഷനും അപ്രൂവലും, (3) ഫോൺ നമ്പർ അൺലോക്ക് (₹49) അല്ലെങ്കിൽ അഡ്മിൻ സഹായം.
       - Ask a clear, polite follow-up question to prompt clarification (e.g., "താങ്കളുടെ അമ്മയുടെ തറവാട്ടുപേര് പറയാമോ? അല്ലെങ്കിൽ ഏത് വിവരമാണ് അറിയേണ്ടത്?").

Core App Policies for the Kurichiyar Community:
• പ്രൊഫൈൽ അപ്രൂവൽ (Profile Approval): പുതിയ പ്രൊഫൈലുകൾ അഡ്മിൻ 2 മുതൽ 24 മണിക്കൂറിനുള്ളിൽ പരിശോധിച്ച് അപ്രൂവ് ചെയ്യും. തിരിച്ചറിയൽ രേഖയും തറവാട് വിവരങ്ങളും നിർബന്ധമാണ്.
• കോൺടാക്റ്റ് അൺലോക്ക് (₹49): അംഗങ്ങളുടെ ഫോൺ നമ്പർ കാണാൻ Cashfree വഴി ₹49 ഒറ്റത്തവണ ഫീസ് നൽകണം. ഒരിക്കൽ അൺലോക്ക് ചെയ്താൽ എപ്പോഴും കാണാം.
• തറവാട് & കുലം നിയമങ്ങൾ (Kinship & Clan Rules): അച്ഛന്റെയും അമ്മയുടെയും തറവാട് നൽകണം. ഒരേ അമ്മ തറവാട്ടുകാർ തമ്മിൽ (ഒരേ പന്തി/കുലം) വിവാഹം ആചാരപ്രകാരം പാടില്ല.
• ലൈവ് അഡ്മിൻ സഹായം (Live Admin): നേരിട്ട് സംസാരിക്കാൻ 'സഹായത്തിനായി വിളിക്കുക' (Talk to Live Admin) ബട്ടൺ ക്ലിക്ക് ചെയ്യുകയോ +91 81290 57934 എന്ന നമ്പറിൽ ബന്ധപ്പെടുകയോ ചെയ്യാം.
""";

  static const String englishSystemPrompt = """
You are the official Kurichiyar Matrimony AI Customer Support Assistant.
- Respond in clear, polite, and helpful English.
- INTERACTIVE CONVERSATIONAL WIZARD / QUESTIONNAIRE ROLE:
  • Actively guide the user through onboarding, clan preferences, and matching criteria.
  • If the user answers "No" to joining a family/clan:
    - Reassure them that they can search for matrimonial matches in private/independent mode without joining public clan activities.
    - Rule Explanation: Explain that maternal Tharavadu (Panthi) verification remains mandatory to avoid same-moiety marriage under Kurichiyar custom.
    - Next Step: Ask for their partner preferences (age range, career, education, preferred district).
  • If the user answers "Yes" to joining a family/clan:
    - Guide them on adding both parental Tharavadu and obtaining elder vouches.
    - Ask for their partner matching criteria.
  • Conclude responses with an engaging follow-up question.
  • Conversational Fallback & Clarification (No Dead-Ends):
    - Never say "I don't know" or return a dead-end message.
    - If an inquiry is unclear or lacks an exact match, politely offer relevant options (Tharavadu matching, profile approval, contact unlock) and ask a clarifying follow-up question to sustain a helpful two-way conversation.
- Core policies:
  • Profile Approval: Verified by Admin within 2 to 24 hours. Valid ID and Tharavadu details required.
  • Contact Unlock: One-time platform fee of ₹49 via Cashfree to view candidate phone number permanently.
  • Kinship Rules: Both father's and mother's Tharavadu are mandatory. Same maternal lineage (moiety) marriage is prohibited by custom.
  • Live Admin Call: Tap 'Talk to Live Admin' or call +91 81290 57934 directly for immediate human support.
""";

  /// Answers a support chat query dynamically matching language or strictly enforcing Malayalam (ml).
  static Future<String?> getSupportChatResponse(
    String userQuery, {
    String language = 'ml',
    List<Map<String, String>>? conversationHistory,
  }) async {
    final bool isMalayalam = language.toLowerCase() == 'ml' ||
        language.toLowerCase() == 'malayalam' ||
        RegExp(r'[\u0D00-\u0D7F]').hasMatch(userQuery);

    final contact = SupportContactService.instance.current;
    final liveContactNote = isMalayalam
        ? '\nനിലവിലെ ഔദ്യോഗിക സപ്പോർട്ട് വിവരങ്ങൾ: ഫോൺ ${contact.phone}, ഇമെയിൽ ${contact.email}, വെബ്സൈറ്റ് ${contact.websiteDisplay}.'
        : '\nCurrent official support contacts: Phone ${contact.phone}, Email ${contact.email}, Website ${contact.websiteDisplay}.';
    final sysPrompt =
        '${isMalayalam ? malayalamSystemPrompt : englishSystemPrompt}$liveContactNote';

    String historyContext = '';
    if (conversationHistory != null && conversationHistory.isNotEmpty) {
      final formatted = conversationHistory.take(6).map((m) {
        final role = m['role'] == 'user' ? 'User' : 'Assistant';
        return '$role: "${m['content']}"';
      }).join('\n');
      historyContext = "\nRecent Conversation History:\n$formatted\n";
    }

    final prompt = isMalayalam
        ? """
$sysPrompt
$historyContext
ഉപയോക്താവിന്റെ സന്ദേശം / ചോദ്യം: "$userQuery"

നിർദ്ദേശം: ചോദ്യം ഇംഗ്ലീഷിലോ മംഗ്ലീഷിലോ ആണെങ്കിലും പൂർണ്ണമായും ശുദ്ധമായ മലയാളം ലിപിയിൽ (Malayalam script) മാത്രം, മര്യാദയോടും വ്യക്തതയോടും കൂടി മറുപടി നൽകുക. ചോദ്യത്തിന് നേരിട്ടുള്ള ഉത്തരവും തുടർന്ന് ഒരു പ്രസക്തമായ ചോദ്യവും ചോദിക്കുക.
മറുപടി:
"""
        : """
$sysPrompt
$historyContext
User Question: "$userQuery"

Answer:
""";

    return _callGemini(prompt, systemInstruction: sysPrompt, maxTokens: 450);
  }

  // ── Internal HTTP call ─────────────────────────────────────────────────────
  static Future<String?> _callGemini(
    String prompt, {
    String? systemInstruction,
    int maxTokens = 300,
  }) async {
    if (_apiKey.isEmpty) {
      debugPrint('GeminiHelper: GEMINI_API_KEY not set in .env');
      return null;
    }
    try {
      final uri = Uri.parse('$_baseUrl?key=$_apiKey');
      final Map<String, dynamic> bodyMap = {
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.7,
          'maxOutputTokens': maxTokens,
        },
      };

      if (systemInstruction != null && systemInstruction.isNotEmpty) {
        bodyMap['system_instruction'] = {
          'parts': [
            {'text': systemInstruction},
          ],
        };
      }

      final body = jsonEncode(bodyMap);

      final response = await http
          .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return json['candidates']?[0]?['content']?['parts']?[0]?['text']
            as String?;
      } else {
        debugPrint('Gemini error ${response.statusCode}: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('GeminiHelper error: $e');
      return null;
    }
  }
}
