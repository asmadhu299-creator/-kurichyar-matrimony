import 'package:flutter/material.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/script_purity.dart';

/// Single-language translation helper for Registration UI (Malayalam, English, Hindi).
/// Guarantees zero language mixing across Steps 1 through 9 including dropdowns & options.
class RegistrationLocalizer {
  static String lang(BuildContext context) =>
      appLangCode(resolveAppLang(context));

  static String tr(
    BuildContext context, {
    required String ml,
    required String en,
    String? hi,
  }) {
    final active = resolveAppLang(context);
    final raw = switch (active) {
      AppLang.ml => ml,
      AppLang.hi => (hi != null && hi.isNotEmpty) ? hi : defaultPureFallback(AppLang.hi),
      AppLang.en => en,
    };
    return enforceScriptPurity(raw, active);
  }

  // --- Header & Progress ---
  static String stepProgress(BuildContext context, int current, int total) =>
      tr(context, ml: 'ഘട്ടം $current / $total', en: 'Step $current of $total', hi: 'चरण $current / $total');

  static String percentDone(BuildContext context, int pct) =>
      tr(context, ml: '$pct% പൂർത്തിയായി', en: '$pct% Completed', hi: '$pct% पूर्ण');

  static String createProfile(BuildContext context) =>
      tr(context, ml: 'പ്രൊഫൈൽ സൃഷ്ടിക്കുക', en: 'Create Profile', hi: 'प्रोफाइल बनाएं');

  static String languageSelection(BuildContext context) =>
      tr(context, ml: 'ഭാഷ തിരഞ്ഞെടുക്കുക', en: 'Select Language', hi: 'भाषा चुनें');

  static String officialRegistrationHeader(BuildContext context) =>
      tr(
        context,
        ml: 'കുറിച്യർ മാട്രിമോണി • ഔദ്യോഗിക രജിസ്ട്രേഷൻ',
        en: 'Kurichiyar Matrimony • Official Registration',
        hi: 'कुरिचियार मैट्रिमोनी • आधिकारिक पंजीकरण',
      );

  // --- Bottom Navigation Bar ---
  static String back(BuildContext context) =>
      tr(context, ml: 'പിന്നോട്ട്', en: 'Back', hi: 'पीछे');

  static String nextStep(BuildContext context) =>
      tr(context, ml: 'അടുത്ത ഘട്ടം', en: 'Next Step', hi: 'अगला चरण');

  static String submitProfile(BuildContext context) =>
      tr(context, ml: 'അപേക്ഷ സമർപ്പിക്കുക', en: 'Submit Profile', hi: 'आवेदन जमा करें');

  static String alreadyHaveAccount(BuildContext context) =>
      tr(context, ml: 'ഇതിനകം അക്കൗണ്ട് ഉണ്ടോ? ', en: 'Already have an account? ', hi: 'पहले से खाता है? ');

  static String logIn(BuildContext context) =>
      tr(context, ml: 'ലോഗിൻ', en: 'Log In', hi: 'लॉग इन');

  static String guestPage(BuildContext context) =>
      tr(context, ml: 'ഗസ്റ്റ് പേജ്', en: 'Guest Page', hi: 'गेस्ट पेज');

  // --- Step 1 Fields & OTP ---
  static String fatherName(BuildContext context) =>
      tr(context, ml: 'അച്ഛന്റെ പേര്', en: "Father's Name", hi: 'पिता का नाम');

  static String motherName(BuildContext context) =>
      tr(context, ml: 'അമ്മയുടെ പേര്', en: "Mother's Name", hi: 'माता का नाम');

  static String deceasedLate(BuildContext context) =>
      tr(context, ml: 'അന്തരിച്ചു', en: 'Late', hi: 'दिवंगत');

  static String mobilePhone(BuildContext context) =>
      tr(context, ml: 'മൊബൈൽ നമ്പർ', en: 'Mobile Number', hi: 'मोबाइल नंबर');

  static String mobilePhoneHelper(BuildContext context) =>
      tr(
        context,
        ml: '10 അക്ക മൊബൈൽ നമ്പർ',
        en: '10-Digit Communication Mobile Number',
        hi: '10-अंकों का संचार मोबाइल नंबर',
      );

  static String continueGoogle(BuildContext context) =>
      tr(context, ml: 'ഗൂഗിൾ വഴി തുടരുക', en: 'Continue with Google', hi: 'Google के साथ जारी रखें');

  static String sendOtpTo(BuildContext context, String email) =>
      tr(
        context,
        ml: 'ഈ ഇമെയിലിലേക്ക് ($email) ഒടിപി അയക്കുക',
        en: 'Send OTP to $email',
        hi: 'इस ईमेल ($email) पर ओटीपी भेजें',
      );

  static String otpSentTo(BuildContext context, String email) =>
      tr(context, ml: 'ഒടിപി അയച്ചു: $email', en: 'OTP Sent: $email', hi: 'ओटीपी भेजा गया: $email');

  static String otpVerifiedSuccess(BuildContext context) =>
      tr(
        context,
        ml: 'ഇമെയിൽ ഒടിപി വെരിഫിക്കേഷൻ പൂർത്തിയായി! ✓',
        en: 'Email Verification Completed Successfully! ✓',
        hi: 'ईमेल सत्यापन सफलतापूर्वक पूरा हुआ! ✓',
      );

  static String change(BuildContext context) =>
      tr(context, ml: 'മാറ്റുക', en: 'Change', hi: 'बदलें');

  static String verifyOtp(BuildContext context) =>
      tr(context, ml: 'ഒടിപി സ്ഥിരീകരിക്കുക', en: 'Verify OTP', hi: 'ओटीपी सत्यापित करें');

  static String resend(BuildContext context) =>
      tr(context, ml: 'വീണ്ടും അയക്കുക', en: 'Resend', hi: 'पुनः भेजें');

  static String emailVerificationHeader(BuildContext context) =>
      tr(context, ml: 'ഇമെയിൽ ഒടിപി വെരിഫിക്കേഷൻ', en: 'Email OTP Verification', hi: 'ईमेल ओटीपी सत्यापन');

  static String selectedEmail(BuildContext context, String email) =>
      tr(context, ml: 'തിരഞ്ഞെടുത്ത ഇമെയിൽ: $email', en: 'Selected Email: $email', hi: 'चयनित ईमेल: $email');

  static String selectViaGoogle(BuildContext context) =>
      tr(context, ml: 'ഗൂഗിൾ വഴി തിരഞ്ഞെടുക്കുക', en: 'Choose via Google', hi: 'Google के माध्यम से चुनें');

  static String changeEdit(BuildContext context) =>
      tr(context, ml: 'മാറ്റുക / എഡിറ്റ്', en: 'Change / Edit', hi: 'बदलें / संपादित करें');

  static String enterReceivedOtpMsg(BuildContext context) =>
      tr(context, ml: 'ലഭിച്ച 6-അക്ക ഒടിപി നൽകുക:', en: 'Enter the received 6-character OTP:', hi: 'प्राप्त 6-अंकीय ओटीपी दर्ज करें:');

  static String verifyingProgress(BuildContext context) =>
      tr(context, ml: 'പരിശോധിക്കുന്നു...', en: 'Verifying...', hi: 'सत्यापित कर रहा है...');

  static String enterValidEmailAlert(BuildContext context) =>
      tr(context, ml: 'സാധുവായ ഒരു ഇമെയിൽ വിലാസം നൽകുക', en: 'Please enter a valid email address', hi: 'कृपया एक वैध ईमेल पता दर्ज करें');

  static String selectEmailInstruction(BuildContext context) =>
      tr(context, ml: 'ദയവായി നിങ്ങളുടെ ഇമെയിൽ വിലാസം നൽകുക.', en: 'Please select or enter your email address.', hi: 'कृपया अपना ईमेल पता चुनें या दर्ज करें।');

  static String emailConnectedMsg(BuildContext context, String email) =>
      tr(context, ml: 'ഗൂഗിൾ ഇമെയിൽ ബന്ധിപ്പിച്ചു: $email.', en: 'Google Email connected: $email.', hi: 'गूगल ईमेल जुड़ा: $email.');

  static String enterOtpError(BuildContext context) =>
      tr(context, ml: 'ദയവായി ഒടിപി നൽകുക', en: 'Please enter OTP', hi: 'कृपया ओटीपी दर्ज करें');

  static String invalidOtpError(BuildContext context) =>
      tr(context, ml: 'നൽകിയ ഒടിപി തെറ്റാണ്! വീണ്ടും ശ്രമിക്കുക.', en: 'Invalid OTP code! Please try again.', hi: 'अमान्य ओटीपी कोड! कृपया पुनः प्रयास करें।');

  static String dobHeader(BuildContext context) =>
      tr(context, ml: 'ജനനത്തീയതി തിരഞ്ഞെടുക്കുക', en: 'Select Date of Birth', hi: 'जन्म तिथि चुनें');

  static String chooseViaGoogleHint(BuildContext context) =>
      tr(context, ml: 'ഗൂഗിൾ വഴി തിരഞ്ഞെടുക്കുക', en: 'Choose with Google', hi: 'Google के साथ चुनें');

  static String emailLabel(BuildContext context) =>
      tr(context, ml: 'ഇമെയിൽ വിലാസം', en: 'Email Address', hi: 'ईमेल पता');

  static String yes(BuildContext context) =>
      tr(context, ml: 'അതെ', en: 'Yes', hi: 'हाँ');

  static String no(BuildContext context) =>
      tr(context, ml: 'അല്ല', en: 'No', hi: 'नहीं');

  // --- Step 3 Location & Living Preferences ---
  static String step3Subtitle(BuildContext context) =>
      tr(
        context,
        ml: 'നിങ്ങളുടെ നിലവിലെ സ്ഥലവിവരങ്ങളും താമസ സൗകര്യത്തെക്കുറിച്ചുള്ള താല്പര്യങ്ങളും താഴെ നൽകുക.',
        en: 'Enter your current location details and living preferences below.',
        hi: 'कृपया अपने वर्तमान स्थान विवरण और रहने की प्राथमिकताएं नीचे दर्ज करें।',
      );

  static String step3Header(BuildContext context) =>
      tr(
        context,
        ml: 'ഘട്ടം 3: ലൊക്കേഷൻ & താമസ സൗകര്യങ്ങൾ',
        en: 'Step 3: Location & Living Preferences',
        hi: 'चरण 3: स्थान और रहने की प्राथमिकताएं',
      );

  static String smartLocationHeader(BuildContext context) =>
      tr(context, ml: 'സ്മാർട്ട് ലൊക്കേഷൻ', en: 'Smart Location', hi: 'स्मार्ट स्थान');

  static String digipinLabel(BuildContext context) =>
      tr(context, ml: 'ഡിജിപിൻ', en: 'DIGIPIN (Optional)', hi: 'डिजिपिन (वैकल्पिक)');

  static String digipinHelper(BuildContext context) =>
      tr(
        context,
        ml: 'വീട്ടിലിരുന്നാണ് രജിസ്റ്റർ ചെയ്യുന്നതെങ്കിൽ ലൊക്കേഷൻ ബട്ടൺ അമർത്തുക, അല്ലെങ്കിൽ വീടിന്റെ ഡിജിപിൻ നൽകുക',
        en: 'Tap GPS button if registering from home, or enter your household DIGIPIN',
        hi: 'यदि घर से पंजीकरण कर रहे हैं तो स्थान बटन दबाएं, या अपने घर का डिजिपिन दर्ज करें',
      );

  static String pincodeLabel(BuildContext context) =>
      tr(context, ml: 'പിൻകോഡ് *', en: 'Pincode *', hi: 'पिनकोड *');

  static String pincodeHint(BuildContext context) =>
      tr(context, ml: '6 അക്ക പിൻകോഡ് നൽകുക', en: 'Enter 6-digit Pincode', hi: '6-अंकीय पिनकोड दर्ज करें');

  static String postOfficeLabel(BuildContext context) =>
      tr(context, ml: 'പോസ്റ്റ് ഓഫീസ് / പ്രദേശം *', en: 'Post Office / Area *', hi: 'डाकघर / क्षेत्र *');

  static String panchayathLabel(BuildContext context) =>
      tr(context, ml: 'ഗ്രാമപഞ്ചായത്ത്', en: 'Grama Panchayath', hi: 'ग्राम पंचायत');

  static String talukLabel(BuildContext context) =>
      tr(context, ml: 'താലൂക്ക് / സബ് ഡിസ്ട്രിക്റ്റ്', en: 'Taluk / Sub-District', hi: 'तालुका / उप-जिला');

  static String districtLabel(BuildContext context) =>
      tr(context, ml: 'ജില്ല', en: 'District', hi: 'जिला');

  static String livingPrefHeader(BuildContext context) =>
      tr(context, ml: 'താമസ സൗകര്യ മുൻഗണനകൾ', en: 'Living Preferences', hi: 'रहने की प्राथमिकताएं');

  static String brideStayLabel(BuildContext context) =>
      tr(
        context,
        ml: 'ഭർത്താവിന്റെ വീട്ടിൽ താമസിക്കാൻ താല്പര്യമുണ്ടോ?',
        en: "Willing to stay at husband's house?",
        hi: 'क्या पति के घर रहने के लिए तैयार हैं?',
      );

  // --- Step 4 Career & Lifestyle Habits ---
  static String step4Title(BuildContext context) =>
      tr(context, ml: 'ജോലി & ശീലങ്ങൾ', en: 'Job & Lifestyle Habits', hi: 'नौकरी और जीवनशैली आदतें');

  static String step4Subtitle(BuildContext context) =>
      tr(
        context,
        ml: 'നിങ്ങൾക്ക് ഏറ്റവും അനുയോജ്യമായ ജീവിതപങ്കാളിയെ കണ്ടെത്താൻ നിങ്ങളുടെ തൊഴിൽ വിവരങ്ങളും ജീവിതശൈലിയും കൃത്യമായി രേഖപ്പെടുത്തേണ്ടത് നിർബന്ധമാണ്.',
        en: 'Accurate details about your occupation and lifestyle help find your best match.',
        hi: 'आपके व्यवसाय और जीवनशैली के सटीक विवरण आपके लिए सबसे अच्छा जीवनसाथी खोजने में मदद करते हैं।',
      );

  static String careerSectorLabel(BuildContext context) =>
      tr(context, ml: 'ജോലി മേഖല', en: 'Occupation Sector', hi: 'नौकरी का क्षेत्र');

  static String careerSectorHelper(BuildContext context) =>
      tr(
        context,
        ml: 'നിങ്ങളുടെ നിലവിലെ തൊഴിലോ വരുമാനമാർഗ്ഗമോ വ്യക്തമാക്കുക.',
        en: 'Specify your current job, profession, or income source.',
        hi: 'अपनी वर्तमान नौकरी, पेशा या आय का स्रोत निर्दिष्ट करें।',
      );

  static String businessDetailLabel(BuildContext context) =>
      tr(context, ml: 'ഏത് തരം ബിസിനസ്സ്?', en: 'Type of Business', hi: 'व्यवसाय का प्रकार');

  static String otherJobLabel(BuildContext context) =>
      tr(context, ml: 'ഏത് തരം ജോലി?', en: 'Type of Job', hi: 'नौकरी का प्रकार');

  static String specificJobDetailsLabel(BuildContext context) =>
      tr(
        context,
        ml: 'ജോലിയുടെ ലളിതമായ വിവരങ്ങൾ',
        en: 'Specific Job Details / Role',
        hi: 'विशिष्ट नौकरी विवरण / भूमिका',
      );

  static String specificJobDetailsHint(BuildContext context) =>
      tr(
        context,
        ml: 'ഉദാ: ഗവൺമെന്റ് പ്രൈമറി സ്കൂൾ ടീച്ചർ, പ്ലാന്റേഷൻ ഉടമ',
        en: 'e.g. Govt Primary School Teacher, Plantation Owner',
        hi: 'जैसे सरकारी प्राथमिक विद्यालय शिक्षक, वृक्षारोपण मालिक',
      );

  static String selectRoleOption(BuildContext context) =>
      tr(context, ml: 'തൊഴിൽ തസ്തികകൾ', en: 'Role Suggestions', hi: 'भूमिका सुझाव');

  static String habitsTitle(BuildContext context) =>
      tr(context, ml: 'ശീലങ്ങൾ', en: 'Lifestyle Habits', hi: 'जीवनशैली आदतें');

  static String habitsSubtitle(BuildContext context) =>
      tr(
        context,
        ml: 'പരസ്പര വിശ്വാസത്തിനും സുതാര്യതയ്ക്കുമായി നിങ്ങളുടെ ശീലങ്ങൾ സത്യസന്ധമായി രേഖപ്പെടുത്തുക.',
        en: 'Honest details help build mutual trust and transparency.',
        hi: 'ईमानदार विवरण आपसी विश्वास और पारदर्शिता बनाने में मदद करते हैं।',
      );

  static String smokingLabel(BuildContext context) =>
      tr(context, ml: 'പുകവലി', en: 'Smoking Habit', hi: 'धूम्रपान की आदत');

  static String drinkingLabel(BuildContext context) =>
      tr(context, ml: 'മദ്യപാനം', en: 'Drinking Habit', hi: 'शराब पीने की आदत');

  static String hobbiesTitle(BuildContext context) =>
      tr(context, ml: 'ഹോബികൾ', en: 'Hobbies & Interests', hi: 'शौक और रुचियां');

  static String hobbiesSubtitle(BuildContext context) =>
      tr(
        context,
        ml: 'നിങ്ങളുടെ ഇഷ്ടങ്ങളും താല്പര്യങ്ങളും പങ്കുവെക്കുന്നത് സമാന ചിന്താഗതിയുള്ളവരെ കണ്ടെത്താൻ സഹായിക്കും.',
        en: 'Sharing your hobbies helps find like-minded matches.',
        hi: 'अपने शौक साझा करने से समान विचारधारा वाले मैच खोजने में मदद मिलती है।',
      );

  static String otherHobbiesLabel(BuildContext context) =>
      tr(context, ml: 'മറ്റു ഹോബികൾ', en: 'Other Hobbies', hi: 'अन्य शौक');

  static String otherHobbiesHint(BuildContext context) =>
      tr(context, ml: 'ഉദാ: ഫോട്ടോഗ്രാഫി, ഗാർഡനിംഗ്', en: 'e.g. Photography, Gardening', hi: 'जैसे फोटोग्राफी, बागवानी');

  // --- Step 5 Marital History ---
  static String remarriageQuestionLabel(BuildContext context) =>
      tr(
        context,
        ml: 'പുനർവിവാഹം ആലോചിക്കുന്നുണ്ടോ?',
        en: 'Open to Remarriage?',
        hi: 'क्या पुनर्विवाह पर विचार कर रहे हैं?',
      );

  static String remarriageHelper(BuildContext context) =>
      tr(
        context,
        ml: 'വിവാഹമോചിതരോ പങ്കാളി മരിച്ചവരോ ആയ ആലോചനകൾ സ്വീകരിക്കാൻ താല്പര്യമുണ്ടോ എന്ന് വ്യക്തമാക്കുക.',
        en: 'Specify if open to proposals from divorced or widowed candidates.',
        hi: 'निर्दिष्ट करें कि क्या तलाकशुदा या विधवा उम्मीदवारों के प्रस्तावों के लिए तैयार हैं।',
      );

  static String marriageTimelineLabel(BuildContext context) =>
      tr(
        context,
        ml: 'വിവാഹം നടത്താൻ ഉദ്ദേശിക്കുന്ന സമയം',
        en: 'Expected Marriage Timeline',
        hi: 'अपेक्षित विवाह समय सीमा',
      );

  static String marriageTimelineHelper(BuildContext context) =>
      tr(
        context,
        ml: 'വിവാഹം എത്ര സമയത്തിനുള്ളിൽ നടത്താൻ ആഗ്രഹിക്കുന്നു എന്ന് തിരഞ്ഞെടുക്കുക.',
        en: 'Select how soon you plan to finalize marriage.',
        hi: 'चुनें कि आप कितनी जल्दी शादी तय करने की योजना बना रहे हैं।',
      );

  static String noChildrenHistoryMsg(BuildContext context) =>
      tr(
        context,
        ml: 'ആദ്യ വിവാഹത്തിന് കുട്ടികളുടെ വിവരങ്ങൾ ആവശ്യമില്ല.',
        en: 'No children history required for First Marriage.',
        hi: 'प्रथम विवाह के लिए बच्चों के इतिहास की आवश्यकता नहीं है।',
      );

  static String marketingConsentTitle(BuildContext context) =>
      tr(
        context,
        ml: 'പ്രൊമോഷണൽ മാർക്കറ്റിംഗ് സന്ദേശങ്ങൾ ലഭിക്കാൻ താല്പര്യമുണ്ടോ?',
        en: 'Opt-in to receive promotional & matrimony updates?',
        hi: 'प्रचारात्मक और वैवाहिक अपडेट प्राप्त करने का विकल्प चुनें?',
      );

  // --- Step 7 Document Verification ---
  static String selectIdDocType(BuildContext context) =>
      tr(
        context,
        ml: 'തിരിച്ചറിയൽ രേഖയുടെ തരം തിരഞ്ഞെടുക്കുക',
        en: 'Select Identity Document Type',
        hi: 'पहचान पत्र का प्रकार चुनें',
      );

  static const String allowedIdCardsNote =
      '(ആധാർ കാർഡ്, പാൻ കാർഡ്, ഡ്രൈവിംഗ് ലൈസൻസ്, വോട്ടർ ഐഡി, പാസ്പോർട്ട് ഇവ മാത്രമേ പറ്റൂ)';

  static String enterIdNumberLabel(BuildContext context) =>
      tr(
        context,
        ml: 'തിരിച്ചറിയൽ നമ്പർ (ഓപ്ഷണൽ - തെറ്റുണ്ടെങ്കിൽ തിരുത്താം)',
        en: 'ID Document Number (Optional — Editable)',
        hi: 'पहचान संख्या (वैकल्पिक — संपादन योग्य)',
      );

  static String enterIdNumberHint(BuildContext context) =>
      tr(
        context,
        ml: 'ഫോട്ടോയിൽ നിന്ന് ഓട്ടോ-ഫിൽ ആകും അല്ലെങ്കിൽ ഇവിടെ നൽകാം',
        en: 'Auto-fills from photo, or enter/edit manually',
        hi: 'फ़ोटो से स्वतः भर जाएगा या मैन्युअल रूप से दर्ज करें',
      );

  static String uploadIdButton(BuildContext context, bool hasDoc, bool isUploading) {
    if (isUploading) return tr(context, ml: 'അപ്‌ലോഡ് ചെയ്യുന്നു...', en: 'Uploading...', hi: 'अपलोड हो रहा है...');
    if (hasDoc) return tr(context, ml: 'മാറ്റുക / റീ-അപ്‌ലോഡ് ചെയ്യുക', en: 'Change / Re-upload', hi: 'बदलें / पुनः अपलोड करें');
    return tr(context, ml: '📄 തിരിച്ചറിയൽ രേഖ അപ്‌ലോഡ് ചെയ്യുക', en: '📄 Upload ID Document', hi: '📄 पहचान पत्र अपलोड करें');
  }

  static String docAttachedSuccess(BuildContext context) =>
      tr(context, ml: 'രേഖ വിജയകരമായി അപ്‌ലോഡ് ചെയ്തു ✓', en: 'Document Attached Successfully ✓', hi: 'दस्तावेज़ सफलतापूर्वक संलग्न हुआ ✓');

  static String idDocSafetyNote(BuildContext context) =>
      tr(
        context,
        ml: 'യൂസർമാരുടെ സുരക്ഷ ഉറപ്പാക്കുന്നതിനായി സർക്കാർ അംഗീകൃത തിരിച്ചറിയൽ രേഖ അപ്‌ലോഡ് ചെയ്യേണ്ടത് നിർബന്ധമാണ്.',
        en: 'To ensure community safety, uploading a government-approved ID is required.',
        hi: 'समुदाय की सुरक्षा सुनिश्चित करने के लिए सरकार द्वारा स्वीकृत पहचान पत्र अपलोड करना आवश्यक है।',
      );

  // --- Step 9 Final Review & Agent ---
  static String agentReferenceHelper(BuildContext context) =>
      tr(
        context,
        ml: 'തദ്ദേശീയ ഏജന്റ് വഴിയാണ് നിങ്ങൾ രജിസ്റ്റർ ചെയ്യുന്നതെങ്കിൽ, അവരുടെ റെഫറൻസ് കോഡ് താഴെ നൽകുക. ഏജന്റ് കോഡുള്ള പ്രൊഫൈലുകൾ ഏജന്റ് ഡാഷ്‌ബോർഡ് വഴി അതിവേഗം അപ്രൂവ് ചെയ്യപ്പെടും.',
        en: 'If guided by a local Agent, enter their Reference Code below. Profiles with an Agent Code are processed faster through the local Agent Dashboard.',
        hi: 'यदि किसी स्थानीय एजेंट द्वारा निर्देशित किया गया है, तो नीचे उनका संदर्भ कोड दर्ज करें।',
      );

  static String agentCodeLabel(BuildContext context) =>
      tr(
        context,
        ml: 'ഏജന്റ് റെഫറൻസ് കോഡ് (ഐച്ഛികം)',
        en: 'Agent Reference Code (Optional)',
        hi: 'एजेंट संदर्भ कोड (वैकल्पिक)',
      );

  // Dynamic Dropdown & Option Translation
  static String getOptionLabel(String value, BuildContext context) {
    final trimmed = value.trim();

    // Default "Any" Option
    if (trimmed == 'Any' || trimmed == 'any' || trimmed == 'ഏതും' || trimmed == 'ഏതെങ്കിലും') {
      return tr(context, ml: 'ഏതും', en: 'Any', hi: 'कोई भी');
    }

    // ID Document Options
    if (trimmed == 'Aadhaar Card' || trimmed == 'ആധാർ കാർഡ്') {
      return tr(context, ml: 'ആധാർ കാർഡ്', en: 'Aadhaar Card', hi: 'आधार कार्ड');
    }
    if (trimmed == 'PAN Card' || trimmed == 'പാൻ കാർഡ്') {
      return tr(context, ml: 'പാൻ കാർഡ്', en: 'PAN Card', hi: 'पैन कार्ड');
    }
    if (trimmed == 'Driving Licence' || trimmed == 'ഡ്രൈവിംഗ് ലൈസൻസ്') {
      return tr(context, ml: 'ഡ്രൈവിംഗ് ലൈസൻസ്', en: 'Driving Licence', hi: 'ड्राइविंग लाइसेंस');
    }
    if (trimmed == 'Voter ID' || trimmed == 'വോട്ടർ ഐഡി') {
      return tr(context, ml: 'വോട്ടർ ഐഡി', en: 'Voter ID', hi: 'वोटर आईडी');
    }
    if (trimmed == 'Passport' || trimmed == 'പാസ്പോർട്ട്') {
      return tr(context, ml: 'പാസ്പോർട്ട്', en: 'Passport', hi: 'पासपोर्ट');
    }

    // Education Options
    if (trimmed == '1 മുതൽ 9 വരെ ക്ലാസ്സ് (പത്താം ക്ലാസിനു താഴെ)' || trimmed == 'Below 10th Class (1st to 9th)') {
      return tr(context, ml: '1 മുതൽ 9 വരെ ക്ലാസ്സ് (പത്താം ക്ലാസിനു താഴെ)', en: 'Below 10th Class (1st to 9th)', hi: '1 से 9वीं कक्षा');
    }
    if (trimmed == 'ഹൈസ്കൂൾ / എസ്.എസ്.എൽ.സി' || trimmed == 'ഹൈസ്കൂൾ' || trimmed == 'High School') {
      return tr(context, ml: 'ഹൈസ്കൂൾ', en: 'High School', hi: 'हाई स्कूल');
    }
    if (trimmed == 'ഹയർ സെക്കൻഡറി / പ്ലസ് ടൂ' || trimmed == 'ഹയർ സെക്കൻഡറി' || trimmed == 'Higher Secondary') {
      return tr(context, ml: 'ഹയർ സെക്കൻഡറി', en: 'Higher Secondary', hi: 'हायर सेकेंडरी');
    }
    if (trimmed == 'ഡിപ്ലോമ' || trimmed == 'Diploma') {
      return tr(context, ml: 'ഡിപ്ലോമ', en: 'Diploma', hi: 'डिप्लोमा');
    }
    if (trimmed == 'ബിരുദം' || trimmed == "Bachelor's Degree" || trimmed == 'Bachelors') {
      return tr(context, ml: 'ബിരുദം', en: "Bachelor's Degree", hi: 'स्नातक');
    }
    if (trimmed == 'ബിരുദാനന്തര ബിരുദം' || trimmed == "Master's Degree" || trimmed == 'Masters') {
      return tr(context, ml: 'ബിരുദാനന്തര ബിരുദം', en: "Master's Degree", hi: 'स्नातकोत्तर');
    }
    if (trimmed == 'ഡോക്ടറേറ്റ്' || trimmed == 'Doctorate') {
      return tr(context, ml: 'ഡോക്ടറേറ്റ്', en: 'Doctorate', hi: 'डॉक्टरेट');
    }
    if (trimmed == 'മറ്റുള്ളവ' || trimmed == 'Other' || trimmed == 'Others') {
      return tr(context, ml: 'മറ്റുള്ളവ', en: 'Other', hi: 'अन्य');
    }

    // Physical Status Options
    if (trimmed == 'Normal / Fit' || trimmed == 'സാധാരണ നിലയിൽ') {
      return tr(context, ml: 'സാധാരണ നിലയിൽ', en: 'Normal / Fit', hi: 'सामान्य');
    }
    if (trimmed == 'Differently Abled' || trimmed == 'ശാരീരിക വെല്ലുവിളികൾ നേരിടുന്നവർ') {
      return tr(context, ml: 'ശാരീരിക വെല്ലുവിളികൾ നേരിടുന്നവർ', en: 'Differently Abled', hi: 'दिव्यांग');
    }

    // Career Options
    if (trimmed == 'Government/Public Sector' || trimmed == 'Government Job' || trimmed == 'Government' || trimmed == 'സർക്കാർ മേഖല' || trimmed == 'സർക്കാർ ജോലി') {
      return tr(context, ml: 'സർക്കാർ മേഖല', en: 'Government / Public Sector', hi: 'सरकारी क्षेत्र');
    }
    if (trimmed == 'Private Sector' || trimmed == 'Private Job' || trimmed == 'Private' || trimmed == 'സ്വകാര്യ മേഖല') {
      return tr(context, ml: 'സ്വകാര്യ മേഖല', en: 'Private Sector', hi: 'निजी क्षेत्र');
    }
    if (trimmed == 'Business/Self Employed' || trimmed == 'Business/Self-Employed' || trimmed == 'Business' || trimmed == 'Self-Employed / Business' || trimmed == 'സ്വയം തൊഴിൽ / ബിസിനസ്സ്') {
      return tr(context, ml: 'സ്വയം തൊഴിൽ / ബിസിനസ്സ്', en: 'Business / Self-Employed', hi: 'व्यवसाय / स्व-रोजगार');
    }
    if (trimmed == 'Agriculture / Farming' || trimmed == 'Agriculture' || trimmed == 'കൃഷി') {
      return tr(context, ml: 'കൃഷി', en: 'Agriculture / Farming', hi: 'कृषि');
    }
    if (trimmed == 'Not Working' || trimmed == 'Unemployed' || trimmed == 'തൊഴിൽ ഇല്ല' || trimmed == 'തൊഴിൽരഹിതൻ/തൊഴിൽരഹിത') {
      return tr(context, ml: 'തൊഴിൽ ഇല്ല', en: 'Not Working', hi: 'बेरोजगार');
    }
    if (trimmed == 'Home Maker' || trimmed == 'വീട്ടമ്മ') {
      return tr(context, ml: 'വീട്ടമ്മ', en: 'Home Maker', hi: 'गृहणी');
    }
    if (trimmed == 'Preparing for PSC / Competitive Exams' || trimmed == 'പി.എസ്.സി / പരീക്ഷകൾക്ക് തയ്യാറെടുക്കുന്നു') {
      return tr(context, ml: 'പരീക്ഷകൾക്ക് തയ്യാറെടുക്കുന്നു', en: 'Competitive Exam Prep', hi: 'प्रतियोगी परीक्षा की तैयारी');
    }

    // Specific Role Options
    if (trimmed == 'Government Teacher' || trimmed == 'സർക്കാർ ടീച്ചർ') {
      return tr(context, ml: 'സർക്കാർ ടീച്ചർ', en: 'Government Teacher', hi: 'सरकारी शिक्षक');
    }
    if (trimmed == 'Police / Defense' || trimmed == 'പോലീസ് / ഡിഫൻസ്') {
      return tr(context, ml: 'പോലീസ് / ഡിഫൻസ്', en: 'Police / Defense', hi: 'पुलिस / रक्षा');
    }
    if (trimmed == 'Govt Medical / Doctor' || trimmed == 'ഗവ. മെഡിക്കൽ / ഡോക്ടർ') {
      return tr(context, ml: 'ഗവ. മെഡിക്കൽ / ഡോക്ടർ', en: 'Govt Medical / Doctor', hi: 'सरकारी डॉक्टर');
    }
    if (trimmed == 'Govt Engineer' || trimmed == 'ഗവ. എൻജിനീയർ') {
      return tr(context, ml: 'ഗവ. എൻജിനീയർ', en: 'Govt Engineer', hi: 'सरकारी इंजीनियर');
    }
    if (trimmed == 'Clerk / Admin' || trimmed == 'ഗവ. ക്ലർക്ക് / അഡ്മിൻ') {
      return tr(context, ml: 'ഗവ. ക്ലർക്ക് / അഡ്മിൻ', en: 'Govt Clerk / Admin', hi: 'सरकारी क्लर्क');
    }
    if (trimmed == 'IT / Software Engineer' || trimmed == 'ഐ.ടി / സോഫ്റ്റ്‌വെയർ എൻജിനീയർ') {
      return tr(context, ml: 'ഐ.ടി / സോഫ്റ്റ്‌വെയർ എൻജിനീയർ', en: 'IT / Software Engineer', hi: 'आईटी इंजीनियर');
    }
    if (trimmed == 'Private Teacher' || trimmed == 'പ്രൈവറ്റ് ടീച്ചർ') {
      return tr(context, ml: 'പ്രൈവറ്റ് ടീച്ചർ', en: 'Private Teacher', hi: 'प्राइवेट शिक्षक');
    }
    if (trimmed == 'Nurse / Healthcare' || trimmed == 'നഴ്സ് / ഹെൽത്ത്കെയർ') {
      return tr(context, ml: 'നഴ്സ് / ഹെൽത്ത്കെയർ', en: 'Nurse / Healthcare', hi: 'नर्स / स्वास्थ्य सेवा');
    }
    if (trimmed == 'Plantation Owner' || trimmed == 'എസ്റ്റേറ്റ് / പ്ലാന്റേഷൻ ഉടമ') {
      return tr(context, ml: 'എസ്റ്റേറ്റ് / പ്ലാന്റേഷൻ ഉടമ', en: 'Plantation Owner', hi: 'बागान मालिक');
    }

    // Remarriage Options
    if (trimmed == 'YES_WILLING' || trimmed == 'അതെ, താല്പര്യമുണ്ട്' || trimmed == 'അതെ') {
      return tr(context, ml: 'അതെ, താല്പര്യമുണ്ട്', en: 'Yes, Willing', hi: 'हाँ, तैयार हूँ');
    }
    if (trimmed == 'NO' || trimmed == 'NO_UNWILLING' || trimmed == 'ഇല്ല') {
      return tr(context, ml: 'ഇല്ല', en: 'No', hi: 'नहीं');
    }

    // District Options
    if (trimmed == 'Wayanad' || trimmed == 'വയനാട്') {
      return tr(context, ml: 'വയനാട്', en: 'Wayanad', hi: 'वायनाड');
    }
    if (trimmed == 'Kannur' || trimmed == 'കണ്ണൂർ') {
      return tr(context, ml: 'കണ്ണൂർ', en: 'Kannur', hi: 'कन्नूर');
    }
    if (trimmed == 'Kozhikode' || trimmed == 'കോഴിക്കോട്') {
      return tr(context, ml: 'കോഴിക്കോട്', en: 'Kozhikode', hi: 'कोझिकोड');
    }
    if (trimmed == 'Malappuram' || trimmed == 'മലപ്പുറം') {
      return tr(context, ml: 'മലപ്പുറം', en: 'Malappuram', hi: 'मलप्पुरम');
    }

    // Income Options
    if (trimmed == 'Below 2 Lakhs' || trimmed == '2 ലക്ഷത്തിന് താഴെ') {
      return tr(context, ml: '2 ലക്ഷത്തിന് താഴെ', en: 'Below 2 Lakhs', hi: '2 लाख से कम');
    }
    if (trimmed == '2 - 5 Lakhs' || trimmed == '2 - 5 ലക്ഷം') {
      return tr(context, ml: '2 - 5 ലക്ഷം', en: '2 - 5 Lakhs', hi: '2 - 5 लाख');
    }
    if (trimmed == '5 - 10 Lakhs' || trimmed == '5 - 10 ലക്ഷം') {
      return tr(context, ml: '5 - 10 ലക്ഷം', en: '5 - 10 Lakhs', hi: '5 - 10 लाख');
    }
    if (trimmed == 'Above 10 Lakhs' || trimmed == '10 ലക്ഷത്തിന് മുകളിൽ') {
      return tr(context, ml: '10 ലക്ഷത്തിന് മുകളിൽ', en: 'Above 10 Lakhs', hi: '10 लाख से अधिक');
    }

    // Habits Preference Options (Stripped / English Suffixes Removed)
    if (trimmed == 'Open' || trimmed == 'ഏതും ഓക്കെ / Any' || trimmed == 'ഏതും ഓക്കെ') {
      return tr(context, ml: 'ഏതും ഓക്കെ', en: 'Any Habit Acceptable', hi: 'कोई भी चलेगा');
    }
    if (trimmed == "Doesn't Matter" || trimmed == "ഏതും സാരമില്ല / Doesn't Matter" || trimmed == 'ഏതും സാരമില്ല') {
      return tr(context, ml: 'ഏതും സാരമില്ല', en: "Doesn't Matter", hi: 'कोई फर्क नहीं पड़ता');
    }
    if (trimmed == 'Strictly No' || trimmed == 'പാടില്ല / Strictly No' || trimmed == 'പാടില്ല') {
      return tr(context, ml: 'പാടില്ല', en: 'Strictly No', hi: 'सख्त मना');
    }
    if (trimmed == 'Occasionally Acceptable' || trimmed == 'വല്ലപ്പോഴും ആകാം / Occasionally Acceptable' || trimmed == 'വല്ലപ്പോഴും ആകാം') {
      return tr(context, ml: 'വല്ലപ്പോഴും ആകാം', en: 'Occasionally Acceptable', hi: 'कभी-कभी स्वीकार्य');
    }

    // Post-Marriage Residence Preferences
    if (trimmed == 'Living with parents' || trimmed == 'മാതാപിതാക്കളോടൊപ്പം താമസിക്കുന്നു') {
      return tr(context, ml: 'മാതാപിതാക്കളോടൊപ്പം താമസിക്കുന്നു', en: 'Living with parents', hi: 'माता-पिता के साथ रहना');
    }
    if (trimmed == 'Independent House/Nuclear family' || trimmed == 'സ്വതന്ത്ര താമസം / സ്വന്തം വീട്') {
      return tr(context, ml: 'സ്വതന്ത്ര താമസം / സ്വന്തം വീട്', en: 'Independent House / Nuclear Family', hi: 'स्वतंत्र घर');
    }
    if (trimmed == 'Not Decided' || trimmed == 'Not decided' || trimmed == 'തീരുമാനിച്ചിട്ടില്ല') {
      return tr(context, ml: 'തീരുമാനിച്ചിട്ടില്ല', en: 'Not Decided', hi: 'तय नहीं किया');
    }

    // Parent Care Preferences
    if (trimmed == 'Will live with my parents' || trimmed == 'മാതാപിതാക്കളോടൊപ്പം താമസിക്കും') {
      return tr(context, ml: 'മാതാപിതാക്കളോടൊപ്പം താമസിക്കും', en: 'Will live with my parents', hi: 'माता-पिता के साथ रहेंगे');
    }
    if (trimmed == 'Will support them financially' || trimmed == 'സാമ്പത്തികമായി സംരക്ഷിക്കും') {
      return tr(context, ml: 'സാമ്പത്തികമായി സംരക്ഷിക്കും', en: 'Will support them financially', hi: 'आर्थिक रूप से सहायता करेंगे');
    }
    if (trimmed == 'Will take care of both sides' || trimmed == 'ഇരുപക്ഷത്തെയും സ്നേഹത്തോടെ നോക്കും') {
      return tr(context, ml: 'ഇരുപക്ഷത്തെയും സ്നേഹത്തോടെ നോക്കും', en: 'Will take care of both sides', hi: 'दोनों पक्षों की देखभाल करेंगे');
    }

    // Timeline Options
    if (trimmed == 'Immediately' || trimmed == 'ഉടൻ') {
      return tr(context, ml: 'ഉടൻ', en: 'Immediately', hi: 'तुरंत');
    }
    if (trimmed == 'Within 6 months' || trimmed == '6 മാസത്തിനുള്ളിൽ') {
      return tr(context, ml: '6 മാസത്തിനുള്ളിൽ', en: 'Within 6 months', hi: '6 महीने के भीतर');
    }
    if (trimmed == 'Within 1 year' || trimmed == '1 വർഷത്തിനുള്ളിൽ') {
      return tr(context, ml: '1 വർഷത്തിനുള്ളിൽ', en: 'Within 1 year', hi: '1 वर्ष के भीतर');
    }

    // Accept Children / Adoption Status Options
    if (trimmed == 'Living with me' || trimmed == 'എന്നോടൊപ്പം താമസിക്കുന്നു') {
      return tr(context, ml: 'എന്നോടൊപ്പം താമസിക്കുന്നു', en: 'Living with me', hi: 'मेरे साथ रह रहे हैं');
    }
    if (trimmed == 'Living with partner' || trimmed == 'പങ്കാളിയോടൊപ്പം താമസിക്കുന്നു') {
      return tr(context, ml: 'പങ്കാളിയോടൊപ്പം താമസിക്കുന്നു', en: 'Living with partner', hi: 'साथी के साथ रह रहे हैं');
    }
    if (trimmed == 'Not applicable' || trimmed == 'ബാധകമല്ല') {
      return tr(context, ml: 'ബാധകമല്ല', en: 'Not applicable', hi: 'लागू नहीं');
    }
    if (trimmed == 'Open to adopt' || trimmed == 'ദത്തെടുക്കാൻ താല്പര്യമുണ്ട്') {
      return tr(context, ml: 'ദത്തെടുക്കാൻ താല്പര്യമുണ്ട്', en: 'Open to adopt', hi: 'गोद लेने के लिए तैयार');
    }
    if (trimmed == 'Not open to adopt' || trimmed == 'ദത്തെടുക്കാൻ താല്പര്യമില്ല') {
      return tr(context, ml: 'ദത്തെടുക്കാൻ താല്പര്യമില്ല', en: 'Not open to adopt', hi: 'गोद लेने के लिए तैयार नहीं');
    }
    if (trimmed == 'Maybe' || trimmed == 'തീരുമാനിച്ചിട്ടില്ല') {
      return tr(context, ml: 'തീരുമാനിച്ചിട്ടില്ല', en: 'Maybe', hi: 'शायद');
    }

    // Habit Options
    if (trimmed == 'Never' || trimmed == 'ഇല്ല') {
      return tr(context, ml: 'ഇല്ല', en: 'Never', hi: 'कभी नहीं');
    }
    if (trimmed == 'Occasionally' || trimmed == 'വല്ലപ്പോഴും') {
      return tr(context, ml: 'വല്ലപ്പോഴും', en: 'Occasionally', hi: 'कभी-कभी');
    }
    if (trimmed == 'Regularly' || trimmed == 'സ്ഥിരമായി') {
      return tr(context, ml: 'സ്ഥിരമായി', en: 'Regularly', hi: 'नियमित रूप से');
    }

    // Hobby Options
    if (trimmed == 'Travelling' || trimmed == 'യാത്രകൾ') {
      return tr(context, ml: 'യാത്രകൾ', en: 'Travelling', hi: 'यात्रा करना');
    }
    if (trimmed == 'Reading' || trimmed == 'വായന') {
      return tr(context, ml: 'വായന', en: 'Reading', hi: 'पढ़ना');
    }
    if (trimmed == 'Farming' || trimmed == 'കൃഷി') {
      return tr(context, ml: 'കൃഷി', en: 'Farming', hi: 'खेती');
    }
    if (trimmed == 'Sports' || trimmed == 'കായികം') {
      return tr(context, ml: 'കായികം', en: 'Sports', hi: 'खेल');
    }
    if (trimmed == 'Cooking' || trimmed == 'പാചകം') {
      return tr(context, ml: 'പാചകം', en: 'Cooking', hi: 'खाना बनाना');
    }
    if (trimmed == 'Music' || trimmed == 'സംഗീതം') {
      return tr(context, ml: 'സംഗീതം', en: 'Music', hi: 'संगीत');
    }

    // Radio Options
    if (trimmed == 'Yes' || trimmed == 'അതെ') {
      return tr(context, ml: 'അതെ', en: 'Yes', hi: 'हाँ');
    }
    if (trimmed == 'No' || trimmed == 'അല്ല') {
      return tr(context, ml: 'അല്ല', en: 'No', hi: 'नहीं');
    }

    return value;
  }
}
