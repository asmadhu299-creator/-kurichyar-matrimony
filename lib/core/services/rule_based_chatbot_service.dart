/// Local, offline rule-based Support Chatbot engine for Kurichiyar Matrimony
/// supporting dynamic language localization (Malayalam & English).
class RuleBasedChatbotService {
  RuleBasedChatbotService._();
  static final RuleBasedChatbotService instance = RuleBasedChatbotService._();

  /// Predefined quick action FAQ chips for Malayalam (Default)
  static const List<String> malayalamChips = [
    "🏹 തറവാട് മാച്ചിംഗ് പ്രൊഫൈലുകൾ",
    "📌 പ്രൊഫൈൽ അപ്രൂവൽ വിവരങ്ങൾ",
    "💳 ഫോൺ നമ്പർ അൺലോക്ക് (₹49)",
    "🛡️ തറവാട് / കുലം നിയമങ്ങൾ",
    "🔍 മാച്ചുകൾ കാണുന്നില്ലേ?",
    "📸 ഫോട്ടോ മാറ്റുക / എഡിറ്റ്",
    "📞 ലൈവ് അഡ്മിനുമായി സംസാരിക്കുക (Call Admin)",
  ];

  /// Predefined quick action FAQ chips for English
  static const List<String> englishChips = [
    "🏹 Tharavadu Matching Profiles",
    "Profile Approval Status",
    "Contact Unlock / ₹49 Payment",
    "Change Tharavadu / Clan Info",
    "No Matches Showing",
    "Edit Photos & Details",
    "Talk to Live Admin (Call Support)",
  ];

  /// Default quick action chips (Malayalam for community audience)
  static const List<String> quickActionChips = malayalamChips;

  /// Returns localized chips according to current language code
  static List<String> getQuickActionChips({String language = 'ml'}) {
    final l = language.toLowerCase();
    if (l == 'en' || l == 'english') return englishChips;
    return malayalamChips;
  }

  /// Dictionary mapping exact chip choices & keywords to comprehensive answers strictly localized
  String getResponse(String userQuery, {String language = 'ml'}) {
    final cleanQuery = userQuery.trim().toLowerCase();
    final bool isMalayalam = language.toLowerCase() == 'ml' ||
        language.toLowerCase() == 'malayalam' ||
        RegExp(r'[\u0D00-\u0D7F]').hasMatch(userQuery);

    // ── Conversational Wizard / Questionnaire Handlers ─────────────────────────

    // WIZARD 0: User requests Tharavadu Matching / Profile Suggestions
    final isTharavaduMatchingRequest = cleanQuery.contains("തറവാട് മാച്ചിംഗ്") ||
        cleanQuery.contains("തറവാട് പൊരുത്തം") ||
        cleanQuery.contains("മാച്ചിംഗ് പ്രൊഫൈലുകൾ") ||
        cleanQuery.contains("tharavadu matching") ||
        cleanQuery.contains("matching profiles");

    if (isTharavaduMatchingRequest) {
      if (!isMalayalam) {
        return "🏹 **Tharavadu Kinship Matching Assistant**:\n\n"
            "Under Kurichiyar matrilineal custom, your maternal Tharavadu determines your Panthi / Bandhu moiety. Marriage is strictly permitted only between opposite moieties (Panthi ↔ Bandhu).\n\n"
            "Please type or choose your Tharavadu name (e.g., Vallynellore, Puthenpura, Palliyara, Karakkat, Thettamala...).\n\n"
            "I will instantly cross-reference community rules and suggest 3 to 4 matching profiles for you!\n\n"
            "[Vallynellore] [Puthenpura] [Palliyara] [Karakkat] [Thettamala]";
      }
      return "🏹 **തറവാട് മാച്ചിംഗ് അസിസ്റ്റന്റ് (Tharavadu Matching)**:\n\n"
          "കുറിച്ച്യർ ഗോത്രാചാരപ്രകാരം അമ്മ വഴിയുള്ള തറവാടാണ് (പന്തി / ബന്ധു വിഭാഗം) വിവാഹ പൊരുത്തം നിശ്ചയിക്കുന്നത്. ഒരേ കൂട്ടക്കാർ തമ്മിലുള്ള വിവാഹം നിഷിദ്ധവും, വിപരീത കൂട്ടക്കാർ (പന്തി ↔ ബന്ധു) തമ്മിൽ 100% അനുവദനീയവുമാണ്.\n\n"
          "ദയവായി നിങ്ങളുടെ തറവാട്ടുപേര് ടൈപ്പ് ചെയ്യുകയോ താഴെയുള്ളതിൽ നിന്ന് തിരഞ്ഞെടുക്കുകയോ ചെയ്യുക:\n"
          "(ഉദാഹരണത്തിന്: വലിയനെല്ലൂർ, പുത്തൻപുര, പള്ളിയറ, കാരക്കാട്, തെറ്റമല, തോണിച്ചാൽ...)\n\n"
          "ഞങ്ങൾ ഉടൻ തന്നെ നിങ്ങൾക്ക് അനുയോജ്യമായ 3-4 പ്രൊഫൈലുകൾ (ആണാണോ പെണ്ണാണോ, പ്രായം, ജോലി വിവരങ്ങൾ ഉൾപ്പെടെ) ഇവിടെ കാണിച്ചുതരാം!\n\n"
          "[വലിയനെല്ലൂർ] [പുത്തൻപുര] [പള്ളിയറ] [കാരക്കാട്] [തെറ്റമല]";
    }

    // WIZARD 1: User says "No" to joining a family/clan
    final isNegativeAnswer = cleanQuery == 'no' ||
        cleanQuery == 'അല്ല' ||
        cleanQuery == 'വേണ്ട' ||
        cleanQuery == 'താല്പര്യമില്ല' ||
        cleanQuery.contains('താല്പര്യമില്ല') ||
        cleanQuery.contains('വ്യക്തിഗതമായി') ||
        cleanQuery.contains('no clan') ||
        cleanQuery.contains('no family') ||
        cleanQuery.contains('not interested') ||
        cleanQuery.contains('not joining') ||
        cleanQuery.contains('dont want to join') ||
        cleanQuery.contains("don't want to join") ||
        cleanQuery.contains('വേണ്ട,') ||
        cleanQuery.contains('അല്ല,') ||
        (cleanQuery.startsWith('no') && !cleanQuery.contains('matches'));

    if (isNegativeAnswer) {
      if (!isMalayalam) {
        return "📌 **Independent Profile Guidance (No Family/Clan Joining)**:\n\n"
            "Understood! You can browse and search for matrimony matches independently without joining the public Family Clan Hub, family tree, or social feeds.\n\n"
            "🛡️ **Important Customary Rule Explanation**:\n"
            "Even in independent mode, maternal Tharavadu (Panthi) compatibility verification is strictly enforced by system kinship rules. By sacred Kurichiyar tradition, marriage between individuals of the same maternal clan (same moiety) is prohibited. Your personal details will remain private and secure.\n\n"
            "🎯 **Next Step**: What are your preferred partner matching criteria (e.g., age range, education, career, or preferred district)?";
      }
      return "📌 **വ്യക്തിഗത പ്രൊഫൈൽ മോഡ് (തറവാട് കൂട്ടായ്മയിൽ ചേരാതെയുള്ള വഴി)**:\n\n"
          "മനസ്സിലായി! നിങ്ങൾ കുടുംബ തറവാട് കൂട്ടായ്മയിലോ (Family Clan Hub) പൊതു ഫാമിലി ഫീഡിലോ ചേരാൻ താല്പര്യപ്പെടുന്നില്ലെങ്കിലും കുറിച്ച്യർ മാട്രിമോണിയിൽ നിങ്ങൾക്ക് പൂർണ്ണ സ്വാതന്ത്ര്യത്തോടെ സ്വകാര്യമായി വിവാഹ ആലോചനകൾ നടത്താം.\n\n"
          "🛡️ **ശ്രദ്ധിക്കേണ്ട ആചാരപരമായ നിയമം**:\n"
          "കൂട്ടായ്മയിൽ ചേർന്നില്ലെങ്കിലും, കുറിച്ച്യർ സമുദായ ആചാരപ്രകാരം അമ്മ തറവാട് (പന്തി) പരിശോധന സിസ്റ്റം നിർബന്ധമായും ഉറപ്പുവരുത്തേണ്ടതുണ്ട് (ഒരേ അമ്മ തറവാട്ടുകാർ തമ്മിൽ വിവാഹം ആചാരപ്രകാരം നിരോധിച്ചിരിക്കുന്നു). ഇത് നിങ്ങളുടെ പ്രൊഫൈൽ സ്വകാര്യമായി സൂക്ഷിച്ചുകൊണ്ട് സിസ്റ്റം സുരക്ഷിതമായി കൈകാര്യം ചെയ്യും.\n\n"
          "🎯 **അടുത്ത പടി**: നിങ്ങളുടെ വിവാഹ പങ്കാളിയെക്കുറിച്ചുള്ള പ്രധാന മുൻഗണനകൾ (പ്രായപരിധി, വിദ്യാഭ്യാസം, ജോലി, ജില്ല) പറയാമോ? അനുയോജ്യമായ മാച്ചുകൾ കണ്ടെത്താൻ സഹായിക്കാം.";
    }

    // WIZARD 2: User says "Yes" to joining a family/clan
    final isPositiveAnswer = cleanQuery == 'yes' ||
        cleanQuery == 'അതെ' ||
        cleanQuery == 'വേണം' ||
        cleanQuery == 'താല്പര്യമുണ്ട്' ||
        cleanQuery.contains('താല്പര്യമുണ്ട്') ||
        cleanQuery.contains('join clan') ||
        cleanQuery.contains('join family') ||
        cleanQuery.contains('അതെ,') ||
        (cleanQuery.startsWith('yes') && cleanQuery.length < 15);

    if (isPositiveAnswer) {
      if (!isMalayalam) {
        return "🌿 **Welcome to the Family Clan Hub**:\n\n"
            "Wonderful! Joining your clan hub helps you connect with family branches and gain community trust.\n\n"
            "• Ensure both your Father's and Mother's Tharavadu are updated in your profile.\n"
            "• Clan elders can vouch for your profile (elder vouches) to grant an authentic Elder Trust Badge.\n\n"
            "🎯 **Next Step**: What are your key partner matching preferences (age range, career, education, or preferred district)?";
      }
      return "🌿 **തറവാട് കൂട്ടായ്മയിലേക്ക് സ്വാഗതം (Family Clan Hub Guidance)**:\n\n"
          "സന്തോഷം! നിങ്ങളുടെ കുടുംബ ശാഖകളുമായി ബന്ധപ്പെടാനും കൂടുതൽ വിശ്വാസ്യത നേടാനും ഇത് സഹായിക്കും.\n\n"
          "• നിങ്ങളുടെ അമ്മയുടെയും അച്ഛന്റെയും തറവാട് വിവരങ്ങൾ പ്രൊഫൈലിൽ കൃത്യമായി നൽകുക.\n"
          "• തറവാട്ടിലെ മുതിർന്ന കാരണവന്മാരുടെ വൗച്ചിങ് (Elder Vouching) വഴി പ്രൊഫൈലിന് ട്രസ്റ്റ് ബാഡ്ജ് നേടാം.\n\n"
          "🎯 **അടുത്ത പടി**: നിങ്ങൾ അന്വേഷിക്കുന്ന ജീവിതപങ്കാളിയുടെ പ്രധാന മുൻഗണനകൾ (പ്രായപരിധി, ജോലി, വിദ്യാഭ്യാസം, ജില്ല) എന്തൊക്കെയാണ്? പറയാമോ?";
    }

    // WIZARD 3: User provides Matching Criteria or Asks Matching Guidance
    final isCriteriaAnswer = cleanQuery.contains("പ്രായം") ||
        cleanQuery.contains("age") ||
        cleanQuery.contains("വിദ്യാഭ്യാസം") ||
        cleanQuery.contains("education") ||
        cleanQuery.contains("ജോലി") ||
        cleanQuery.contains("job") ||
        cleanQuery.contains("career") ||
        cleanQuery.contains("വയനാട്") ||
        cleanQuery.contains("wayanad") ||
        cleanQuery.contains("കണ്ണൂർ") ||
        cleanQuery.contains("kannur") ||
        cleanQuery.contains("കോഴിക്കോട്") ||
        cleanQuery.contains("calicut") ||
        cleanQuery.contains("district") ||
        cleanQuery.contains("ജില്ല") ||
        cleanQuery.contains("location") ||
        cleanQuery.contains("സ്ഥലം") ||
        RegExp(r'\b(2[0-9]|3[0-9]|4[0-9])\b').hasMatch(cleanQuery);

    if (isCriteriaAnswer && !cleanQuery.contains("photo") && !cleanQuery.contains("edit") && !cleanQuery.contains("approval") && !cleanQuery.contains("unlock")) {
      if (!isMalayalam) {
        return "🎯 **Matching Criteria Recorded**:\n\n"
            "Thank you! Based on your criteria, our Kinship Matching Engine filters compatible candidates adhering to matrilineal rules.\n\n"
            "• Navigate to the Matches tab and use the Filter icon to refine by age, location, and education.\n"
            "• Maternal moiety compatibility is automatically computed in real time.\n\n"
            "Would you like to check profile approval status, or speak with our Live Admin?";
      }
      return "🎯 **നിങ്ങളുടെ മാച്ചിംഗ് മുൻഗണനകൾ രേഖപ്പെടുത്തി**:\n\n"
          "നന്ദി! നിങ്ങൾ നൽകിയ മുൻഗണനകൾ അനുസരിച്ച് ആചാരപരമായ പൊരുത്തമുള്ള പ്രൊഫൈലുകൾ Matches ടാബിൽ ഫിൽട്ടർ ചെയ്യാൻ സാധിക്കും.\n\n"
          "• Matches സ്ക്രീനിലെ ഫിൽട്ടർ ഐക്കൺ വഴി പ്രായവും ജില്ലയും ക്രമീകരിക്കാം.\n"
          "• അമ്മ തറവാട് പൊരുത്തം സിസ്റ്റം തത്സമയം പരിശോധിച്ച് യോജിച്ച പ്രൊഫൈലുകൾ മാത്രം മുന്നിൽ കൊണ്ടുവരും.\n\n"
          "നിങ്ങളുടെ പ്രൊഫൈൽ അപ്രൂവൽ നില പരിശോധിക്കണമോ, അതോ ലൈവ് അഡ്മിനോട് സംസാരിക്കണമോ?";
    }

    // WIZARD 3.5: Panthi Compatibility / Lineage Checker Tool (App Core Feature)
    final isLineageCheckerQuery = cleanQuery.contains("lineage checker") ||
        cleanQuery.contains("moiety checker") ||
        cleanQuery.contains("പന്തി പൊരുത്ത") ||
        cleanQuery.contains("പൊരുത്ത പരിശോധന") ||
        cleanQuery.contains("ചെക്കർ") ||
        cleanQuery.contains("checker");

    if (isLineageCheckerQuery) {
      if (!isMalayalam) {
        return "🛡️ **Panthi Compatibility / Lineage Checker**:\n\n"
            "You can verify matrimonial compatibility between any two maternal Tharavadus using the in-app Lineage Checker tool in the Matches screen!\n\n"
            "• Marriage within the same maternal clan (Same Panthi) is taboo by Kurichiyar tradition.\n"
            "• Differing maternal Tharavadus are compatible for marriage.\n\n"
            "Would you like to open the Lineage Checker or set your matching preferences?";
      }
      return "🛡️ **പന്തി പൊരുത്ത പരിശോധന (Lineage / Moiety Checker)**:\n\n"
          "ആപ്പിലെ Matches സ്ക്രീനിൽ ലഭ്യമായ 'Lineage Checker' വഴി രണ്ട് തറവാടുകൾ തമ്മിൽ വിവാഹത്തിന് ആചാരപരമായ അനുമതിയുണ്ടോ എന്ന് തത്സമയം പരിശോധിക്കാം!\n\n"
          "• ഒരേ അമ്മ തറവാട്ടുകാർ തമ്മിൽ (Same Panthi) വിവാഹം ആചാരപ്രകാരം നിരോധിച്ചിരിക്കുന്നു.\n"
          "• വ്യത്യസ്ത തറവാടുകൾ തമ്മിൽ വിവാഹത്തിന് പൂർണ്ണ പൊരുത്തമുണ്ട്.\n\n"
          "താഴെയുള്ള 'പന്തി പൊരുത്ത പരിശോധന തുറക്കുക' ബട്ടൺ അമർത്തി ആപ്പിലെ ടൂൾ നേരിട്ട് ഉപയോഗിക്കാം!\n\n"
          "നിങ്ങൾക്ക് അടുത്തതായി പങ്കാളിയെ കണ്ടെത്താനുള്ള ഫിൽട്ടർ മുൻഗണനകൾ ക്രമീകരിക്കണമോ?";
    }

    // WIZARD 3.6: User provides specific Tharavadu Name
    final isTharavaduNameInput = cleanQuery.contains("എന്റെ തറവാട്") ||
        cleanQuery.contains("തറവാട്ടുപേര്") ||
        cleanQuery.contains("my tharavadu") ||
        cleanQuery.contains("തറവാട് ആണ്") ||
        cleanQuery.contains("തറവാടാണ്") ||
        cleanQuery.contains("നെല്ലരി") ||
        cleanQuery.contains("തോട്ടോളി") ||
        cleanQuery.contains("ചാത്തോത്ത്") ||
        cleanQuery.contains("മരടിയൻ") ||
        cleanQuery.contains("വടകര") ||
        cleanQuery.contains("എടച്ചേരി") ||
        cleanQuery.contains("പാലോറ") ||
        cleanQuery.contains("കല്ലൂർ") ||
        cleanQuery.contains("nellari") ||
        cleanQuery.contains("thottoli") ||
        cleanQuery.contains("chathoth") ||
        cleanQuery.contains("maradiyan");

    if (isTharavaduNameInput && !cleanQuery.contains("നിയമം") && !cleanQuery.contains("rule")) {
      if (!isMalayalam) {
        return "✨ **Tharavadu Lineage Noted**:\n\n"
            "Thank you! Under Kurichiyar matrilineal custom, your mother's Tharavadu determines your Panthi.\n\n"
            "• Marriage with the same maternal Tharavadu is prohibited.\n"
            "• Compatible candidates from different maternal clans will be automatically displayed.\n\n"
            "Would you like to test compatibility using the Lineage Checker, or enter your preferred partner age range and district?";
      }
      return "✨ **തറവാട് / കുലം വിവരങ്ങൾ ലഭിച്ചു**:\n\n"
          "നന്ദി! കുറിച്ച്യർ സമുദായത്തിൽ അമ്മ വഴിയുള്ള തറവാടാണ് (Maternal Tharavadu) പന്തി നിശ്ചയിക്കുന്നത്.\n\n"
          "🛡️ **പന്തി പൊരുത്തം (Panthi Compatibility)**:\n"
          "ഒരേ അമ്മ തറവാട്ടുകാർ തമ്മിൽ വിവാഹം അനുവദനീയമല്ല. പങ്കാളിയുടെ അമ്മ തറവാട് വ്യത്യസ്തമായിരിക്കണം.\n\n"
          "🎯 **അടുത്ത പടി**: നിങ്ങൾക്ക് ആപ്പിലെ **Lineage Checker (പന്തി പൊരുത്ത പരിശോധന)** വഴി തത്സമയം പൊരുത്തം പരിശോധിക്കണമോ, അതോ പങ്കാളിയുടെ പ്രായപരിധിയും ജില്ലയും ക്രമീകരിക്കണമോ?";
    }

    // WIZARD 4: Greetings & Initial Questionnaire Starter
    final isGreeting = cleanQuery == 'hi' ||
        cleanQuery == 'hello' ||
        cleanQuery == 'hey' ||
        cleanQuery == 'ഹലോ' ||
        cleanQuery == 'നമസ്കാരം' ||
        cleanQuery.contains('സഹായം വേണം') ||
        cleanQuery == 'help' ||
        cleanQuery == 'start';

    if (isGreeting) {
      if (!isMalayalam) {
        return "👋 **Hello! Welcome to Kurichiyar Matrimony AI Support Wizard.**\n\n"
            "I will actively guide you through profile verification, clan kinship rules, and partner matching.\n\n"
            "To tailor your guidance: Would you like to join your Family Clan Hub? [Yes / No]";
      }
      return "👋 **നമസ്കാരം! കുറിച്ച്യർ മാട്രിമോണി എഐ സപ്പോർട്ട് അസിസ്റ്റന്റിലേക്ക് സ്വാഗതം.**\n\n"
          "നിങ്ങളുടെ വിവാഹ അന്വേഷണവും തറവാട് ആചാര നിയമങ്ങളും എളുപ്പത്തിൽ മനസ്സിലാക്കാൻ ഞങ്ങൾ സഹായിക്കാം.\n\n"
          "ആദ്യം അറിയാൻ: നിങ്ങൾ കുടുംബ തറവാട് കൂട്ടായ്മയിൽ (Family Clan Hub) ചേരാൻ താല്പര്യപ്പെടുന്നുണ്ടോ? [അതെ (Yes) / അല്ല (No)]";
    }

    // 1. Profile Approval
    if (cleanQuery.contains("approval") ||
        cleanQuery.contains("approve") ||
        cleanQuery.contains("verification") ||
        cleanQuery.contains("verify") ||
        cleanQuery.contains("status") ||
        cleanQuery.contains("അപ്രൂ") ||
        cleanQuery.contains("പരിശോധ") ||
        cleanQuery.contains("സ്ഥിരീകരി")) {
      if (!isMalayalam) {
        return "📌 **Profile Approval Information**:\n\n"
            "• New profiles are reviewed and approved by the Admin within 2 to 24 hours.\n"
            "• Ensure your Government ID and both Maternal & Paternal Tharavadu are submitted.\n"
            "• Tap 'Check Status' in the Matches screen to view real-time verification.\n\n"
            "For urgent assistance, tap 'Talk to Live Admin' or call +91 81290 57934.";
      }
      return "📌 **പ്രൊഫൈൽ അപ്രൂവൽ വിവരങ്ങൾ**:\n\n"
          "• പുതിയ പ്രൊഫൈലുകൾ 2 മുതൽ 24 മണിക്കൂറിനുള്ളിൽ അഡ്മിൻ പരിശോധിച്ച് അപ്രൂവ് ചെയ്യുന്നതാണ്.\n"
          "• നിങ്ങളുടെ തിരിച്ചറിയൽ രേഖയും (ID) തറവാട് വിവരങ്ങളും അപ്‌ലോഡ് ചെയ്തിട്ടുണ്ടെന്ന് ഉറപ്പുവരുത്തുക.\n"
          "• ഏറ്റവും പുതിയ വിവരങ്ങൾ അറിയാൻ Matches സ്ക്രീനിലെ 'Check Status' ബട്ടൺ അമർത്തുക.\n\n"
          "അടിയന്തര സഹായത്തിന് താഴെയുള്ള 'ലൈവ് അഡ്മിനെ വിളിക്കുക' അമർത്തുകയോ +91 81290 57934 എന്ന നമ്പറിൽ വിളിക്കുകയോ ചെയ്യുക.";
    }

    // 2. Contact Unlock / Payment
    if (cleanQuery.contains("contact") ||
        cleanQuery.contains("unlock") ||
        cleanQuery.contains("49") ||
        cleanQuery.contains("payment") ||
        cleanQuery.contains("pay") ||
        cleanQuery.contains("fee") ||
        cleanQuery.contains("cashfree") ||
        cleanQuery.contains("നമ്പർ") ||
        cleanQuery.contains("ഫോൺ") ||
        cleanQuery.contains("പണം") ||
        cleanQuery.contains("അൺലോക്ക്") ||
        cleanQuery.contains("ഫീസ്")) {
      if (!isMalayalam) {
        return "💳 **Contact Unlock Fee (₹49)**:\n\n"
            "• To view candidate contact details, pay a one-time platform fee of ₹49 via Cashfree.\n"
            "• Once unlocked, the contact remains permanently in your Unlocked List.\n"
            "• You do not need to pay repeatedly for the same profile.\n\n"
            "Need help with payment? Tap 'Talk to Live Admin' or call +91 81290 57934.";
      }
      return "💳 **കോൺടാക്റ്റ് അൺലോക്ക് ഫീസ് (₹49)**:\n\n"
          "• ഒരു അംഗത്തിന്റെ ഫോൺ നമ്പർ കാണുന്നതിന് Cashfree വഴി ₹49 ഒറ്റത്തവണ പ്ലാറ്റ്‌ഫോം ഫീസ് നൽകേണ്ടതാണ്.\n"
          "• ഒരിക്കൽ അൺലോക്ക് ചെയ്താൽ ആ കോൺടാക്റ്റ് നിങ്ങളുടെ അൺലോക്ക്ഡ് ലിസ്റ്റിൽ എപ്പോഴും ലഭ്യമായിരിക്കും.\n"
          "• ഇതിനായി വീണ്ടും പണം നൽകേണ്ടതില്ല.\n\n"
          "സഹായത്തിനായി 'ലൈവ് അഡ്മിനെ വിളിക്കുക' അമർത്തുക അല്ലെങ്കിൽ +91 81290 57934 എന്ന നമ്പറിൽ ബന്ധപ്പെടുക.";
    }

    // 3. Tharavadu / Clan
    if (cleanQuery.contains("tharavadu") ||
        cleanQuery.contains("clan") ||
        cleanQuery.contains("lineage") ||
        cleanQuery.contains("moiety") ||
        cleanQuery.contains("gotra") ||
        cleanQuery.contains("തറവാട്") ||
        cleanQuery.contains("കുലം") ||
        cleanQuery.contains("പന്തി")) {
      if (!isMalayalam) {
        return "🛡️ **Tharavadu & Kinship Rules**:\n\n"
            "• Both Father's and Mother's Tharavadu are strictly required.\n"
            "• By Kurichiyar matrilineal tradition, marriage between identical maternal Tharavadu (same moiety) is not permitted.\n"
            "• Use the in-app Lineage Checker in the Matches screen to test compatibility.\n\n"
            "Questions about Tharavadu? Tap 'Talk to Live Admin'.";
      }
      return "🛡️ **തറവാട് / കുലം നിയമങ്ങൾ**:\n\n"
          "• അച്ഛന്റെ തറവാടും അമ്മയുടെ തറവാടും നൽകേണ്ടത് നിർബന്ധമാണ്.\n"
          "• സമുദായ ആചാരപ്രകാരം ഒരേ അമ്മ തറവാട്ടിൽ നിന്നുള്ള വിവാഹം അനുവദനീയമല്ല.\n"
          "• പൊരുത്തം തത്സമയം പരിശോധിക്കാൻ Matches സ്ക്രീനിലെ Lineage Checker ഉപയോഗിക്കുക.\n\n"
          "സംശയങ്ങൾ ഉണ്ടെങ്കിൽ അഡ്മിനെ ബന്ധപ്പെടുക.";
    }

    // 4. No Matches
    if (cleanQuery.contains("no matches") ||
        cleanQuery.contains("match") ||
        cleanQuery.contains("empty") ||
        cleanQuery.contains("showing") ||
        cleanQuery.contains("കണ്ടെത്താൻ") ||
        cleanQuery.contains("മാച്ച്") ||
        cleanQuery.contains("കാണുന്നില്ല")) {
      if (!isMalayalam) {
        return "🔍 **No Matches Showing?**:\n\n"
            "• Make sure your profile has been approved by the Admin.\n"
            "• Review your partner preferences (age range, clan, education).\n"
            "• Only compatible profiles conforming to custom rules are shown.\n\n"
            "Contact Admin for assistance: Tap 'Talk to Live Admin'.";
      }
      return "🔍 **മാച്ചുകൾ കാണിക്കുന്നില്ലേ?**:\n\n"
          "• നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിൻ അപ്രൂവ് ചെയ്തിട്ടുണ്ടെന്ന് ഉറപ്പാക്കുക.\n"
          "• നിങ്ങളുടെ പാർട്ണർ മുൻഗണനകൾ (പ്രായം, പന്തി/മതം) പരിശോധിക്കുക.\n"
          "• തറവാട് പൊരുത്ത നിയമങ്ങൾ അനുസരിച്ച് അനുയോജ്യമായ പ്രൊഫൈലുകൾ മാത്രമേ ലഭ്യമാകൂ.\n\n"
          "സഹായത്തിനായി 'ലൈവ് അഡ്മിനെ വിളിക്കുക' ബട്ടൺ അമർത്തുക.";
    }

    // 5. Photo & Profile Edit
    if (cleanQuery.contains("photo") ||
        cleanQuery.contains("edit") ||
        cleanQuery.contains("detail") ||
        cleanQuery.contains("picture") ||
        cleanQuery.contains("image") ||
        cleanQuery.contains("ഫോട്ടോ") ||
        cleanQuery.contains("മാറ്റുക") ||
        cleanQuery.contains("എഡിറ്റ്")) {
      if (!isMalayalam) {
        return "📸 **Profile & Photo Updates**:\n\n"
            "• Navigate to the Profile tab and choose 'Edit Profile'.\n"
            "• Upload clear, modest portraits of yourself.\n"
            "• Your updates will be saved immediately.";
      }
      return "📸 **പ്രൊഫൈൽ & ഫോട്ടോ മാറ്റാൻ**:\n\n"
          "• പ്രൊഫൈൽ ടാബിൽ പോയി 'Edit Profile' തിരഞ്ഞെടുക്കുക.\n"
          "• വ്യക്തമായ ഫോട്ടോകൾ അപ്‌ലോഡ് ചെയ്യുക.\n"
          "• മാറ്റങ്ങൾ വരുത്തിയ ഉടൻ സേവ് ആകുന്നതാണ്.";
    }

    // 6. Live Admin Escalation
    if (cleanQuery.contains("talk to live admin") ||
        cleanQuery.contains("live admin") ||
        cleanQuery.contains("call admin") ||
        cleanQuery.contains("admin") ||
        cleanQuery.contains("human") ||
        cleanQuery.contains("executive") ||
        cleanQuery.contains("person") ||
        cleanQuery.contains("call") ||
        cleanQuery.contains("അഡ്മിൻ") ||
        cleanQuery.contains("സഹായം") ||
        cleanQuery.contains("വിളിക്കുക") ||
        cleanQuery.contains("കോൾ") ||
        cleanQuery.contains("സംസാരിക്കുക")) {
      if (!isMalayalam) {
        return "👨‍💼 **Live Admin Support Connected**:\n\n"
            "Connecting you directly to our Support Desk... The Admin has been alerted.\n\n"
            "📞 Direct Phone: +91 81290 57934\n"
            "Tap 'Talk to Live Admin' below to initiate the call right now.";
      }
      return "👨‍💼 **കസ്റ്റമർ സപ്പോർട്ട് / ലൈവ് അഡ്മിൻ**:\n\n"
          "നിങ്ങളെ സപ്പോർട്ട് ടീമുമായി നേരിട്ട് ബന്ധപ്പെടുത്തുന്നു. അഡ്മിന് ഫയർബേസ് വഴി ലൈവ് കോൾ അറിയിപ്പ് നൽകിയിട്ടുണ്ട്.\n\n"
          "📞 നേരിട്ട് വിളിക്കാൻ: +91 81290 57934\n"
          "താഴെയുള്ള 'ലൈവ് അഡ്മിനെ വിളിക്കുക' ബട്ടൺ അമർത്തി ഉടൻ സംസാരിക്കാം.";
    }

    // 7. Conversational Fallback & Clarifying Follow-up (No Dead-Ends)
    if (!isMalayalam) {
      return "🤝 I would love to help you with that! To give you the most accurate answer, could you please clarify what you're looking for?\n\n"
          "• **Tharavadu & Kinship Matching**: Are you inquiring about maternal clan (Panthi) compatibility or searching for matching profiles under a specific Tharavadu?\n"
          "• **Profile & Registration**: Need assistance with profile approval, age/family details, or photo updates?\n"
          "• **Contact & Admin Support**: Looking to unlock phone numbers (₹49) or speak directly with an Admin?\n\n"
          "💬 Please reply with your Tharavadu name or specific question, and I'll assist you right away! (You can also tap 'Talk to Live Admin' below to call directly).";
    }
    return "🤝 നിങ്ങളുടെ ചോദ്യത്തിന് ഏറ്റവും അനുയോജ്യമായ മറുപടി നൽകാൻ ഞാൻ സഹായിക്കാം. താങ്കൾ താഴെ പറയുന്നവയിൽ ഏതിനെക്കുറിച്ചാണ് പ്രധാനമായും അറിയാൻ ആഗ്രഹിക്കുന്നത്?\n\n"
        "• **തറവാട് & മാച്ചിംഗ് ആലോചനകൾ**: അമ്മ തറവാട് (പന്തി) പൊരുത്തം അറിയാനാണോ, അതോ ഒരു പ്രത്യേക തറവാട്ടിലെ അനുയോജ്യമായ പ്രൊഫൈലുകൾ കാണാനാണോ?\n"
        "• **പ്രൊഫൈൽ വിവരങ്ങൾ**: പ്രൊഫൈൽ അപ്രൂവൽ, വയസ്സ്, കുടുംബ വിവരങ്ങൾ, അല്ലെങ്കിൽ ഫോട്ടോ മാറ്റുന്നതിനെക്കുറിച്ചാണോ?\n"
        "• **ഫോൺ നമ്പർ & അഡ്മിൻ സഹായം**: ഫോൺ നമ്പർ അൺലോക്ക് ചെയ്യാനാണോ (₹49), അതോ അഡ്മിനുമായി നേരിട്ട് സംസാരിക്കാനാണോ?\n\n"
        "💬 ദയവായി നിങ്ങളുടെ തറവാട്ടുപേരോ ആവശ്യമുള്ള വിവരമോ ഒന്നുകൂടി വ്യക്തമാക്കാമോ? സഹായിക്കാൻ ഞാൻ തയ്യാറാണ്!";
  }

  /// Check if query triggers live admin escalation
  bool isEscalationRequested(String query) {
    final q = query.trim().toLowerCase();
    return q.contains("talk to live admin") ||
        q.contains("live admin") ||
        q.contains("call admin") ||
        q.contains("human") ||
        q.contains("executive") ||
        q.contains("person") ||
        q.contains("call") ||
        q.contains("support call") ||
        q.contains("അഡ്മി") ||
        q.contains("സഹാ") ||
        q.contains("വിളി") ||
        q.contains("കോൾ") ||
        q.contains("സംസാരി") ||
        q == "admin";
  }

  /// Instant Fast-Path check: determines if the user's query can be answered
  /// in 0ms locally using verified community rules, quick action chips, or predefined intents,
  /// completely avoiding network lag or timeouts.
  bool hasDirectMatch(String userQuery) {
    final cleanQuery = userQuery.trim().toLowerCase();

    // 1. Quick action chips
    for (final chip in quickActionChips) {
      if (cleanQuery == chip.trim().toLowerCase() ||
          cleanQuery.contains(chip.trim().toLowerCase())) {
        return true;
      }
    }
    for (final chip in englishChips) {
      if (cleanQuery == chip.trim().toLowerCase() ||
          cleanQuery.contains(chip.trim().toLowerCase())) {
        return true;
      }
    }

    // 2. Tharavadu matching queries
    if (cleanQuery.contains("തറവാട് മാച്ചിംഗ്") ||
        cleanQuery.contains("തറവാട് പൊരുത്തം") ||
        cleanQuery.contains("മാച്ചിംഗ് പ്രൊഫൈലുകൾ") ||
        cleanQuery.contains("tharavadu matching") ||
        cleanQuery.contains("matching profiles")) {
      return true;
    }

    // 3. User answering "No" to joining family/clan
    if (cleanQuery == 'no' ||
        cleanQuery == 'അല്ല' ||
        cleanQuery == 'വേണ്ട' ||
        cleanQuery == 'താല്പര്യമില്ല' ||
        cleanQuery.contains('താല്പര്യമില്ല') ||
        cleanQuery.contains('no clan') ||
        cleanQuery.contains('not interested')) {
      return true;
    }

    // 4. Greetings
    if (cleanQuery == 'hi' ||
        cleanQuery == 'hello' ||
        cleanQuery == 'ഹലോ' ||
        cleanQuery == 'നമസ്കാരം' ||
        cleanQuery == 'ഹായ്' ||
        cleanQuery == 'start' ||
        cleanQuery == 'തുടങ്ങുക') {
      return true;
    }

    // 5. Approval inquiries
    if (cleanQuery.contains("അപ്രൂവൽ") ||
        cleanQuery.contains("approval") ||
        cleanQuery.contains("പെൻഡിങ്") ||
        cleanQuery.contains("pending") ||
        cleanQuery.contains("എപ്പോഴാണ്") ||
        cleanQuery.contains("പ്രൊഫൈൽ ആക്ടീവ്")) {
      return true;
    }

    // 6. Payment & contact unlock
    if (cleanQuery.contains("49") ||
        cleanQuery.contains("₹49") ||
        cleanQuery.contains("പണം") ||
        cleanQuery.contains("payment") ||
        cleanQuery.contains("ഫോൺ നമ്പർ") ||
        cleanQuery.contains("അൺലോക്ക്") ||
        cleanQuery.contains("unlock") ||
        cleanQuery.contains("നമ്പർ കാണാൻ") ||
        cleanQuery.contains("contact")) {
      return true;
    }

    // 7. Clan & Panthi custom rules
    if (cleanQuery.contains("നിയമങ്ങൾ") ||
        cleanQuery.contains("rules") ||
        cleanQuery.contains("പന്തി") ||
        cleanQuery.contains("moiety") ||
        cleanQuery.contains("കുലം") ||
        cleanQuery.contains("ഗോത്രം") ||
        cleanQuery.contains("മാറ്റാൻ") ||
        cleanQuery.contains("തറവാട് തിരുത്തുക")) {
      return true;
    }

    // 8. No matches showing
    if (cleanQuery.contains("മാച്ചുകൾ കാണുന്നില്ലേ") ||
        cleanQuery.contains("മാച്ചുകൾ കാണുന്നില്ല") ||
        cleanQuery.contains("മാച്ചുകൾ ഇല്ല") ||
        cleanQuery.contains("no matches") ||
        cleanQuery.contains("മത്സരങ്ങൾ")) {
      return true;
    }

    // 9. Photos & editing profile details
    if (cleanQuery.contains("ഫോട്ടോ") ||
        cleanQuery.contains("photo") ||
        cleanQuery.contains("എഡിറ്റ്") ||
        cleanQuery.contains("edit") ||
        cleanQuery.contains("വിവരങ്ങൾ മാറ്റാൻ") ||
        cleanQuery.contains("ചിത്രം")) {
      return true;
    }

    // 10. Live admin escalation
    if (isEscalationRequested(cleanQuery)) {
      return true;
    }

    return false;
  }
}
