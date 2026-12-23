import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Centralized Firebase-backed AI Knowledge Base Service.
/// Enables dynamic updates to community rules, FAQs, and application guides from Firestore.
class AiKnowledgeBaseService {
  AiKnowledgeBaseService._();
  static final AiKnowledgeBaseService instance = AiKnowledgeBaseService._();

  FirebaseFirestore? get _db =>
      Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null;

  Map<String, String> _cachedFaqs = {};

  /// Ensures initial default knowledge base documents exist in Firestore `ai_knowledge_base`.
  Future<void> seedDefaultKnowledgeBaseIfNeeded() async {
    if (_db == null) return;
    try {
      final doc = await _db!
          .collection('ai_knowledge_base')
          .doc('community_rules')
          .get();
      if (!doc.exists) {
        await _db!
            .collection('ai_knowledge_base')
            .doc('community_rules')
            .set({
          'title': 'Kurichiyar Community Marriage & Moiety Rules',
          'exogamy_rule':
              'കുറിച്ച്യർ മാട്രിമോണി ആചാരപ്രകാരം ഒരേ ഗ്രൂപ്പിൽപ്പെട്ടവർ (പന്തി-പന്തി, ബന്ധു-ബന്ധു) തമ്മിൽ വിവാഹം അനുവദനീയമല്ല. ഗ്രൂപ്പ് എ (പന്തി) ഗ്രൂപ്പ് ബി (ബന്ധു) എന്നിവർ തമ്മിൽ മാത്രമേ വിവാഹം സാധ്യമാകൂ.',
          'same_mother_tharavadu_rule':
              'അമ്മയുടെ തറവാട് ഒന്നായവർ തമ്മിൽ വിവാഹബന്ധത്തിൽ ഏർപ്പെടാൻ പാടില്ല.',
          'approval_rule':
              'രജിസ്റ്റർ ചെയ്ത എല്ലാ പ്രൊഫൈലുകളും അഡ്മിൻ പരിശോധിച്ച ശേഷം മാത്രമേ ലൈവ് അപ്രൂവൽ ലഭിക്കുകയുള്ളൂ.',
          'updated_at': FieldValue.serverTimestamp(),
        });

        await _db!.collection('ai_knowledge_base').doc('faq').set({
          'guest_mode':
              'ഗസ്റ്റ് മോഡിൽ ആപ്പ് ഫീച്ചറുകൾ കാണാം. പ്രൊഫൈൽ വിശദാംശങ്ങൾ കാണാനും ബന്ധപ്പെടാനും ഉദ്യോഗാർത്ഥി അക്കൗണ്ട് തുറക്കേണ്ടതാണ്.',
          'photo_access':
              'പ്രൊഫൈൽ ഉടമ അനുമതി നൽകിയ ഇ-മെയിൽ ആളുകൾക്ക് മാത്രമേ ക്ലിയർ ഫോട്ടോ കാണാൻ സാധിക്കൂ.',
          'support_contact':
              'ഹെൽപ്പ് ഡെസ്ക് അല്ലെങ്കിൽ ആപ്പിലെ കസ്റ്റമർ സപ്പോർട്ട് വിഭാഗം വഴി അഡ്മിനുമായി നേരിട്ട് ബന്ധപ്പെടാം.',
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('[AiKnowledgeBaseService] Notice seeding knowledge base: $e');
    }
  }

  /// Fetches all active FAQs and Rules from Firestore `ai_knowledge_base`.
  Future<Map<String, String>> fetchKnowledgeBase() async {
    if (_cachedFaqs.isNotEmpty) return _cachedFaqs;
    if (_db == null) return _defaultFallbackFaqs();

    try {
      final snap = await _db!.collection('ai_knowledge_base').get();
      final result = <String, String>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        data.forEach((k, v) {
          if (v is String && v.trim().isNotEmpty) {
            result[k] = v.trim();
          }
        });
      }
      if (result.isNotEmpty) {
        _cachedFaqs = result;
        return result;
      }
    } catch (e) {
      debugPrint('[AiKnowledgeBaseService] Error fetching knowledge base: $e');
    }

    return _defaultFallbackFaqs();
  }

  Map<String, String> _defaultFallbackFaqs() => const {
        'exogamy_rule':
            'കുറിച്ച്യർ മാട്രിമോണി ആചാരപ്രകാരം പന്തി (Group A) മാച്ചുകൾ ബന്ധു (Group B) മാച്ചുകളുമായി മാത്രമേ പങ്കാളികളാകാൻ പാടുള്ളൂ.',
        'approval_rule':
            'അഡ്മിൻ പ്രൊഫൈൽ പരിശോധിച്ചു അനുമതി നൽകിയ ശേഷം മാത്രമേ മാച്ചിംഗ് വിവരങ്ങൾ പൂർണ്ണമായി കാണാൻ സാധിക്കൂ.',
      };
}
