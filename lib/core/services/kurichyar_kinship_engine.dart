import '../../models/person_model.dart';
import '../services/kinship_service.dart';

/// 🌿 കുറിച്ച്യർ പരമ്പരാഗത ബന്ധുത്വ മോഡൽ (Kinship Model for Kurichyar Kinship Engine)
class KinshipModel {
  final String relationKey;
  final String userViewLabel; // നമ്മൾ സ്കാൻ ചെയ്യുമ്പോൾ കാണിക്കുന്നത്
  final String relativeViewLabel; // ആ ബന്ധു തിരിച്ചു സ്കാൻ ചെയ്യുമ്പോൾ കാണിക്കുന്നത്
  final bool requiresAgeCheck; // പ്രായം നോക്കണോ എന്ന്
  final bool requiresGenderCheck; // ജെൻഡർ നോക്കണോ എന്ന്

  KinshipModel({
    required this.relationKey,
    required this.userViewLabel,
    required this.relativeViewLabel,
    this.requiresAgeCheck = false,
    this.requiresGenderCheck = false,
  });
}

/// 🏛️ കുറിച്ച്യർ പരമ്പരാഗത കിൻഷിപ്പ് എഞ്ചിൻ (24 Traditional Relational Rules Engine)
class KurichyarKinshipEngine {
  // മുഴുവൻ 24 ബന്ധങ്ങളുടെയും ഡാറ്റാ മാട്രിക്സ്
  static final List<KinshipModel> kinshipRules = [
    KinshipModel(
      relationKey: 'FATHER',
      userViewLabel: 'അച്ഛൻ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'MOTHER',
      userViewLabel: 'അമ്മ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'YOUNGER_SISTER',
      userViewLabel: 'പെങ്ങൾ (അനിയത്തി)',
      relativeViewLabel: 'ചേട്ടൻ/ചേച്ചി',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'EDATHI',
      userViewLabel: 'ഏടത്തി',
      relativeViewLabel: 'അനിയൻ/അനിയത്തി',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'YOUNGER_BROTHER',
      userViewLabel: 'അനിയൻ',
      relativeViewLabel: 'ചേട്ടൻ/ചേച്ചി',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'ELDER_BROTHER',
      userViewLabel: 'ചേട്ടൻ',
      relativeViewLabel: 'അനിയൻ/അനിയത്തി',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'UNCLE_MOTHER_SIDE',
      userViewLabel: 'അമ്മാവൻ',
      relativeViewLabel: 'മരുമോൻ/മരുമകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'AUNT_MOTHER_SIDE',
      userViewLabel: 'അമ്മായി',
      relativeViewLabel: 'മരുമോൻ/മരുമകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'BROTHER_IN_LAW',
      userViewLabel: 'അളിയൻ',
      relativeViewLabel: 'അളിയൻ',
    ),
    KinshipModel(
      relationKey: 'NIECE',
      userViewLabel: 'മരുമകൾ',
      relativeViewLabel: 'അമ്മാവൻ/അമ്മായി',
    ),
    KinshipModel(
      relationKey: 'NEPHEW',
      userViewLabel: 'മരുമോൻ',
      relativeViewLabel: 'അമ്മാവൻ/അമ്മായി',
    ),
    KinshipModel(
      relationKey: 'ELDER_AUNT_MOTHER',
      userViewLabel: 'വല്യമ്മ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'YOUNGER_AUNT_MOTHER',
      userViewLabel: 'കുഞ്ഞമ്മ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'PATERNAL_GRANDMOTHER',
      userViewLabel: 'അച്ചമ്മ',
      relativeViewLabel: 'പേരക്കുട്ടി (മകൻ/മകൾ)',
    ),
    KinshipModel(
      relationKey: 'PATERNAL_GRANDFATHER',
      userViewLabel: 'അച്ചച്ചൻ',
      relativeViewLabel: 'പേരക്കുട്ടി (മകൻ/മകൾ)',
    ),
    KinshipModel(
      relationKey: 'MATERNAL_GRANDMOTHER',
      userViewLabel: 'അമ്മമ്മ',
      relativeViewLabel: 'പേരക്കുട്ടി (മകൻ/മകൾ)',
    ),
    KinshipModel(
      relationKey: 'MATERNAL_GRANDFATHER',
      userViewLabel: 'അമ്മച്ചൻ',
      relativeViewLabel: 'പേരക്കുട്ടി (മകൻ/മകൾ)',
    ),
    KinshipModel(
      relationKey: 'GREAT_GRANDMOTHER',
      userViewLabel: 'മുത്തശ്ശി',
      relativeViewLabel: 'പേരക്കുട്ടി (മകൻ/മകൾ)',
    ),
    KinshipModel(
      relationKey: 'GREAT_GRANDFATHER',
      userViewLabel: 'മുത്തശൻ',
      relativeViewLabel: 'കൊച്ചുമോൻ/കൊച്ചുമോൾ',
    ),
    KinshipModel(
      relationKey: 'ELDER_SISTER_AKA',
      userViewLabel: 'അക്ക / ചേച്ചി',
      relativeViewLabel: 'അനിയൻ',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'MACHINE_PROSPECT',
      userViewLabel: 'മച്ചിനെ / ഏടത്തി',
      relativeViewLabel: 'പേര് / മച്ചിനെ',
      requiresAgeCheck: true,
    ),
    KinshipModel(
      relationKey: 'FATHERS_YOUNGER_BROTHER',
      userViewLabel: 'പാപ്പൻ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'FATHERS_ELDER_BROTHER',
      userViewLabel: 'മൂത്ത അച്ഛൻ',
      relativeViewLabel: 'മകൻ/മകൾ',
      requiresGenderCheck: true,
    ),
    KinshipModel(
      relationKey: 'HUSBANDS_ELDER_BROTHER',
      userViewLabel: 'പാപ്പൻ',
      relativeViewLabel: 'അനിയന്റെ ഭാര്യ (പേര്)',
    ),
  ];

  // സ്കാൻ ചെയ്യുമ്പോൾ പേര് കണക്കാക്കുന്ന പ്രധാന ഫങ്ഷൻ
  static String getDynamicLabel({
    required String relationKey,
    required bool isUserScanning, // true എന്നാൽ നമ്മൾ സ്കാൻ ചെയ്യുന്നു, false എന്നാൽ തിരിച്ചു സ്കാൻ ചെയ്യുന്നു
    required DateTime userDob,
    required DateTime relativeDob,
    required String relativeGender, // 'M' അല്ലെങ്കിൽ 'F'
  }) {
    return getKinshipLabel(
      relationKey: relationKey,
      isUserScanning: isUserScanning,
      userDob: userDob,
      relativeDob: relativeDob,
      relativeGender: relativeGender,
    );
  }

  // സ്കാൻ ചെയ്യുമ്പോൾ പരസ്പരമുള്ള വിളിപ്പേര് കണ്ടുപിടിക്കുന്ന പ്രധാന ഫങ്ഷൻ
  static String getKinshipLabel({
    required String relationKey,
    required bool isUserScanning, // true: നമ്മൾ സ്കാൻ ചെയ്യുമ്പോൾ, false: ആ ബന്ധു തിരിച്ചു സ്കാൻ ചെയ്യുമ്പോൾ
    required DateTime userDob,
    required DateTime relativeDob,
    required String relativeGender, // 'M' (ആൺ) അല്ലെങ്കിൽ 'F' (പെൺ)
  }) {
    // പ്രായം താരതമ്യം ചെയ്യാൻ (ബന്ധു നമ്മളെക്കാൾ മൂത്തതാണോ എന്ന് നോക്കാൻ)
    bool isRelativeOlder = relativeDob.isBefore(userDob);

    switch (relationKey) {
      // 1. അച്ഛൻ
      case 'FATHER':
        return isUserScanning ? 'അച്ഛൻ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 2. അമ്മ
      case 'MOTHER':
        return isUserScanning ? 'അമ്മ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 3. പെങ്ങൾ (അനിയത്തി)
      case 'YOUNGER_SISTER':
        return isUserScanning ? 'പെങ്ങൾ (അനിയത്തി)' : (isRelativeOlder ? 'ചേട്ടൻ' : 'അനിയൻ');

      // 4. ഏടത്തി
      case 'EDATHI':
        return isUserScanning ? 'ഏടത്തി' : (isRelativeOlder ? 'അനിയൻ' : 'അനിയൻ/അനിയത്തി');

      // 5. അനിയൻ
      case 'YOUNGER_BROTHER':
        return isUserScanning ? 'അനിയൻ' : (isRelativeOlder ? 'ചേട്ടൻ/ചേച്ചി' : 'ചേട്ടൻ');

      // 6. ചേട്ടൻ
      case 'ELDER_BROTHER':
        return isUserScanning ? 'ചേട്ടൻ' : 'അനിയൻ/അനിയത്തി';

      // 7. അമ്മാവൻ (അമ്മയുടെ സഹോദരൻ)
      case 'UNCLE_MOTHER_SIDE':
        return isUserScanning ? 'അമ്മാവൻ' : (relativeGender == 'M' ? 'മരുമോൻ' : 'മരുമകൾ');

      // 8. അമ്മായി (അമ്മയുടെ അച്ഛന്റെ പെങ്ങളുടെ മകൾ / അമ്മായി)
      case 'AUNT_MOTHER_SIDE':
        return isUserScanning ? 'അമ്മായി' : (relativeGender == 'M' ? 'മരുമോൻ' : 'മരുമകൾ');

      // 9. അളിയൻ (സഹോദരി ഭർത്താവ്)
      case 'BROTHER_IN_LAW':
        return 'അളിയൻ'; // ആര് സ്കാൻ ചെയ്താലും അളിയൻ

      // 10. മരുമകൾ (പെങ്ങളുടെ മകൾ)
      case 'NIECE':
        return isUserScanning ? 'മരുമകൾ' : 'അമ്മാവൻ/അമ്മായി';

      // 11. മരുമോൻ (പെങ്ങളുടെ മകൻ)
      case 'NEPHEW':
        return isUserScanning ? 'മരുമോൻ' : 'അമ്മാവൻ/അമ്മായി';

      // 12. വല്യമ്മ (അമ്മയുടെ മൂത്ത സഹോദരി - പരമ്പരാഗത വല്യമ്മ)
      case 'ELDER_AUNT_MOTHER':
        return isUserScanning ? 'വല്യമ്മ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 13. കുഞ്ഞമ്മ (അമ്മയുടെ അനിയത്തി)
      case 'YOUNGER_AUNT_MOTHER':
        return isUserScanning ? 'കുഞ്ഞമ്മ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 14. അച്ചമ്മ (അച്ഛന്റെ അമ്മ)
      case 'PATERNAL_GRANDMOTHER':
        return isUserScanning ? 'അച്ചമ്മ' : 'പേരക്കുട്ടി (മകൻ/മകൾ)';

      // 15. അച്ചച്ചൻ (അച്ഛന്റെ അച്ഛൻ)
      case 'PATERNAL_GRANDFATHER':
        return isUserScanning ? 'അച്ചച്ചൻ' : 'പേരക്കുട്ടി (മകൻ/മകൾ)';

      // 16. അമ്മമ്മ (അമ്മയുടെ അമ്മ)
      case 'MATERNAL_GRANDMOTHER':
        return isUserScanning ? 'അമ്മമ്മ' : 'പേരക്കുട്ടി (മകൻ/മകൾ)';

      // 17. അമ്മച്ചൻ (അമ്മയുടെ അച്ഛൻ)
      case 'MATERNAL_GRANDFATHER':
        return isUserScanning ? 'അമ്മച്ചൻ' : 'പേരക്കുട്ടി (മകൻ/മകൾ)';

      // 18. മുത്തശ്ശി (അച്ചമ്മയുടെ/അമ്മമ്മയുടെ അമ്മ)
      case 'GREAT_GRANDMOTHER':
        return isUserScanning ? 'മുത്തശ്ശി' : 'പേരക്കുട്ടി (മകൻ/മകൾ)';

      // 19. മുത്തശൻ (അച്ചച്ചന്റെ/അമ്മച്ചന്റെ അച്ഛൻ)
      case 'GREAT_GRANDFATHER':
        return isUserScanning ? 'മുത്തശൻ' : (relativeGender == 'M' ? 'കൊച്ചുമോൻ' : 'കൊച്ചുമോൾ');

      // 20. അക്ക / ചേച്ചി
      case 'ELDER_SISTER_AKA':
        return isUserScanning ? 'അക്ക / ചേച്ചി' : 'അനിയൻ';

      // 21. മച്ചിനെ (വിവാഹബന്ധത്തിന് അനുയോജ്യരായവർ)
      case 'MACHINE_PROSPECT':
        if (isUserScanning) {
          return isRelativeOlder ? 'ഏടത്തി' : 'മച്ചിനെ';
        } else {
          return isRelativeOlder ? 'പേര് (അനിയൻ)' : 'പേര് (മച്ചിനെ)';
        }

      // 22. പാപ്പൻ (അച്ഛന്റെ അനിയൻ)
      case 'FATHERS_YOUNGER_BROTHER':
        return isUserScanning ? 'പാപ്പൻ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 23. മൂത്ത അച്ഛൻ (അച്ഛന്റെ മൂത്ത സഹോദരൻ)
      case 'FATHERS_ELDER_BROTHER':
        return isUserScanning ? 'മൂത്ത അച്ഛൻ' : (relativeGender == 'M' ? 'മകൻ' : 'മകൾ');

      // 24. പാപ്പൻ (ഭർത്താവിന്റെ മൂത്ത ചേട്ടൻ - ഭാര്യയുടെ പെർസ്പെക്ടീവിൽ)
      case 'HUSBANDS_ELDER_BROTHER':
        return isUserScanning ? 'പാപ്പൻ' : 'അനിയന്റെ ഭാര്യ (പേര്)';

      default:
        return 'ബന്ധു';
    }
  }

  /// പ്രൊഫൈലുകൾ വിശകലനം ചെയ്ത് റിലേഷൻ കീ കണ്ടെത്തുന്നു
  static String detectRelationKey({
    required PersonModel user,
    required PersonModel relative,
  }) {
    final relRole = relative.relationRole.toLowerCase();

    // 1. അച്ഛൻ & അമ്മ
    if (relRole.contains('അച്ഛൻ') || relRole == 'father' || relRole.contains('പിതാവ്')) {
      return 'FATHER';
    }
    if (relRole.contains('അമ്മ') || relRole == 'mother' || relRole.contains('മാതാവ്')) {
      return 'MOTHER';
    }

    // 2. പിതൃസഹോദരന്മാർ
    if (relRole.contains('പാപ്പൻ') || relRole.contains('ചിറ്റപ്പൻ')) {
      return 'FATHERS_YOUNGER_BROTHER';
    }
    if (relRole.contains('മൂത്ത അച്ഛൻ') || relRole.contains('വല്യച്ഛൻ') || relRole.contains('മൂത്തച്ഛൻ')) {
      return 'FATHERS_ELDER_BROTHER';
    }

    // 3. മാതൃസഹോദരിമാർ
    if (relRole.contains('കുഞ്ഞമ്മ')) {
      return 'YOUNGER_AUNT_MOTHER';
    }
    if (relRole.contains('മൂത്തമ്മ') || relRole.contains('വല്യമ്മ')) {
      return 'ELDER_AUNT_MOTHER';
    }

    // 4. അമ്മാവൻ & അമ്മായി
    if (relRole.contains('അമ്മാവൻ') || relRole.contains('മാമൻ')) {
      return 'UNCLE_MOTHER_SIDE';
    }
    if (relRole.contains('അമ്മായി')) {
      return 'AUNT_MOTHER_SIDE';
    }

    // 5. മുത്തശ്ശി & മുത്തശൻമാർ
    if (relRole.contains('അച്ചമ്മ')) return 'PATERNAL_GRANDMOTHER';
    if (relRole.contains('അച്ചച്ചൻ')) return 'PATERNAL_GRANDFATHER';
    if (relRole.contains('അമ്മമ്മ')) return 'MATERNAL_GRANDMOTHER';
    if (relRole.contains('അമ്മച്ചൻ')) return 'MATERNAL_GRANDFATHER';
    if (relRole.contains('മുത്തശ്ശി')) return 'GREAT_GRANDMOTHER';
    if (relRole.contains('മുത്തശൻ')) return 'GREAT_GRANDFATHER';

    // 6. സഹോദരങ്ങൾ
    if (relRole.contains('അളിയൻ')) return 'BROTHER_IN_LAW';
    if (relRole.contains('മരുമകൾ')) return 'NIECE';
    if (relRole.contains('മരുമോൻ') || relRole.contains('മരുമകൻ')) return 'NEPHEW';

    // 7. വംശാവലി / മാട്രിമോണിയൽ പൊരുത്തം (Cross-Cousin / Machine Prospect)
    final bool isUserMale = user.isMale;
    final bool isRelMale = relative.isMale;
    final bool isOppositeSex = isUserMale != isRelMale;

    final String uMat = (user.motherTharavadu.isNotEmpty ? user.motherTharavadu : user.tharavadu).trim().toLowerCase();
    final String rMat = (relative.motherTharavadu.isNotEmpty ? relative.motherTharavadu : relative.tharavadu).trim().toLowerCase();
    final bool isSameClan = uMat.isNotEmpty && rMat.isNotEmpty && uMat == rMat;

    if (!isSameClan && isOppositeSex) {
      return 'MACHINE_PROSPECT';
    }
    if (!isSameClan && !isOppositeSex && isUserMale) {
      return 'BROTHER_IN_LAW'; // അളിയൻ
    }

    if (isSameClan) {
      if (isRelMale) {
        final uAge = user.effectiveAge ?? 25;
        final rAge = relative.effectiveAge ?? 25;
        return rAge > uAge ? 'ELDER_BROTHER' : 'YOUNGER_BROTHER';
      } else {
        final uAge = user.effectiveAge ?? 25;
        final rAge = relative.effectiveAge ?? 25;
        return rAge > uAge ? 'ELDER_SISTER_AKA' : 'YOUNGER_SISTER';
      }
    }

    return 'MACHINE_PROSPECT';
  }

  /// രണ്ട് പ്രൊഫൈലുകൾ നൽകിയാൽ രണ്ട് വശത്തെയും വിളിപ്പേരുകൾ കാൽക്കുലേറ്റ് ചെയ്യുന്നു
  static Map<String, String> resolveBidirectionalLabels({
    required PersonModel user,
    required PersonModel relative,
    String? relationKeyOverride,
  }) {
    final String key = relationKeyOverride ?? detectRelationKey(user: user, relative: relative);

    final DateTime userDob = user.dateOfBirth ??
        DateTime(DateTime.now().year - (user.effectiveAge ?? 25), 1, 1);
    final DateTime relDob = relative.dateOfBirth ??
        DateTime(DateTime.now().year - (relative.effectiveAge ?? 25), 1, 1);

    final String relGender = relative.isMale ? 'M' : 'F';

    final String youCallTarget = getKinshipLabel(
      relationKey: key,
      isUserScanning: true,
      userDob: userDob,
      relativeDob: relDob,
      relativeGender: relGender,
    );

    final String targetCallsYou = getKinshipLabel(
      relationKey: key,
      isUserScanning: false,
      userDob: userDob,
      relativeDob: relDob,
      relativeGender: user.isMale ? 'M' : 'F',
    );

    return {
      'relationKey': key,
      'callTargetAs': youCallTarget,
      'targetCallsUserAs': targetCallsYou,
      'youCallTarget': youCallTarget,
      'targetCallsYou': targetCallsYou,
      'relationshipNote': 'കുറിച്ച്യർ പരമ്പരാഗത ബന്ധുത്വ നിയമം ($key)',
    };
  }
}

