export 'kinship_backend_model.dart';

/// കുറിച്ച്യർ സമുദായ ബന്ധങ്ങളും വിളിപ്പേരുകളും (Addressing Relations)
/// മാതൃ-പിതൃ തറവാടുകളും ലിംഗഭേദവും പ്രായവും അടിസ്ഥാനമാക്കി നിശ്ചയിക്കുന്ന ഹെൽപ്പർ ക്ലാസ്.
class KinshipHelper {
  static String getAddressingRelation({
    required String myGender, // 'male' or 'female'
    required String myTharavadu,
    required String myFatherTharavadu,
    required String otherGender,
    required String otherTharavadu,
    required String otherFatherTharavadu,
    int? ageDifference, // പ്രായവ്യത്യാസം (പോസിറ്റീവ് എങ്കിൽ അവർ മുതിർന്നവർ)
  }) {
    final myGen = myGender.trim().toLowerCase();
    final otherGen = otherGender.trim().toLowerCase();
    final myTh = myTharavadu.trim().toLowerCase();
    final otherTh = otherTharavadu.trim().toLowerCase();
    final myFatherTh = myFatherTharavadu.trim().toLowerCase();

    // 1. ഒരേ അമ്മവഴി തറവാട് (സഹോദര തുല്യർ / ഒരു തറവാട്ടുകാർ - വിവാഹം നിഷിദ്ധം)
    if (myTh.isNotEmpty && myTh == otherTh) {
      if (otherGen == 'male') {
        return (ageDifference != null && ageDifference < 0) ? 'അനിയൻ' : 'ചേട്ടൻ';
      } else {
        return (ageDifference != null && ageDifference < 0) ? 'അനിയത്തി' : 'ചേച്ചി';
      }
    }

    // 2. അച്ഛന്റെ തറവാട്ടുകാർ
    if (myFatherTh.isNotEmpty && otherTh == myFatherTh) {
      if (otherGen == 'male') {
        return 'അമ്മാവൻ / അളിയൻ';
      } else {
        return 'അമ്മായി / മുറപ്പെണ്ണ്';
      }
    }

    // 3. മറ്റ് തറവാട്ടുകാർ (വിവാഹബന്ധം സാധ്യമായ തറവാടുകൾ)
    if (myGen == 'male' && otherGen == 'female') {
      return 'മുറപ്പെണ്ണ് / ആലോചന സാധ്യം';
    } else if (myGen == 'male' && otherGen == 'male') {
      return 'അളിയൻ / ചങ്ങാതി';
    } else if (myGen == 'female' && otherGen == 'male') {
      return 'മുറച്ചെറുക്കൻ';
    } else {
      return 'നാത്തൂൻ';
    }
  }

  /// ഏതു വഴിയുള്ള ബന്ധമാണെന്ന് നിർണ്ണയിക്കുന്നു (അമ്മ വഴിയോ / അച്ഛൻ വഴിയോ / മറ്റ് തറവാടോ)
  static String getRelationLineage({
    required String myTharavadu,
    required String myFatherTharavadu,
    required String otherTharavadu,
    required String otherFatherTharavadu,
  }) {
    final myTh = myTharavadu.trim().toLowerCase();
    final otherTh = otherTharavadu.trim().toLowerCase();
    final myFatherTh = myFatherTharavadu.trim().toLowerCase();

    if (myTh.isNotEmpty && myTh == otherTh) {
      return 'അമ്മ വഴിയുള്ള ബന്ധം';
    }
    if (myFatherTh.isNotEmpty && otherTh == myFatherTh) {
      return 'അച്ഛൻ വഴിയുള്ള ബന്ധം';
    }
    return 'മറ്റ് തറവാട്ടുകാർ';
  }

  /// 🏛️ പൂർവ്വിക തലമുറയിലെ പരമ്പരാഗത കുറിച്ച്യർ പദവികൾ (Ancestral Kinship Hierarchy)
  /// Male Lineage:
  ///   - Grandfather level -> "അച്ചാച്ചൻ"
  ///   - Older brother/level of Achachan -> "തടിയച്ചൻ"
  ///   - Eldest patriarch ancestor -> "പൂപ്പൻ"
  /// Female Lineage:
  ///   - Grandmother level -> "അച്ചമ്മ"
  ///   - Older sister/level of Achamma -> "തടിയമ്മ"
  ///   - Eldest matriarch ancestor -> "ചാച്ചി"
  static String getAncestralKinshipTitle({
    required bool isMale,
    bool isEldestGeneration = false,
    bool isElderSibling = false,
  }) {
    if (isMale) {
      if (isEldestGeneration) return 'പൂപ്പൻ';
      return isElderSibling ? 'തടിയച്ചൻ' : 'അച്ചാച്ചൻ';
    } else {
      if (isEldestGeneration) return 'ചാച്ചി';
      return isElderSibling ? 'തടിയമ്മ' : 'അച്ചമ്മ';
    }
  }

  static const List<String> maleAncestralOptions = ['അച്ചാച്ചൻ', 'തടിയച്ചൻ', 'പൂപ്പൻ'];
  static const List<String> femaleAncestralOptions = ['അച്ചമ്മ', 'തടിയമ്മ', 'ചാച്ചി'];
}
