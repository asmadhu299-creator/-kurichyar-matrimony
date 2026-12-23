import 'legal_strings.dart';

/// Pure Hindi legal policy sections (zero English, zero Malayalam).
const String kLegalTcTitleHi = 'उपयोग के नियम और शर्तें';
const String kLegalPrivacyTitleHi = 'गोपनीयता नीति';
const String kLegalRefundTitleHi = 'धन वापसी नीति';
const String kLegalGrievanceTitleHi = 'शिकायत निवारण अधिकारी';
const String kLegalGrievanceDescHi =
    'किसी भी समस्या या शिकायत के लिए कृपया हमारे प्रशासक दल से ईमेल द्वारा संपर्क करें। 24 घंटे के भीतर उत्तर दिया जाएगा।';
const String kLegalNoInfoHi = 'कोई जानकारी उपलब्ध नहीं है।';

const List<LegalSection> kTcSectionsHi = [
  LegalSection(heading: '1. सदस्यता', body: 'यह सेवा केवल कुरिचियार समुदाय के सदस्यों के लिए सीमित है। पंजीकरण के समय दी गई जानकारी सत्य होनी चाहिए।'),
  LegalSection(heading: '2. सदस्यता शुल्क', body: 'विशेष सुविधाओं के लिए लिया जाने वाला सदस्यता और सेवा शुल्क उपयोगकर्ता की पूर्ण सहमति से दिया जाता है।'),
  LegalSection(heading: '3. आचार संहिता', body: 'समुदाय मंच पर किसी अन्य व्यक्ति के विरुद्ध अपमानजनक लेख, चित्र या चलचित्र साझा नहीं किए जा सकते। अवैध सामग्री डालने पर खाता बिना पूर्व सूचना रद्द किया जाएगा।'),
  LegalSection(heading: '4. जिम्मेदारी', body: 'उपयोगकर्ताओं द्वारा अपलोड की गई सभी सामग्री की पूर्ण जिम्मेदारी स्वयं उनकी होगी।'),
];

const List<LegalSection> kPrivacySectionsHi = [
  LegalSection(heading: '1. जानकारी संग्रह', body: 'उपयोगकर्ता का नाम, फ़ोन नंबर, थरावडु विवरण और चित्र केवल सुरक्षित संग्रह में रखे जाते हैं।'),
  LegalSection(heading: '2. गोपनीय पहचान', body: 'थरावडु मंच पर आपका नाम या फ़ोन नंबर अन्य सदस्यों को नहीं दिखाया जाता; केवल आपके थरावडु का चिह्न दिखाई देता है।'),
  LegalSection(heading: '3. डेटा सुरक्षा', body: 'आपकी अनुमति के बिना आपका फ़ोन नंबर या व्यक्तिगत विवरण किसी तीसरे पक्ष को नहीं दिया जाएगा।'),
  LegalSection(heading: '4. अवधि', body: 'आपके द्वारा साझा की गई अस्थायी स्थितियाँ 48 घंटे के भीतर स्थायी रूप से हटा दी जाती हैं।'),
];

const List<LegalSection> kRefundSectionsHi = [
  LegalSection(heading: '1. सेवा सदस्यता', body: 'सफलतापूर्वक भुगतान की गई सदस्यता राशि किसी भी परिस्थिति में वापस नहीं की जाएगी।'),
  LegalSection(heading: '2. असफल भुगतान', body: 'यदि भुगतान के दौरान बैंक खाते से राशि कट जाती है और योजना सक्रिय नहीं होती, तो 5–7 कार्यदिवसों के भीतर राशि आपके खाते में वापस भेज दी जाएगी।'),
];
