import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../data/tharavadu_data.dart';
import '../../models/person_model.dart';
import '../../features/clan_feed/tharavadu_list.dart';

export '../../models/person_model.dart';
export '../../services/privacy_service.dart';
export '../../services/proximity_detection_service.dart';
export '../../services/qr_kinship_scanner_service.dart';
export 'kurichyar_kinship_engine.dart';

/// 📋 ഓരോ ആചാരപരമായ നിയമത്തിന്റെയും പരിശോധനാ ഫലം (Kinship Rule Item)
class KinshipRuleItem {
  final String title;
  final String description;
  final bool isPassed; // ശരിയോ തെറ്റോ
  final String statusText;

  const KinshipRuleItem({
    required this.title,
    required this.description,
    required this.isPassed,
    required this.statusText,
  });
}

/// 🏆 സമഗ്ര കുറിച്ച്യർ പൊരുത്ത പരിശോധനാ ഫലം (Comprehensive Kinship Evaluation Result)
class KinshipEvaluationResult {
  /// വിവാഹം ആചാരപ്രകാരം അനുവദനീയമാണോ
  final bool isAllowed;

  /// പ്രധാന തലക്കെട്ട് (Headline Verdict)
  final String verdictTitle;

  /// പ്രമുഖ ബാഡ്ജ് ടെക്സ്റ്റ്
  final String statusBadgeText;

  /// ബാഡ്ജ് നിറം
  final Color badgeColor;
  final Color badgeBackgroundColor;
  final Color badgeBorderColor;

  /// ആചാരപരമായ ബന്ധുത്വ നാമം (ഉദാ: 'മുറപ്പെണ്ണ്', 'മുറച്ചെറുക്കൻ', 'സഹോദരി')
  final String relationshipTitle;

  /// വ്യക്തി A-യുടെ വിവരങ്ങൾ
  final String personAName;
  final String personATharavadu;
  final String personAMoiety; // 'പന്തി' അല്ലെങ്കിൽ 'ബന്ധു'

  /// വ്യക്തി B-യുടെ വിവരങ്ങൾ
  final String personBName;
  final String personBTharavadu;
  final String personBMoiety; // 'പന്തി' അല്ലെങ്കിൽ 'ബന്ധു'

  /// ഒരേ മൊയ്‌റ്റിയിലാണോ (പന്തി x പന്തി / ബന്ധു x ബന്ധു)
  final bool isSameMoiety;

  /// ഒരേ മാതൃ തറവാട്ടിലാണോ (സഹോദര തറവാട്)
  final bool isSameMotherTharavadu;

  /// വിശദമായ ആചാര വിശദീകരണം (Detailed Customary Reason in Malayalam)
  final String detailedReason;

  /// നിയമങ്ങളുടെ പരിശോധനാ ചെക്ക്‌ലിസ്റ്റ്
  final List<KinshipRuleItem> ruleChecklist;

  /// പൊരുത്ത ശതമാനം (Compatibility Score)
  final double matchPercentage;

  /// പിതൃ തറവാടുകൾ
  final String? personAFatherTharavadu;
  final String? personBFatherTharavadu;

  /// മുറപ്പെണ്ണ് / മുറച്ചെറുക്കൻ പൊരുത്തം (Cross-Cousin Lineage Match)
  final bool isCrossCousinMatch;

  /// തലമുറ അടിസ്ഥാനമാക്കിയുള്ള പരസ്പര അഭിസംബോധനകൾ
  final String? callTargetAs;
  final String? targetCallsUserAs;
  final String? relationshipNote;

  /// സൗകര്യപ്രദമായ അപരനാമങ്ങൾ (Convenient Property Aliases)
  bool get isCompatible => isAllowed;
  bool get canMarry => isAllowed;
  bool get isExogamyValid => isAllowed;
  String get relationship => relationshipTitle;
  String get relationshipMalayalam => relationshipTitle;
  String get relation => relationshipTitle;
  String get title => relationshipTitle;
  String get description => detailedReason;
  String get reason => detailedReason;
  String get verdict => verdictTitle;
  String get badgeText => statusBadgeText;

  const KinshipEvaluationResult({
    required this.isAllowed,
    required this.verdictTitle,
    required this.statusBadgeText,
    required this.badgeColor,
    required this.badgeBackgroundColor,
    required this.badgeBorderColor,
    required this.relationshipTitle,
    required this.personAName,
    required this.personATharavadu,
    required this.personAMoiety,
    required this.personBName,
    required this.personBTharavadu,
    required this.personBMoiety,
    this.personAFatherTharavadu,
    this.personBFatherTharavadu,
    this.isCrossCousinMatch = false,
    this.callTargetAs,
    this.targetCallsUserAs,
    this.relationshipNote,
    required this.isSameMoiety,
    required this.isSameMotherTharavadu,
    required this.detailedReason,
    required this.ruleChecklist,
    required this.matchPercentage,
  });
}

/// Structured result of Kurichiyar Kinship & Moiety (ബന്ധു - പന്തി പൊരുത്തം) check
class KinshipCompatibilityResult {
  /// Whether the marriage between the two tharavadus is permitted under Kurichiyar exogamy & kinship laws
  final bool isAllowed;

  /// Full prominent Malayalam badge text matching Admin panel exact specification
  final String badgeText;

  /// Short headline title for quick status display
  final String statusTitle;

  /// Primary color of the status badge (Green for allowed, Red for prohibited)
  final Color badgeColor;

  /// Background color for badge pill/card container
  final Color badgeBackgroundColor;

  /// Border color for badge pill/card container
  final Color badgeBorderColor;

  /// Groom's resolved tharavadu name
  final String groomTharavaduName;

  /// Groom's moiety group: 'ബന്ധു' or 'പന്തി'
  final String groomClanGroup;

  /// Bride's resolved tharavadu name
  final String brideTharavaduName;

  /// Bride's moiety group: 'ബന്ധു' or 'പന്തി'
  final String brideClanGroup;

  /// Whether both candidates belong to the same moiety (ബന്ധു x ബന്ധു or പന്തി x പന്തി)
  final bool isSameMoiety;

  /// Whether an ancestral or lineage restriction (ആചാരപരമായ വിലക്ക്) was violated
  final bool isRestricted;

  /// In-depth reason explaining the outcome in authentic Malayalam
  final String detailedReason;

  /// Breakdown of the individual customary kinship rules evaluated
  final List<String> ruleBreakdown;

  const KinshipCompatibilityResult({
    required this.isAllowed,
    required this.badgeText,
    required this.statusTitle,
    required this.badgeColor,
    required this.badgeBackgroundColor,
    required this.badgeBorderColor,
    required this.groomTharavaduName,
    required this.groomClanGroup,
    required this.brideTharavaduName,
    required this.brideClanGroup,
    required this.isSameMoiety,
    required this.isRestricted,
    required this.detailedReason,
    required this.ruleBreakdown,
  });
}

/// 🤝 കുറിച്ച്യർ വംശ ബന്ധുത്വ നിർണ്ണായക ക്ലാസ് (Kinship Resolver)
/// തലമുറയും വംശ ശാഖയും അടിസ്ഥാനമാക്കി പരമ്പരാഗത അഭിസംബോധനകളും ബന്ധവും നിർണ്ണയിക്കുന്നു
class KinshipResolver {
  /// 🌿 തലമുറയും വംശ ശാഖയും അടിസ്ഥാനമാക്കിയുള്ള കുറിച്ച്യർ ബന്ധുത്വ നിർണ്ണയം (Generational Kinship Resolver)
  /// user: ചോദ്യം ചോദിക്കുന്നയാൾ
  /// target: അഭിസംബോധന ചെയ്യപ്പെടേണ്ട വ്യക്തി
  static Map<String, String> resolveKinship({
    required dynamic user,
    required dynamic target,
  }) {
    final PersonNode nodeUser = _toPersonNode(user, defaultLevel: 2, defaultName: 'ഞാൻ');
    final PersonNode nodeTarget = _toPersonNode(target, defaultLevel: 2, defaultName: 'സ്കാൻ ചെയ്തയാൾ');
    final PersonModel modelUser = _toPersonModel(user, defaultId: 'user', defaultName: 'ഞാൻ');
    final PersonModel modelTarget = _toPersonModel(target, defaultId: 'target', defaultName: 'സ്കാൻ ചെയ്തയാൾ');

    final String userTharavadu = (modelUser.tharavadu.isNotEmpty && modelUser.tharavadu != 'തറവാട് ലഭ്യമല്ല')
        ? modelUser.tharavadu.trim()
        : '';
    final String targetTharavadu = (modelTarget.tharavadu.isNotEmpty && modelTarget.tharavadu != 'തറവാട് ലഭ്യമല്ല')
        ? modelTarget.tharavadu.trim()
        : '';

    String userMoiety = modelUser.displayMoiety.trim();
    if (userMoiety.isEmpty && userTharavadu.isNotEmpty) {
      final c = TharavaduService.getClanByName(userTharavadu);
      if (c != null) {
        userMoiety = c.isPanthi ? 'പന്തി' : 'ബന്ധു';
      }
    }
    String targetMoiety = modelTarget.displayMoiety.trim();
    if (targetMoiety.isEmpty && targetTharavadu.isNotEmpty) {
      final c = TharavaduService.getClanByName(targetTharavadu);
      if (c != null) {
        targetMoiety = c.isPanthi ? 'പന്തി' : 'ബന്ധു';
      }
    }

    final bool isSameTharavadu = userTharavadu.isNotEmpty &&
        targetTharavadu.isNotEmpty &&
        userTharavadu.toLowerCase() == targetTharavadu.toLowerCase();

    final bool isPanthiUser = userMoiety.contains('പന്തി') || userMoiety.toLowerCase().contains('panthi');
    final bool isPanthiTarget = targetMoiety.contains('പന്തി') || targetMoiety.toLowerCase().contains('panthi');
    final bool isBandhuUser = userMoiety.contains('ബന്ധു') || userMoiety.toLowerCase().contains('bandhu');
    final bool isBandhuTarget = targetMoiety.contains('ബന്ധു') || targetMoiety.toLowerCase().contains('bandhu');

    bool isSameLineage = isSameTharavadu;
    if (!isSameLineage && userMoiety.isNotEmpty && targetMoiety.isNotEmpty) {
      isSameLineage = (isPanthiUser && isPanthiTarget) || (isBandhuUser && isBandhuTarget);
    } else if (!isSameLineage && (userMoiety.isEmpty || targetMoiety.isEmpty)) {
      if (userTharavadu.isNotEmpty && targetTharavadu.isNotEmpty && userTharavadu.toLowerCase() != targetTharavadu.toLowerCase()) {
        isSameLineage = false;
      } else {
        isSameLineage = nodeUser.lineage == nodeTarget.lineage;
      }
    }

    // പ്രായവും ജനനത്തീയതിയും നിർണ്ണയിക്കുന്നു (Age & Birth Verification)
    final DateTime? userDob = modelUser.dateOfBirth;
    final DateTime? targetDob = modelTarget.dateOfBirth;
    final int? userAge = modelUser.effectiveAge;
    final int? targetAge = modelTarget.effectiveAge;
    final int? userBirthYear = modelUser.effectiveBirthYear;
    final int? targetBirthYear = modelTarget.effectiveBirthYear;

    bool? isTargetOlder;
    String ageComparisonText = '';

    // 1. കൃത്യമായ ജനനത്തീയതി (Date of Birth) ഉള്ളപ്പോൾ
    if (userDob != null && targetDob != null && !userDob.isAtSameMomentAs(targetDob)) {
      isTargetOlder = targetDob.isBefore(userDob);
    }
    // 2. വയസ്സ് (Age) അടിസ്ഥാനമാക്കി
    else if (targetAge != null && userAge != null && targetAge != userAge) {
      isTargetOlder = targetAge > userAge;
    }
    // 3. ജനന വർഷം (Birth Year) അടിസ്ഥാനമാക്കി
    else if (targetBirthYear != null && userBirthYear != null && targetBirthYear != userBirthYear) {
      isTargetOlder = targetBirthYear < userBirthYear;
    }
    // 4. കുടുംബ പദവി (Relative Rank / Relation Role) അടിസ്ഥാനമാക്കി
    else if (modelTarget.relativeRank == 'elder' ||
        modelTarget.relationRole.contains('മൂത്ത') ||
        modelTarget.relationRole.contains('elder') ||
        modelTarget.relationRole.contains('ജ്യേഷ്ഠ') ||
        modelTarget.relationRole.contains('ചേട്ടൻ') ||
        modelTarget.relationRole.contains('ചേച്ചി')) {
      isTargetOlder = true;
    } else if (modelTarget.relativeRank == 'younger' ||
        modelTarget.relationRole.contains('ഇളയ') ||
        modelTarget.relationRole.contains('younger') ||
        modelTarget.relationRole.contains('അനുജ') ||
        modelTarget.relationRole.contains('അനിയൻ') ||
        modelTarget.relationRole.contains('അനിയത്തി')) {
      isTargetOlder = false;
    }
    // 5. ഫാമിലി ട്രീ നോഡിലെ തീയതി അടിസ്ഥാനമാക്കി
    else if (!nodeTarget.dateOfBirth.isAtSameMomentAs(nodeUser.dateOfBirth)) {
      isTargetOlder = nodeTarget.dateOfBirth.isBefore(nodeUser.dateOfBirth);
    }

    // പ്രായ താരതമ്യ വിവരണം രൂപപ്പെടുത്തുന്നു (Detailed Age Comparison Context)
    if (targetAge != null && userAge != null) {
      final diff = (targetAge - userAge).abs();
      final userYearInfo = userBirthYear != null ? ' ($userBirthYear ജനനം)' : '';
      final targetYearInfo = targetBirthYear != null ? ' ($targetBirthYear ജനനം)' : '';
      if (targetAge > userAge) {
        ageComparisonText = 'സ്കാൻ ചെയ്ത വ്യക്തി ($targetAge വയസ്സ്$targetYearInfo) നിങ്ങളേക്കാൾ ($userAge വയസ്സ്$userYearInfo) $diff വയസ്സ് മുതിർന്നതാണ്.';
      } else if (targetAge < userAge) {
        ageComparisonText = 'നിങ്ങൾ ($userAge വയസ്സ്$userYearInfo) സ്കാൻ ചെയ്ത വ്യക്തിയേക്കാൾ ($targetAge വയസ്സ്$targetYearInfo) $diff വയസ്സ് മുതിർന്നതാണ്.';
      } else {
        ageComparisonText = 'ഇരുവരും സമപ്രായക്കാരാണ് ($userAge വയസ്സ്$userYearInfo).';
      }
    } else if (userDob != null && targetDob != null) {
      if (targetDob.isBefore(userDob)) {
        ageComparisonText = 'ജനനത്തീയതി പ്രകാരം സ്കാൻ ചെയ്ത വ്യക്തി മുതിർന്ന ആളാണ്.';
      } else if (targetDob.isAfter(userDob)) {
        ageComparisonText = 'ജനനത്തീയതി പ്രകാരം നിങ്ങൾ മുതിർന്ന ആളാണ്.';
      } else {
        ageComparisonText = 'ഇരുവരും ഒരേ ദിവസം ജനിച്ചവരാണ്.';
      }
    } else if (targetBirthYear != null && userBirthYear != null) {
      if (targetBirthYear < userBirthYear) {
        ageComparisonText = 'ജനന വർഷ പ്രകാരം സ്കാൻ ചെയ്ത വ്യക്തി ($targetBirthYear) നിങ്ങളേക്കാൾ ($userBirthYear) മുതിർന്നതാണ്.';
      } else if (targetBirthYear > userBirthYear) {
        ageComparisonText = 'ജനന വർഷ പ്രകാരം നിങ്ങൾ ($userBirthYear) സ്കാൻ ചെയ്ത വ്യക്തിയേക്കാൾ ($targetBirthYear) മുതിർന്നതാണ്.';
      } else {
        ageComparisonText = 'ഇരുവരും ഒരേ വർഷം ജനിച്ചവരാണ് ($userBirthYear).';
      }
    }

    final bool isExplicitSibling = modelTarget.relationRole.contains('സഹോദര') ||
        modelTarget.relationRole.contains('brother') ||
        modelTarget.relationRole.contains('sister') ||
        modelTarget.relationRole.contains('ചേട്ടൻ') ||
        modelTarget.relationRole.contains('അനിയ') ||
        modelTarget.relationRole.contains('ചേച്ചി');

    final bool isExplicitParentOrAunt = modelTarget.relationRole.contains('അമ്മ') ||
        modelTarget.relationRole.contains('mother') ||
        modelTarget.relationRole.contains('മാതാവ്') ||
        modelTarget.relationRole.contains('അച്ഛൻ') ||
        modelTarget.relationRole.contains('father') ||
        modelTarget.relationRole.contains('പിതാവ്') ||
        modelTarget.relationRole.contains('അമ്മായി') ||
        modelTarget.relationRole.contains('മാമൻ');

    int genDiff = nodeTarget.generationLevel - nodeUser.generationLevel;
    if (genDiff == 0 && isExplicitParentOrAunt) {
      genDiff = -1;
    }
    // Explicit tree generation level differences are preserved
    if (genDiff == 0 && !isExplicitSibling && targetAge != null && userAge != null) {
      final int ageDiff = targetAge - userAge;
      if (ageDiff >= 60) {
        genDiff = -3;
      } else if (ageDiff >= 40) {
        genDiff = -2;
      } else if (ageDiff >= 18) {
        genDiff = -1;
      } else if (ageDiff <= -60) {
        genDiff = 3;
      } else if (ageDiff <= -40) {
        genDiff = 2;
      } else if (ageDiff <= -18) {
        genDiff = 1;
      } else {
        genDiff = 0;
      }
    }

    final bool isMale = modelTarget.isMale;
    final bool isUserMale = modelUser.isMale;

    String primaryTitle = "";
    String reciprocalTitle = "";
    String explanation = "";
    String exactRelationship = "";

    // 1. ഒരേ തലമുറ (Generation Diff == 0: ചേട്ടൻ, അനിയൻ, അളിയൻ, ഏടത്തി...)
    if (genDiff == 0) {
      if (isSameLineage) {
        final tharavaduLabel = isSameTharavadu ? "സ്വന്തം തറവാട്ടിലെ" : "സഗോത്ര ശാഖയിലെ";
        if (isMale) {
          if (isTargetOlder == true) {
            primaryTitle = "ചേട്ടൻ";
            reciprocalTitle = isUserMale ? "അനിയൻ" : "അനിയത്തി";
            exactRelationship = "$tharavaduLabel മുതിർന്ന സഹോദരൻ (ചേട്ടൻ)";
            explanation = "പ്രായ പരിശോധന പ്രകാരം സ്കാൻ ചെയ്ത വ്യക്തി നിങ്ങളേക്കാൾ മുതിർന്നയാളാണ്. $ageComparisonText കുറിച്ച്യ ആചാരപ്രകാരം സ്വന്തം തറവാട്ടിലെ/വംശത്തിലെ മുതിർന്ന ആൺസഹോദരനെ 'ചേട്ടൻ' എന്നും, ഇളയയാളെ '${isUserMale ? "അനിയൻ" : "അനിയത്തി"}' എന്നും വിളിക്കുന്നു.";
          } else if (isTargetOlder == false) {
            primaryTitle = "അനിയൻ";
            reciprocalTitle = isUserMale ? "ചേട്ടൻ" : "ചേച്ചി";
            exactRelationship = "$tharavaduLabel ഇളയ സഹോദരൻ (അനിയൻ)";
            explanation = "പ്രായ പരിശോധന പ്രകാരം നിങ്ങൾ സ്കാൻ ചെയ്ത വ്യക്തിയേക്കാൾ മുതിർന്നയാളാണ്. $ageComparisonText കുറിച്ച്യ ആചാരപ്രകാരം സ്വന്തം തറവാട്ടിലെ/വംശത്തിലെ ഇളയ ആൺസഹോദരനെ 'അനിയൻ' എന്നും, മുതിർന്നയാളെ '${isUserMale ? "ചേട്ടൻ" : "ചേച്ചി"}' എന്നും വിളിക്കുന്നു.";
          } else {
            primaryTitle = "ചേട്ടൻ";
            reciprocalTitle = isUserMale ? "അനിയൻ" : "അനിയത്തി";
            exactRelationship = "$tharavaduLabel സഹോദരൻ (ചേട്ടൻ)";
            explanation = "കുറിച്ച്യ ആചാരപ്രകാരം ഒരേ തറവാട്ടിൽ/വംശത്തിൽ ജനിച്ച സഹോദര സ്ഥാനീയൻ. പരസ്പര പ്രായ പരിശോധന പ്രകാരം മുതിർന്നയാളെ 'ചേട്ടൻ' എന്നും ഇളയയാളെ 'അനിയൻ' എന്നും ആചാരപരമായി വിളിക്കുന്നു.";
          }
        } else {
          if (isTargetOlder == true) {
            primaryTitle = "ചേച്ചി";
            reciprocalTitle = isUserMale ? "അനിയൻ" : "അനിയത്തി";
            exactRelationship = "$tharavaduLabel മുതിർന്ന സഹോദരി (ചേച്ചി)";
            explanation = "പ്രായ പരിശോധന പ്രകാരം സ്കാൻ ചെയ്ത വ്യക്തി നിങ്ങളേക്കാൾ മുതിർന്നയാളാണ്. $ageComparisonText കുറിച്ച്യ ആചാരപ്രകാരം സ്വന്തം തറവാട്ടിൽ/വംശത്തിൽ ജനിച്ച മുതിർന്ന പെൺസഹോദരിയെ 'ചേച്ചി' എന്നും, ഇളയയാളെ '${isUserMale ? "അനിയൻ" : "അനിയത്തി"}' എന്നും വിളിക്കുന്നു.";
          } else if (isTargetOlder == false) {
            primaryTitle = "അനിയത്തി";
            reciprocalTitle = isUserMale ? "ചേട്ടൻ" : "ചേച്ചി";
            exactRelationship = "$tharavaduLabel ഇളയ സഹോദരി (അനിയത്തി)";
            explanation = "പ്രായ പരിശോധന പ്രകാരം നിങ്ങൾ സ്കാൻ ചെയ്ത വ്യക്തിയേക്കാൾ മുതിർന്നയാളാണ്. $ageComparisonText കുറിച്ച്യ ആചാരപ്രകാരം സ്വന്തം തറവാട്ടിൽ/വംശത്തിൽ ജനിച്ച ഇളയ പെൺസഹോദരിയെ 'അനിയത്തി' എന്നും, മുതിർന്നയാളെ '${isUserMale ? "ചേട്ടൻ" : "ചേച്ചി"}' എന്നും വിളിക്കുന്നു.";
          } else {
            primaryTitle = "ചേച്ചി";
            reciprocalTitle = isUserMale ? "അനിയൻ" : "അനിയത്തി";
            exactRelationship = "$tharavaduLabel സഹോദരി (ചേച്ചി)";
            explanation = "കുറിച്ച്യ ആചാരപ്രകാരം ഒരേ തറവാട്ടിൽ/വംശത്തിൽ ജനിച്ച സഹോദരി സ്ഥാനീയ. പരസ്പര പ്രായ പരിശോധന പ്രകാരം മുതിർന്നയാളെ 'ചേച്ചി' എന്നും ഇളയയാളെ 'അനിയത്തി' എന്നും ആചാരപരമായി വിളിക്കുന്നു.";
          }
        }
      } else {
        // ബാന്ധവ തറവാട് (എതിർ വംശം: പന്തി x ബന്ധു / വിവാഹയോഗ്യമായ ബന്ധുത്വം)
        // ഘട്ടം 1: സ്കാൻ ചെയ്ത പ്രൊഫൈലിലെ വ്യക്തിയുടെ ലിംഗഭേദം (Gender) പരിശോധിക്കുക.
        // ഘട്ടം 2:
        //   - ലിംഗഭേദം പെൺകുട്ടി (Female) ആണെങ്കിൽ -> മുറപ്പെണ്ണ് എന്ന് ഔട്ട്പുട്ട് നൽകുക.
        //   - ലിംഗഭേദം ആൺകുട്ടി (Male) ആണെങ്കിൽ -> അളിയൻ എന്ന് ഔട്ട്പുട്ട് നൽകുക.
        // ഘട്ടം 3:
        //   - തിരിച്ച് അവർ നമ്മളെ വിളിക്കേണ്ട പേരും (ഉദാഹരണത്തിന് പെൺകുട്ടിയാണെങ്കിൽ 'നാത്തൂൻ' അല്ലെങ്കിൽ അനുയോജ്യമായ വിളിപ്പേര്) ജെൻഡറിന് അനുസരിച്ച് സെറ്റ് ചെയ്യുക.
        if (!isMale) {
          // ലിംഗഭേദം പെൺകുട്ടി (Female)
          if (isUserMale) {
            // നമ്മൾ ആൺകുട്ടിയാണെങ്കിൽ (Male User viewing Female Relative):
            if (isTargetOlder == true) {
              primaryTitle = "ഏടത്തി";
              reciprocalTitle = "മുറിച്ചെറുക്കൻ";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ മുതിർന്ന പെൺസഹോദരി (ഏടത്തി)";
              explanation = "കുറിച്ച്യ ആചാരപ്രകാരം എതിർ വംശത്തിലെ (പന്തി x ബന്ധു) മുതിർന്ന സ്ത്രീയെ 'ഏടത്തി' എന്ന് വിളിക്കുന്നു. അവർ നിങ്ങളെ 'മുറിച്ചെറുക്കൻ' എന്ന് ആചാരപരമായി തിരിച്ച് വിളിക്കുന്നു. $ageComparisonText";
            } else {
              primaryTitle = "മുറപ്പെണ്ണ്";
              reciprocalTitle = "ചേട്ടൻ";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ പെൺസഹോദരി (മുറപ്പെണ്ണ്)";
              explanation = "കുറിച്ച്യ ആചാരപ്രകാരം എതിർ വംശത്തിലെ (പന്തി x ബന്ധു) വിവാഹയോഗ്യയായ പെൺകുട്ടിയെ 'മുറപ്പെണ്ണ്' എന്ന് വിളിക്കുന്നു. അവർ നിങ്ങളെ 'ചേട്ടൻ' എന്ന് ആചാരപരമായി തിരിച്ച് വിളിക്കുന്നു. $ageComparisonText";
            }
          } else {
            // നമ്മൾ പെൺകുട്ടിയാണെങ്കിൽ (Female User viewing Female Relative):
            if (isTargetOlder == true) {
              primaryTitle = "ഏടത്തി";
              reciprocalTitle = "നാത്തൂൻ";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ മുതിർന്ന പെൺസഹോദരി (ഏടത്തി)";
            } else {
              primaryTitle = "മുറപ്പെണ്ണ്";
              reciprocalTitle = "നാത്തൂൻ";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ പെൺസഹോദരി (മുറപ്പെണ്ണ്)";
            }
            explanation = "കുറിച്ച്യ ആചാരപ്രകാരം പെൺകുട്ടികൾ തമ്മിൽ ബാന്ധവ തറവാടുകളിലെ പരസ്പര വിളിപ്പേര് 'മുറപ്പെണ്ണ്' അല്ലെങ്കിൽ 'നാത്തൂൻ' എന്നാണ്. $ageComparisonText";
          }
        } else {
          // ലിംഗഭേദം ആൺകുട്ടി (Male)
          if (!isUserMale) {
            // നമ്മൾ പെൺകുട്ടിയാണെങ്കിൽ (Female User viewing Male Relative):
            if (isTargetOlder == true) {
              primaryTitle = "ചേട്ടൻ";
              reciprocalTitle = "മുറപ്പെണ്ണ്";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ മുതിർന്ന ആൺസഹോദരൻ (ചേട്ടൻ)";
              explanation = "കുറിച്ച്യ ആചാരപ്രകാരം ബാന്ധവ തറവാട്ടിലെ മുതിർന്ന ആൺസഹോദരനെ 'ചേട്ടൻ' എന്ന് ആചാരപരമായി വിളിക്കുന്നു. അവർ നിങ്ങളെ 'മുറപ്പെണ്ണ്' എന്ന് വിളിക്കുന്നു. $ageComparisonText";
            } else if (isTargetOlder == false) {
              primaryTitle = "മുറിച്ചെറുക്കൻ";
              reciprocalTitle = "ഏടത്തി";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ ഇളയ ആൺസഹോദരൻ (മുറിച്ചെറുക്കൻ)";
              explanation = "കുറിച്ച്യ ആചാരപ്രകാരം ബാന്ധവ തറവാട്ടിലെ ഇളയ ആൺസഹോദരനെ 'മുറിച്ചെറുക്കൻ' എന്ന് ആചാരപരമായി വിളിക്കുന്നു. അവർ നിങ്ങളെ 'ഏടത്തി' എന്ന് തിരിച്ച് വിളിക്കുന്നു. $ageComparisonText";
            } else {
              primaryTitle = "അളിയൻ";
              reciprocalTitle = "മുറപ്പെണ്ണ്";
              exactRelationship = "ബാന്ധവ തറവാട്ടിലെ ആൺസഹോദരൻ (അളിയൻ)";
              explanation = "കുറിച്ച്യ ആചാരപ്രകാരം എതിർ വംശത്തിലെ ആൺകുട്ടിയെ 'അളിയൻ' എന്ന് വിളിക്കുന്നു. അവർ നിങ്ങളെ 'മുറപ്പെണ്ണ്' എന്ന് തിരിച്ച് വിളിക്കുന്നു. $ageComparisonText";
            }
          } else {
            // നമ്മൾ ആൺകുട്ടിയാണെങ്കിൽ (Male User viewing Male Relative):
            primaryTitle = "അളിയൻ";
            reciprocalTitle = "അളിയൻ";
            exactRelationship = "ബാന്ധവ തറവാട്ടിലെ ആൺസഹോദരൻ (അളിയൻ / മച്ചിനൻ)";
            explanation = "കുറിച്ച്യ ആചാരപ്രകാരം എതിർ വംശത്തിലെ (പന്തി x ബന്ധു) സമപ്രായക്കാരായ പുരുഷന്മാർ പരസ്പരം 'അളിയൻ' എന്ന് അഭിസംബോധന ചെയ്യുന്നു. $ageComparisonText";
          }
        }
      }
    }

    // 2. ഒരു തലമുറ മുകളിൽ (Generation Diff == -1: അച്ഛൻ, അമ്മ, മാമൻ, അമ്മായി...)
    else if (genDiff == -1) {
      if (isSameLineage) {
        if (isMale) {
          primaryTitle = (isTargetOlder != false) ? "വല്യച്ഛൻ" : "ചിറ്റപ്പൻ";
          reciprocalTitle = isUserMale ? "മകൻ" : "മകൾ";
          exactRelationship = "പിതൃസഹോദര സ്ഥാനീയൻ ($primaryTitle)";
          explanation = "സ്വന്തം വംശത്തിലെ പിതൃസഹോദര സ്ഥാനീയരായ മുതിർന്നവരെ 'വല്യച്ഛൻ' അല്ലെങ്കിൽ 'ചിറ്റപ്പൻ' എന്ന് വിളിക്കുന്നു. $ageComparisonText";
        } else {
          primaryTitle = (isTargetOlder != false) ? "വല്യമ്മ" : "കുഞ്ഞമ്മ";
          reciprocalTitle = isUserMale ? "മകൻ" : "മകൾ";
          exactRelationship = "മാതൃസഹോദരി സ്ഥാനീയ ($primaryTitle)";
          explanation = "സ്വന്തം വംശത്തിലെ മാതൃസഹോദരി സ്ഥാനീയരായ മുതിർന്നവരെ 'വല്യമ്മ' അല്ലെങ്കിൽ 'കുഞ്ഞമ്മ' എന്ന് വിളിക്കുന്നു. $ageComparisonText";
        }
      } else {
        if (isMale) {
          primaryTitle = "മാമൻ";
          reciprocalTitle = isUserMale ? "മരുമകൻ" : "മരുമകൾ";
          exactRelationship = "മാതൃസഹോദരൻ (മാമൻ / അമ്മാവൻ)";
          explanation = "കുറിച്ച്യർ ആചാരപ്രകാരം അമ്മയുടെ സഹോദരന്മാരെയും കാരണവന്മാരെയും 'മാമൻ' (അമ്മാവൻ) എന്ന് വിളിക്കുന്നു. $ageComparisonText";
        } else {
          primaryTitle = "അമ്മായി";
          reciprocalTitle = isUserMale ? "മരുമകൻ" : "മരുമകൾ";
          exactRelationship = "അമ്മായി (അമ്മാവന്റെ ഭാര്യ / അച്ഛന്റെ സഹോദരി)";
          explanation = "എതിർ വംശത്തിലെ മുതിർന്ന സ്ത്രീകളെയും അമ്മാവന്റെ ഭാര്യയെയും 'അമ്മായി' എന്ന് ആചാരപരമായി വിളിക്കുന്നു. $ageComparisonText";
        }
      }
    }

    // 3. ഒരു തലമുറ താഴെ (Generation Diff == 1: മക്കൾ, മരുമക്കൾ...)
    else if (genDiff == 1) {
      if (isSameLineage) {
        primaryTitle = isMale ? "മകൻ" : "മകൾ";
        reciprocalTitle = isUserMale ? "അച്ഛൻ / ചിറ്റപ്പൻ" : "അമ്മ / കുഞ്ഞമ്മ";
        exactRelationship = isMale ? "അടുത്ത തലമുറയിലെ മകൻ" : "അടുത്ത തലമുറയിലെ മകൾ";
        explanation = "സ്വന്തം പക്ഷത്തിലെ അടുത്ത തലമുറയിലെ മക്കൾ. $ageComparisonText";
      } else {
        primaryTitle = isMale ? "മരുമകൻ" : "മരുമകൾ";
        reciprocalTitle = isUserMale ? "മാമൻ" : "അമ്മായി";
        exactRelationship = isMale ? "അനന്തരവൻ (മരുമകൻ)" : "അനന്തരവൾ (മരുമകൾ)";
        explanation = "കുറിച്ച്യർ മാതൃദായ ആചാരപ്രകാരം എതിർ പക്ഷത്തിലെ അടുത്ത തലമുറ മരുമക്കളാണ് (അനന്തരവർ). $ageComparisonText";
      }
    }

    // 4. രണ്ട് തലമുറ മുകളിൽ (Generation Diff == -2: മുത്തശ്ശൻ / മുത്തശ്ശി തലമുറ)
    else if (genDiff == -2) {
      if (isMale) {
        primaryTitle = (isTargetOlder != false) ? "തടിയച്ചൻ" : "അച്ചാച്ചൻ";
        exactRelationship = (isTargetOlder != false)
            ? "മുത്തശ്ശൻ പദവി (തടിയച്ചൻ / അച്ചാച്ചൻ)"
            : "മുത്തശ്ശൻ പദവി (അച്ചാച്ചൻ)";
        explanation = "മുത്തശ്ശൻ പദവിയിലുള്ള മുതിർന്ന കാരണവന്മാരെ 'അച്ചാച്ചൻ' അല്ലെങ്കിൽ 'തടിയച്ചൻ' എന്ന് വിളിക്കുന്നു. $ageComparisonText";
      } else {
        primaryTitle = (isTargetOlder != false) ? "തടിയമ്മ" : "അച്ചമ്മ";
        exactRelationship = (isTargetOlder != false)
            ? "മുത്തശ്ശി പദവി (തടിയമ്മ / അച്ചമ്മ)"
            : "മുത്തശ്ശി പദവി (അച്ചമ്മ)";
        explanation = "മുത്തശ്ശി പദവിയിലുള്ള കാരണവത്തികളെ 'അച്ചമ്മ' അല്ലെങ്കിൽ 'തടിയമ്മ' എന്ന് വിളിക്കുന്നു. $ageComparisonText";
      }
      reciprocalTitle = isUserMale ? "കൊച്ചുമകൻ" : "കൊച്ചുമകൾ";
    }

    // 5. മൂന്നോ അതിലധികമോ തലമുറ മുകളിൽ (Generation Diff <= -3)
    else if (genDiff <= -3) {
      if (isMale) {
        primaryTitle = "പൂപ്പൻ";
        exactRelationship = "ഏറ്റവും മുതിർന്ന കാരണവർ / മുതുമുത്തശ്ശൻ (പൂപ്പൻ)";
        explanation = "കുറിച്ച്യ പരമ്പരയിലെ ഏറ്റവും മുതിർന്ന കാരണവന്മാരെ 'പൂപ്പൻ' എന്ന് ആചാരപരമായി ബഹുമാനത്തോടെ വിളിക്കുന്നു. $ageComparisonText";
      } else {
        primaryTitle = "ചാച്ചി";
        exactRelationship = "ഏറ്റവും മുതിർന്ന കാരണവത്തി / മുതുമുത്തശ്ശി (ചാച്ചി)";
        explanation = "കുറിച്ച്യ പരമ്പരയിലെ ഏറ്റവും മുതിർന്ന കാരണവത്തികളെ 'ചാച്ചി' എന്ന് ആചാരപരമായി ബഹുമാനത്തോടെ വിളിക്കുന്നു. $ageComparisonText";
      }
      reciprocalTitle = isUserMale ? "മുതുകൊച്ചുമകൻ / പരമ്പര" : "മുതുകൊച്ചുമകൾ / പരമ്പര";
    }

    // 6. രണ്ട് തലമുറ താഴെ (Generation Diff == 2: കൊച്ചുമക്കൾ)
    else if (genDiff == 2) {
      primaryTitle = isMale ? "കൊച്ചുമകൻ" : "കൊച്ചുമകൾ";
      reciprocalTitle = isUserMale ? "അച്ചാച്ചൻ" : "അച്ചമ്മ";
      exactRelationship = "കൊച്ചുമക്കളുടെ തലമുറ";
      explanation = "രണ്ട് തലമുറ താഴെയുള്ള കൊച്ചുമക്കൾ. $ageComparisonText";
    }

    // 7. മൂന്നോ അതിലധികമോ തലമുറ താഴെ (Generation Diff >= 3: മുതുകൊച്ചുമക്കൾ / പരമ്പര)
    else if (genDiff >= 3) {
      primaryTitle = isMale ? "മുതുകൊച്ചുമകൻ" : "മുതുകൊച്ചുമകൾ";
      reciprocalTitle = isUserMale ? "പൂപ്പൻ" : "ചാച്ചി";
      exactRelationship = "പരമ്പര / മുതുകൊച്ചുമക്കൾ";
      explanation = "പരമ്പരയിലെ മുതുകൊച്ചുമക്കൾ. $ageComparisonText";
    }

    return {
      "callTargetAs": primaryTitle,
      "targetCallsUserAs": reciprocalTitle,
      "relationshipNote": explanation,
      "relationshipTitle": exactRelationship,
      "youCallTarget": primaryTitle,
      "targetCallsYou": reciprocalTitle,
      "customaryContext": explanation,
      "clanRelationType": isSameTharavadu
          ? "same_tharavadu"
          : (isSameLineage ? "same_moiety" : "opposite_moiety"),
      "isTargetOlder": isTargetOlder == true
          ? "true"
          : (isTargetOlder == false ? "false" : "unknown"),
      "userAge": userAge?.toString() ?? "",
      "targetAge": targetAge?.toString() ?? "",
      "ageComparisonNote": ageComparisonText,
      "ageBadge": (isTargetOlder == true)
          ? "മുതിർന്നയാൾ"
          : (isTargetOlder == false ? "ഇളയയാൾ" : "സമപ്രായം"),
    };
  }

  /// 🏛️ കുറിച്ച്യർ പൂർവ്വിക പരമ്പര ബന്ധുത്വ പദവികൾ (Kurichiyar Ancestral Kinship Hierarchy)
  static String resolveAncestralKinshipTitle({
    required bool isMale,
    int generationDepth = 2, // 2 = Grandparent, 3+ = Great-grandparent / Eldest
    bool isElderLevel = false,
  }) {
    if (isMale) {
      if (generationDepth >= 3) return 'പൂപ്പൻ';
      return isElderLevel ? 'തടിയച്ചൻ' : 'അച്ചാച്ചൻ';
    } else {
      if (generationDepth >= 3) return 'ചാച്ചി';
      return isElderLevel ? 'തടിയമ്മ' : 'അച്ചമ്മ';
    }
  }

  static const List<String> maleAncestralTitles = ['അച്ചാച്ചൻ', 'തടിയച്ചൻ', 'പൂപ്പൻ'];
  static const List<String> femaleAncestralTitles = ['അച്ചമ്മ', 'തടിയമ്മ', 'ചാച്ചി'];

  /// സമഗ്ര കുറിച്ച്യർ വിവാഹ പൊരുത്ത പരിശോധന (Comprehensive Marriage & Exogamy Compatibility)
  static KinshipEvaluationResult evaluateMarriageCompatibility({
    required dynamic user,
    required dynamic target,
  }) {
    final personUser = _toPersonModel(user, defaultId: 'user', defaultName: 'ഞാൻ');
    final personTarget = _toPersonModel(target, defaultId: 'target', defaultName: 'സ്കാൻ ചെയ്തയാൾ');
    return KinshipService.instance.checkCompatibility(personUser, personTarget);
  }

  static PersonNode _toPersonNode(
    dynamic data, {
    int defaultLevel = 2,
    String defaultName = 'അംഗം',
  }) {
    if (data is PersonNode) return data;
    if (data is PersonModel) {
      return PersonNode.fromPersonModel(data, generationLevel: defaultLevel);
    }
    if (data is Map<String, dynamic>) {
      return PersonNode.fromMap(data);
    }
    if (data is Map) {
      return PersonNode.fromMap(Map<String, dynamic>.from(data));
    }
    if (data is String) {
      final model = PersonModel.fromQrString(data);
      return PersonNode.fromPersonModel(model, generationLevel: defaultLevel);
    }
    return PersonNode(
      id: 'unknown',
      name: defaultName,
      gender: Gender.male,
      dateOfBirth: DateTime(2000, 1, 1),
      lineage: LineageGroup.bandhu,
      generationLevel: defaultLevel,
    );
  }

  static PersonModel _toPersonModel(
    dynamic data, {
    required String defaultId,
    required String defaultName,
  }) {
    if (data is PersonModel) {
      return data;
    }
    if (data is PersonNode) {
      return PersonModel(
        id: data.id,
        name: data.name,
        photoUrl: null,
        tharavadu: '',
        relationRole: '',
        gender: data.gender == Gender.male ? 'male' : 'female',
        moiety: data.lineage == LineageGroup.panthi ? 'പന്തി' : 'ബന്ധു',
        dateOfBirth: data.dateOfBirth,
        birthYear: data.dateOfBirth.year.toString(),
        age: DateTime.now().year - data.dateOfBirth.year,
      );
    }
    if (data is Map<String, dynamic>) {
      return PersonModel.fromMap(data, defaultId);
    }
    if (data is Map) {
      final converted = Map<String, dynamic>.from(data);
      return PersonModel.fromMap(converted, defaultId);
    }
    if (data is String) {
      return PersonModel.fromQrString(data);
    }
    return PersonModel(
      id: defaultId,
      name: defaultName,
      photoUrl: null,
      tharavadu: '',
      relationRole: '',
      gender: 'unknown',
    );
  }

  /// 🌿 തത്സമയ ഡൈനാമിക് ബന്ധുത്വ നിർണ്ണയം (Dynamic Kinship Resolution)
  static Map<String, dynamic> resolveDynamicKinship({
    required dynamic scannerUser,
    required dynamic targetUser,
  }) {
    final addressInfo = resolveKinship(user: scannerUser, target: targetUser);
    final evaluation = evaluateMarriageCompatibility(user: scannerUser, target: targetUser);

    return {
      "youCallTarget": addressInfo["callTargetAs"] ?? addressInfo["youCallTarget"] ?? "",
      "targetCallsYou": addressInfo["targetCallsUserAs"] ?? addressInfo["targetCallsYou"] ?? "",
      "callTargetAs": addressInfo["callTargetAs"] ?? "",
      "targetCallsUserAs": addressInfo["targetCallsUserAs"] ?? "",
      "relationshipNote": addressInfo["relationshipNote"] ?? "",
      "relationshipTitle": evaluation.relationshipTitle,
      "isAllowed": evaluation.isAllowed,
      "verdictTitle": evaluation.verdictTitle,
      "detailedReason": evaluation.detailedReason,
      "evaluation": evaluation,
    };
  }
}

/// Centralized Kinship & Moiety Service matching the Admin Panel and QR/Proximity specs
/// Enforces:
/// 1. Dual-Moiety Exogamy Rule: Marriage allowed ONLY between different moieties (ബന്ധു x പന്തി = MATCH)
/// 2. Same Clan Prohibition: Marriage within same moiety (ബന്ധു x ബന്ധു or പന്തി x പന്തി = NOT ALLOWED)
/// 3. Restricted Tharavadus: Prohibited if either tharavadu is in the other's restricted lineage list
class KinshipService {
  KinshipService._() {
    _initFromLocalSources();
    TharavaduService.instance.addListener(() {
      for (final clan in TharavaduService.allClans) {
        _indexClan(clan);
      }
    });
  }
  static final KinshipService instance = KinshipService._();
  factory KinshipService() => instance;

  final Map<String, Clan> _tharavadMap = {};
  bool _isInitialized = false;

  void _initFromLocalSources() {
    // 1. Index from static TharavaduData master list (all 57 authentic clans)
    for (final map in TharavaduData.tharavadList) {
      final clan = Clan.fromMap(map);
      _indexClan(clan);
    }
    // 2. Index from TharavaduService.allClans if available
    for (final clan in TharavaduService.allClans) {
      _indexClan(clan);
    }
    _isInitialized = _tharavadMap.isNotEmpty;
    debugPrint('KinshipService: Initialized ${_tharavadMap.length} tharavadu keys from local master.');
  }

  /// Syncs and caches all tharavadus from local sources without unnecessary Firestore reads
  Future<void> syncTharavadsFromFirestore({bool forceRefresh = false}) async {
    // Ensure in-memory local clans are always indexed first
    if (!_isInitialized || _tharavadMap.isEmpty) {
      _initFromLocalSources();
    } else {
      for (var clan in TharavaduService.allClans) {
        _indexClan(clan);
      }
    }

    // Skip Firestore completely if we already have the complete 57 clans indexed
    if (!forceRefresh && _isInitialized && _tharavadMap.isNotEmpty) {
      debugPrint('KinshipService: In-memory tharavadu index already complete (${_tharavadMap.length} keys). 0 Firestore reads used.');
      return;
    }

    try {
      // 1. Fetch from Firestore 'tharavads' collection
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('tharavads')
          .get(const GetOptions(source: Source.serverAndCache));

      // 2. Fallback to 'tharavadus' collection if empty
      if (snapshot.docs.isEmpty) {
        snapshot = await FirebaseFirestore.instance
          .collection('tharavadus')
          .get(const GetOptions(source: Source.serverAndCache));
      }

      if (snapshot.docs.isNotEmpty) {
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final parsedId = data['id'] is int
              ? data['id'] as int
              : (int.tryParse(data['id']?.toString() ?? '') ??
                  (int.tryParse(doc.id) ?? 0));
          data['id'] = parsedId;
          final clan = Clan.fromMap(data);
          _indexClan(clan);
        }
      }

      // Also ensure TharavaduService in-memory clans are indexed
      for (var clan in TharavaduService.allClans) {
        _indexClan(clan);
      }

      _isInitialized = true;
      debugPrint('KinshipService: Indexed ${_tharavadMap.length} tharavadu keys.');
    } catch (e) {
      debugPrint('KinshipService sync note: $e');
      _initFromLocalSources();
    }
  }

  void _indexClan(Clan clan) {
    if (clan.id > 0) {
      _tharavadMap['id_${clan.id}'] = clan;
    }
    if (clan.tharavaduNumber != null && clan.tharavaduNumber! > 0) {
      _tharavadMap['num_${clan.tharavaduNumber}'] = clan;
    }
    final nameKey = clan.name.trim().toLowerCase();
    if (nameKey.isNotEmpty) {
      _tharavadMap['name_$nameKey'] = clan;
    }
    final nameMlKey = clan.nameMl.trim().toLowerCase();
    if (nameMlKey.isNotEmpty) {
      _tharavadMap['name_$nameMlKey'] = clan;
    }
    final subKey = clan.subName.trim().toLowerCase();
    if (subKey.isNotEmpty) {
      _tharavadMap['name_$subKey'] = clan;
    }
    final dispKey = clan.displayName.trim().toLowerCase();
    if (dispKey.isNotEmpty) {
      _tharavadMap['name_$dispKey'] = clan;
    }
    // Also index single-word aliases for backward compatibility
    if (clan.id == 57 || clan.displayName == 'പെരിഞ്ചോല പെരിഞ്ചോല') {
      _tharavadMap['name_പെരിഞ്ചോല'] = clan;
      _tharavadMap['name_perinjola'] = clan;
    }
    if (clan.id == 23 || clan.name.contains('Puchiyeri') || clan.nameMl.contains('പുച്ചേരി') || clan.nameMl.contains('പുച്ചിയേരി')) {
      _tharavadMap['name_പുച്ചേരി'] = clan;
      _tharavadMap['name_പുച്ചിയേരി'] = clan;
      _tharavadMap['name_പുച്ചേരി ചായമിൽ'] = clan;
      _tharavadMap['name_പുച്ചിയേരി ചായമൽ'] = clan;
    }
  }

  /// Resolves any clan/tharavadu representation (Clan, UserProfile, ID, number, name, or Map)
  Clan? resolveTharavadu(dynamic input) {
    if (!_isInitialized && _tharavadMap.isEmpty) {
      for (var c in TharavaduService.allClans) {
        _indexClan(c);
      }
    }

    if (input == null) return null;

    if (input is Clan) return input;

    if (input is UserProfile) {
      // Prioritize mother's clan (Matrilineal root in Kurichiyar culture)
      if (input.motherClanId > 0) {
        final c = getClanById(input.motherClanId) ?? _tharavadMap['id_${input.motherClanId}'];
        if (c != null) return c;
      }
      if (input.tharavaduId > 0) {
        final c = getClanById(input.tharavaduId) ?? _tharavadMap['id_${input.tharavaduId}'];
        if (c != null) return c;
      }
      if (input.motherTharavadu != null && input.motherTharavadu!.isNotEmpty) {
        final c = resolveTharavadu(input.motherTharavadu);
        if (c != null) return c;
      }
      if (input.tharavaduName.isNotEmpty) {
        final c = resolveTharavadu(input.tharavaduName);
        if (c != null) return c;
      }
      if (input.fatherClanId > 0) {
        final c = getClanById(input.fatherClanId) ?? _tharavadMap['id_${input.fatherClanId}'];
        if (c != null) return c;
      }
      return null;
    }

    if (input is int) {
      return getClanById(input) ??
          _tharavadMap['id_$input'] ??
          _tharavadMap['num_$input'];
    }

    if (input is Map<String, dynamic>) {
      return Clan.fromMap(input);
    }

    if (input is String) {
      final clean = input.trim();
      if (clean.isEmpty) return null;

      final asInt = int.tryParse(clean);
      if (asInt != null) {
        final c = getClanById(asInt) ?? _tharavadMap['id_$asInt'] ?? _tharavadMap['num_$asInt'];
        if (c != null) return c;
      }

      final byName = getClanByName(clean);
      if (byName != null) return byName;

      final lower = clean.toLowerCase();
      if (_tharavadMap.containsKey('name_$lower')) {
        return _tharavadMap['name_$lower'];
      }

      for (var c in TharavaduService.allClans) {
        if (c.name.toLowerCase().contains(lower) ||
            lower.contains(c.name.toLowerCase()) ||
            c.nameMl.contains(clean) ||
            clean.contains(c.nameMl) ||
            (c.subName.isNotEmpty && (c.subName.toLowerCase().contains(lower) || lower.contains(c.subName.toLowerCase()))) ||
            c.displayName.toLowerCase().contains(lower) ||
            lower.contains(c.displayName.toLowerCase()) ||
            ((clean.contains('ചായമൽ') || clean.contains('ചയിമ്മൽ')) &&
                c.nameMl.contains('പുച്ചിയേരി'))) {
          return c;
        }
      }
    }

    return null;
  }

  /// Extracts the exact moiety group ('ബന്ധു' or 'പന്തി') for any input
  String extractMoietyGroup(dynamic input) {
    if (input == null) return 'പന്തി';

    Clan? clan;
    if (input is Clan) {
      clan = input;
    } else {
      clan = resolveTharavadu(input);
    }

    if (clan != null) {
      final cg = clan.clanGroup.toLowerCase().trim();
      final gn = clan.groupName.toLowerCase().trim();
      final tp = clan.type.toLowerCase().trim();

      // Check Bandhu first
      if (cg.contains('ബന്ധു') ||
          cg.contains('bandhu') ||
          gn.contains('ബന്ധു') ||
          gn.contains('bandhu') ||
          tp.contains('ബന്ധു') ||
          tp.contains('bandhu') ||
          clan.isBandhu) {
        return 'ബന്ധു';
      }

      // Check Panthi
      if (cg.contains('പന്തി') ||
          cg.contains('panthi') ||
          cg.contains('pandi') ||
          gn.contains('പന്തി') ||
          gn.contains('panthi') ||
          gn.contains('pandi') ||
          tp.contains('പന്തി') ||
          tp.contains('panthi') ||
          tp.contains('pandi') ||
          clan.isPanthi) {
        return 'പന്തി';
      }

      // Traditional 57 Tharavadu division ID check:
      // 1 to 27 are Panthi, 28 to 57 are Bandhu
      if (clan.id > 0) {
        if (clan.id <= 27) return 'പന്തി';
        if (clan.id >= 28 && clan.id <= 57) return 'ബന്ധു';
      }
      if (clan.tharavaduNumber != null && clan.tharavaduNumber! > 0) {
        if (clan.tharavaduNumber! <= 27) return 'പന്തി';
        if (clan.tharavaduNumber! >= 28 && clan.tharavaduNumber! <= 57) return 'ബന്ധു';
      }
    }

    final str = input.toString().toLowerCase().trim();
    if (str.contains('bandhu') || str.contains('ബന്ധു')) {
      return 'ബന്ധു';
    }
    if (str.contains('panthi') || str.contains('pandi') || str.contains('പന്തി')) {
      return 'പന്തി';
    }

    return 'പന്തി'; // Safe fallback
  }

  /// 🌿 തറവാട് നാമത്തിൽ നിന്ന് വംശ ശാഖ / മൊയ്‌റ്റി (Moiety: 'പന്തി' അല്ലെങ്കിൽ 'ബന്ധു') കണ്ടെത്തുന്നു
  String getMoiety(String tharavaduName) {
    final clean = tharavaduName.trim().toLowerCase();
    if (clean.isEmpty) return 'ബന്ധു';

    // 1. പ്രാമാണിക 57 തറവാടുകളുടെ മാസ്റ്റർ ഡാറ്റയിൽ തിരയുന്നു (TharavaduData)
    for (final clan in TharavaduData.tharavadList) {
      final nameEn = (clan['name'] ?? '').toString().toLowerCase();
      final nameMl = (clan['name_ml'] ?? '').toString().toLowerCase();
      final subName = (clan['sub_name'] ?? clan['subName'] ?? '').toString().toLowerCase();
      final clanGroup = (clan['clanGroup'] ?? clan['group_name'] ?? '').toString();

      if (clean == nameEn || clean == nameMl || clean == subName) {
        return clanGroup.contains('പന്തി') || clanGroup.toUpperCase().contains('PANDI')
            ? 'പന്തി'
            : 'ബന്ധു';
      }

      // ഭാഗിക പൊരുത്തം (Partial Match)
      if (nameMl.isNotEmpty && (clean.contains(nameMl) || nameMl.contains(clean))) {
        return clanGroup.contains('പന്തി') || clanGroup.toUpperCase().contains('PANDI')
            ? 'പന്തി'
            : 'ബന്ധു';
      }
      if (nameEn.isNotEmpty && (clean.contains(nameEn) || nameEn.contains(clean))) {
        return clanGroup.contains('പന്തി') || clanGroup.toUpperCase().contains('PANDI')
            ? 'പന്തി'
            : 'ബന്ധു';
      }
    }

    // 2. കീവേഡ് അടിസ്ഥാനത്തിലുള്ള കണ്ടെത്തൽ
    if (clean.contains('panthi') || clean.contains('pandi') || clean.contains('പന്തി')) {
      return 'പന്തി';
    }
    if (clean.contains('bandhu') || clean.contains('ബന്ധു')) {
      return 'ബന്ധു';
    }

    return extractMoietyGroup(tharavaduName);
  }

  /// Checks if two tharavadus have an ancestral restriction (ആചാരപരമായ വിലക്ക്)
  bool checkIsRestricted(
    Clan? groomClan,
    Clan? brideClan, [
    List<dynamic>? groomProfileRestrictions,
    List<dynamic>? brideProfileRestrictions,
  ]) {
    if (groomClan == null || brideClan == null) return false;

    // 1. Check Groom Tharavadu's own restricted list
    if (_matchesRestrictedList(groomClan.restrictedTharavads, brideClan)) {
      debugPrint(
        '[KinshipService] Restriction matched: Bride clan ${brideClan.displayName} is in Groom clan ${groomClan.displayName} restricted list: ${groomClan.restrictedTharavads}',
      );
      return true;
    }

    // 2. Check Bride Tharavadu's own restricted list
    if (_matchesRestrictedList(brideClan.restrictedTharavads, groomClan)) {
      debugPrint(
        '[KinshipService] Restriction matched: Groom clan ${groomClan.displayName} is in Bride clan ${brideClan.displayName} restricted list: ${brideClan.restrictedTharavads}',
      );
      return true;
    }

    // 3. Check profile-level custom family restrictions
    if (groomProfileRestrictions != null &&
        _matchesRestrictedList(groomProfileRestrictions, brideClan)) {
      debugPrint(
        '[KinshipService] Profile restriction matched: Bride clan in groom profile restrictions',
      );
      return true;
    }
    if (brideProfileRestrictions != null &&
        _matchesRestrictedList(brideProfileRestrictions, groomClan)) {
      debugPrint(
        '[KinshipService] Profile restriction matched: Groom clan in bride profile restrictions',
      );
      return true;
    }

    return false;
  }

  bool _matchesRestrictedList(List<dynamic> restrictions, Clan target) {
    if (restrictions.isEmpty) return false;

    final int targetId = target.id;
    final int? targetNum = target.tharavaduNumber;
    final String targetNameMl = target.nameMl.trim().toLowerCase();
    final String targetNameEn = target.name.trim().toLowerCase();
    final String targetSub = target.subName.trim().toLowerCase();

    for (var item in restrictions) {
      if (item == null) continue;

      // 1. Integer ID match (strictly > 0)
      if (item is int) {
        if (item > 0) {
          if (targetId > 0 && item == targetId) return true;
          if (targetNum != null && targetNum > 0 && item == targetNum) return true;
        }
        continue;
      }

      // 2. Map item from Firestore / custom schema
      if (item is Map) {
        final mapId = item['id'] ?? item['tharavadu_number'] ?? item['tharavaduNumber'];
        if (mapId is int && mapId > 0) {
          if (targetId > 0 && mapId == targetId) return true;
          if (targetNum != null && targetNum > 0 && mapId == targetNum) return true;
        } else if (mapId != null) {
          final p = int.tryParse(mapId.toString().trim());
          if (p != null && p > 0) {
            if (targetId > 0 && p == targetId) return true;
            if (targetNum != null && targetNum > 0 && p == targetNum) return true;
          }
        }
        final mapName = (item['name'] ?? item['name_ml'] ?? item['tharavadu_name'])
            ?.toString()
            .trim()
            .toLowerCase();
        if (mapName != null && mapName.isNotEmpty && mapName.length >= 3) {
          if (targetNameMl.isNotEmpty && mapName == targetNameMl) return true;
          if (targetNameEn.isNotEmpty && mapName == targetNameEn) return true;
        }
        continue;
      }

      // 3. String item
      final s = item.toString().trim().toLowerCase();
      // Ignore placeholders, booleans, empty strings, null indicators
      if (s.isEmpty ||
          s == '0' ||
          s == 'null' ||
          s == 'none' ||
          s == 'nil' ||
          s == '-' ||
          s == 'false' ||
          s == 'true' ||
          s == '[]' ||
          s == '{}') {
        continue;
      }

      // Numeric string
      final parsed = int.tryParse(s);
      if (parsed != null) {
        if (parsed > 0) {
          if (targetId > 0 && parsed == targetId) return true;
          if (targetNum != null && targetNum > 0 && parsed == targetNum) return true;
        }
        continue;
      }

      // Exact name matches
      if (targetNameMl.isNotEmpty && s == targetNameMl) return true;
      if (targetNameEn.isNotEmpty && s == targetNameEn) return true;
      if (targetSub.isNotEmpty && s == targetSub) return true;

      // Substring match only for distinct clan names (length >= 4)
      if (s.length >= 4) {
        if (targetNameMl.isNotEmpty && (targetNameMl == s || targetNameMl.startsWith(s))) {
          return true;
        }
        if (targetNameEn.isNotEmpty && (targetNameEn == s || targetNameEn.startsWith(s))) {
          return true;
        }
      }
    }

    return false;
  }

  /// Main Kinship & Moiety Evaluation Function
  /// Evaluates Groom Tharavadu vs Bride Tharavadu according to exact Kurichiyar Customary Laws
  KinshipCompatibilityResult checkMoietyCompatibility(
    dynamic groomTharavadu,
    dynamic brideTharavadu,
  ) {
    Clan? groomClan;
    if (groomTharavadu is Clan) {
      groomClan = groomTharavadu;
    } else {
      groomClan = resolveTharavadu(groomTharavadu);
    }

    Clan? brideClan;
    if (brideTharavadu is Clan) {
      brideClan = brideTharavadu;
    } else {
      brideClan = resolveTharavadu(brideTharavadu);
    }

    // Profile-level restrictions if UserProfiles were passed
    List<dynamic>? groomRestrictions;
    List<dynamic>? brideRestrictions;
    if (groomTharavadu is UserProfile) {
      groomRestrictions = groomTharavadu.restrictedTharavads;
    }
    if (brideTharavadu is UserProfile) {
      brideRestrictions = brideTharavadu.restrictedTharavads;
    }

    final String groomName = groomClan != null
        ? groomClan.displayName
        : (groomTharavadu is UserProfile
            ? (groomTharavadu.motherTharavadu ?? groomTharavadu.tharavaduName)
            : groomTharavadu?.toString() ?? 'അജ്ഞാതം');

    final String brideName = brideClan != null
        ? brideClan.displayName
        : (brideTharavadu is UserProfile
            ? (brideTharavadu.motherTharavadu ?? brideTharavadu.tharavaduName)
            : brideTharavadu?.toString() ?? 'അജ്ഞാതം');

    final String groomMoiety = extractMoietyGroup(groomClan ?? groomTharavadu);
    final String brideMoiety = extractMoietyGroup(brideClan ?? brideTharavadu);

    final String gNorm = groomMoiety.toLowerCase().trim();
    final String bNorm = brideMoiety.toLowerCase().trim();

    final bool isGroomBandhu = gNorm.contains('ബന്ധു') || gNorm.contains('bandhu');
    final bool isBrideBandhu = bNorm.contains('ബന്ധു') || bNorm.contains('bandhu');
    final bool isGroomPanthi = gNorm.contains('പന്തി') || gNorm.contains('panthi') || gNorm.contains('pandi');
    final bool isBridePanthi = bNorm.contains('പന്തി') || bNorm.contains('panthi') || bNorm.contains('pandi');

    // Marriage is prohibited within the same moiety (Bandhu x Bandhu or Panthi x Panthi)
    final bool isSameMoiety = (isGroomBandhu && isBrideBandhu) ||
        (isGroomPanthi && isBridePanthi) ||
        (gNorm == bNorm && gNorm != 'unknown');

    final bool isRestricted = checkIsRestricted(
      groomClan,
      brideClan,
      groomRestrictions,
      brideRestrictions,
    );

    debugPrint('[KinshipService] ─── CHECK MOIETY COMPATIBILITY ───');
    debugPrint(
      '[KinshipService] Groom: $groomName | Moiety: $groomMoiety (Bandhu: $isGroomBandhu, Panthi: $isGroomPanthi, ID: ${groomClan?.id})',
    );
    debugPrint(
      '[KinshipService] Bride: $brideName | Moiety: $brideMoiety (Bandhu: $isBrideBandhu, Panthi: $isBridePanthi, ID: ${brideClan?.id})',
    );
    debugPrint(
      '[KinshipService] isSameMoiety: $isSameMoiety | isRestricted: $isRestricted -> isAllowed: ${!isSameMoiety && !isRestricted}',
    );

    // ─── RULE 1: SAME MOIETY PROHIBITION ───
    if (isSameMoiety) {
      return KinshipCompatibilityResult(
        isAllowed: false,
        badgeText: 'വിവാഹം ആചാരപ്രകാരം അനുവദനീയമല്ല (ഒരേ കൂട്ടം / വിലക്കുള്ള തറവാട്)',
        statusTitle: 'ആചാരപരമായ വിലക്ക് (സഹോദര തുല്യം)',
        badgeColor: const Color(0xFFB91C1C), // Red 700
        badgeBackgroundColor: const Color(0xFFFEF2F2), // Red 50
        badgeBorderColor: const Color(0xFFFECACA), // Red 200
        groomTharavaduName: groomName,
        groomClanGroup: groomMoiety,
        brideTharavaduName: brideName,
        brideClanGroup: brideMoiety,
        isSameMoiety: true,
        isRestricted: isRestricted,
        detailedReason:
            'വരനും വധുവും ഒരേ കൂട്ടത്തിൽ ($groomMoiety x $brideMoiety) പെട്ടവരായതിനാൽ കുറിച്ച്യർ ഗോത്രാചാരപ്രകാരം വിവാഹം കർശനമായി വിലക്കപ്പെട്ടിരിക്കുന്നു (സഹോദര തുല്യം).',
        ruleBreakdown: [
          'ഗോത്ര നിയമം: ഒരേ കൂട്ടങ്ങൾ തമ്മിൽ വിവാഹം പാടില്ല (ബന്ധു x ബന്ധു / പന്തി x പന്തി നിഷിദ്ധം) ✗',
          'വരന്റെ കൂട്ടം: $groomMoiety ($groomName)',
          'വധുവിന്റെ കൂട്ടം: $brideMoiety ($brideName)',
          if (isRestricted) 'ആചാരപരമായ തറവാട് വിലക്ക് നിലനിൽക്കുന്നു ✗',
        ],
      );
    }

    // ─── RULE 2: RESTRICTED THARAVADU CHECK ───
    if (isRestricted) {
      return KinshipCompatibilityResult(
        isAllowed: false,
        badgeText: 'വിവാഹം ആചാരപ്രകാരം അനുവദനീയമല്ല (ഒരേ കൂട്ടം / വിലക്കുള്ള തറവാട്)',
        statusTitle: 'ആചാരപരമായ വിലക്ക് (Restricted Lineage)',
        badgeColor: const Color(0xFFB91C1C), // Red 700
        badgeBackgroundColor: const Color(0xFFFEF2F2), // Red 50
        badgeBorderColor: const Color(0xFFFECACA), // Red 200
        groomTharavaduName: groomName,
        groomClanGroup: groomMoiety,
        brideTharavaduName: brideName,
        brideClanGroup: brideMoiety,
        isSameMoiety: false,
        isRestricted: true,
        detailedReason:
            'വരനും വധുവും വിരുദ്ധ കൂട്ടങ്ങളിൽ ($groomMoiety ↔ $brideMoiety) ഉൾപ്പെടുന്നുവെങ്കിലും, ഇവരുടെ തറവാടുകൾ തമ്മിൽ പരമ്പരാഗത ആചാരപരമായ വിലക്ക് (Restricted Lineage) നിലനിൽക്കുന്നതിനാൽ വിവാഹം അനുവദനീയമല്ല.',
        ruleBreakdown: [
          'ഗോത്ര നിയമം: വ്യത്യസ്ത കൂട്ടങ്ങൾ ($groomMoiety ↔ $brideMoiety) ✓',
          'ആചാര വിലക്ക്: വിലക്കപ്പെട്ട തറവാട് ലിസ്റ്റിൽ ഉൾപ്പെടുന്നു ✗',
          'വരന്റെ തറവാട്: $groomName ($groomMoiety)',
          'വധുവിന്റെ തറവാട്: $brideName ($brideMoiety)',
        ],
      );
    }

    // ─── RULE 3: FULL EXOGAMY MATCH (100% ALLOWED) ───
    return KinshipCompatibilityResult(
      isAllowed: true,
      badgeText: 'വിവാഹം അനുവദനീയം (ബന്ധു ↔ പന്തി പൊരുത്തമുണ്ട്)',
      statusTitle: 'വിവാഹം അനുവദനീയം (100% പൊരുത്തം)',
      badgeColor: const Color(0xFF15803D), // Green 700
      badgeBackgroundColor: const Color(0xFFF0FDF4), // Green 50
      badgeBorderColor: const Color(0xFFBBF7D0), // Green 200
      groomTharavaduName: groomName,
      groomClanGroup: groomMoiety,
      brideTharavaduName: brideName,
      brideClanGroup: brideMoiety,
      isSameMoiety: false,
      isRestricted: false,
      detailedReason:
          'വരൻ $groomMoiety കൂട്ടത്തിലും വധു $brideMoiety കൂട്ടത്തിലും ഉൾപ്പെടുന്നതിനാലും പരസ്പര തറവാട് വിലക്കുകൾ ഇല്ലാത്തതിനാലും കുറിച്ച്യർ ഗോത്രാചാരപ്രകാരം വിവാഹം പൂർണ്ണമായി അനുവദനീയമാണ്.',
      ruleBreakdown: [
        'ഗോത്ര നിയമം: വിരുദ്ധ കൂട്ടങ്ങൾ ($groomMoiety ↔ $brideMoiety) പൊരുത്തപ്പെടുന്നു ✓',
        'ആചാര വിലക്ക്: തറവാടുകൾ തമ്മിൽ വിലക്കുകൾ ഒന്നും തന്നെയില്ല ✓',
        'വരൻ: $groomName ($groomMoiety)',
        'വധു: $brideName ($brideMoiety)',
      ],
    );
  }

  /// തത്സമയ ഡൈനാമിക് ബന്ധുത്വ നിർണ്ണയം (Dynamic Kinship Resolution)
  static Map<String, dynamic> resolveDynamicKinship({
    required dynamic scannerUser,
    required dynamic targetUser,
  }) {
    return KinshipResolver.resolveDynamicKinship(
      scannerUser: scannerUser,
      targetUser: targetUser,
    );
  }

  /// തലമുറ ബന്ധുത്വ നിർണ്ണയം (Generational Kinship Address Resolver)
  static Map<String, String> resolveKinship({
    required dynamic user,
    required dynamic target,
  }) {
    return KinshipResolver.resolveKinship(user: user, target: target);
  }

  /// സമഗ്ര വിവാഹ പൊരുത്ത നിർണ്ണയം (Static Evaluation Alias)
  static KinshipEvaluationResult evaluateMarriageCompatibility({
    required dynamic user,
    required dynamic target,
  }) {
    return KinshipResolver.evaluateMarriageCompatibility(user: user, target: target);
  }

  /// 🔍 രണ്ട് വ്യക്തികൾ തമ്മിലുള്ള ആചാരപരമായ പൊരുത്തം പരിശോധിക്കുന്നു (Evaluate Compatibility)
  KinshipEvaluationResult checkCompatibility(PersonModel personA, PersonModel personB) {
    final nameA = personA.name.isNotEmpty ? personA.name : 'ആദ്യ വ്യക്തി';
    final nameB = personB.name.isNotEmpty ? personB.name : 'രണ്ടാമത്തെ വ്യക്തി';

    final tharavaduA = personA.primaryTharavadu;
    final tharavaduB = personB.primaryTharavadu;

    final moietyA = (personA.moiety != null && personA.moiety!.isNotEmpty)
        ? personA.moiety!
        : getMoiety(tharavaduA);

    final moietyB = (personB.moiety != null && personB.moiety!.isNotEmpty)
        ? personB.moiety!
        : getMoiety(tharavaduB);

    final fatherA = personA.fatherTharavadu ?? '';
    final fatherB = personB.fatherTharavadu ?? '';

    // 1. ഒരേ ലിംഗ പരിശോധന
    final bool sameGender = personA.gender.isNotEmpty &&
        personB.gender.isNotEmpty &&
        personA.gender.toLowerCase() == personB.gender.toLowerCase();

    // 2. മാതൃദായ രക്തബന്ധ പരിശോധന (Matrilineal Exogamy)
    final bool sameMotherTharavadu = tharavaduA.isNotEmpty &&
        tharavaduB.isNotEmpty &&
        (tharavaduA.trim().toLowerCase() == tharavaduB.trim().toLowerCase() ||
            (personA.motherTharavadu.isNotEmpty &&
                personB.motherTharavadu.isNotEmpty &&
                personA.motherTharavadu.trim().toLowerCase() ==
                    personB.motherTharavadu.trim().toLowerCase()));

    // 3. ദ്വിവിഭാഗ ബാഹ്യവിവാഹ പരിശോധന (Dual-Moiety Exogamy)
    final bool sameMoiety = (moietyA.isNotEmpty && moietyB.isNotEmpty) &&
        (moietyA.trim().toLowerCase() == moietyB.trim().toLowerCase());

    final bool crossMoietyMatch = !sameMoiety &&
        ((moietyA == 'പന്തി' && moietyB == 'ബന്ധു') ||
            (moietyA == 'ബന്ധു' && moietyB == 'പന്തി'));

    // ചെക്ക്‌ലിസ്റ്റ് വിവരങ്ങൾ തയ്യാറാക്കുന്നു
    final List<KinshipRuleItem> checklist = [
      KinshipRuleItem(
        title: 'ലിംഗ പൊരുത്തം (Gender Compatibility)',
        description: 'വരനും വധുവും വ്യത്യസ്ത ലിംഗത്തിൽ പെട്ടവരായിരിക്കണം.',
        isPassed: !sameGender,
        statusText: !sameGender ? 'ശരിയാണ് (Valid)' : 'ഒരേ ലിംഗം (Invalid)',
      ),
      KinshipRuleItem(
        title: 'മാതൃദായ രക്തബന്ധം (Matrilineal Lineage)',
        description:
            'കുറിച്ച്യർ ആചാരപ്രകാരം ഒരേ മാതൃ തറവാട്ടിലുള്ളവർ (സഹോദര തറവാട്) തമ്മിൽ വിവാഹം നിഷിദ്ധമാണ്.',
        isPassed: !sameMotherTharavadu,
        statusText: !sameMotherTharavadu
            ? 'വ്യത്യസ്ത തറവാട് (അനുവദനീയം)'
            : 'ഒരേ മാതൃ തറവാട് (കർശന വിലക്ക്)',
      ),
      KinshipRuleItem(
        title: 'ദ്വിവിഭാഗ ബാഹ്യവിവാഹം (Dual-Moiety Exogamy)',
        description:
            'പന്തി വിഭാഗത്തിൽപ്പെട്ടവർ ബന്ധു വിഭാഗത്തിൽപ്പെട്ടവരെയും, ബന്ധു വിഭാഗത്തിലുള്ളവർ പന്തി വിഭാഗത്തിലുള്ളവരെയുമാണ് വിവാഹം കഴിക്കേണ്ടത്.',
        isPassed: crossMoietyMatch,
        statusText: crossMoietyMatch
            ? 'പന്തി x ബന്ധു പൊരുത്തം (ഉത്തമം)'
            : 'ഒരേ വംശ ശാഖ ($moietyA x $moietyB വിലക്ക്)',
      ),
    ];

    // പിതൃ തറവാട് രേഖപ്പെടുത്തിയിട്ടുണ്ടെങ്കിൽ അതുകൂടി പരിശോധിക്കുന്നു
    if (fatherA.isNotEmpty && fatherB.isNotEmpty) {
      final bool sameFatherTharavadu =
          fatherA.trim().toLowerCase() == fatherB.trim().toLowerCase();
      checklist.add(
        KinshipRuleItem(
          title: 'പിതൃ തറവാട് പൊരുത്തം (Patrilineal Lineage)',
          description: 'പിതൃ തറവാടുകളിലെ ആചാരപരമായ പൊരുത്തം.',
          isPassed: !sameFatherTharavadu,
          statusText: !sameFatherTharavadu
              ? 'പൊരുത്തമുണ്ട്'
              : 'ഒരേ പിതൃ തറവാട് (പരിശോധന ശുപാർശ ചെയ്യുന്നു)',
        ),
      );
    }

    // മൊത്തത്തിലുള്ള സാധുത
    final bool isAllowed = !sameGender && !sameMotherTharavadu && crossMoietyMatch;

    // മുറപ്പെണ്ണ് / മുറച്ചെറുക്കൻ പൊരുത്തം (Cross-Cousin Match: അമ്മാവന്റെ / അമ്മായിയുടെ മകൾ/മകൻ)
    final bool isCrossCousin = (personA.motherTharavadu.isNotEmpty &&
            personB.fatherTharavadu != null &&
            personB.fatherTharavadu!.isNotEmpty &&
            personA.motherTharavadu.trim().toLowerCase() ==
                personB.fatherTharavadu!.trim().toLowerCase()) ||
        (personA.fatherTharavadu != null &&
            personA.fatherTharavadu!.isNotEmpty &&
            personB.motherTharavadu.isNotEmpty &&
            personA.fatherTharavadu!.trim().toLowerCase() ==
                personB.motherTharavadu.trim().toLowerCase());

    // ബന്ധുത്വ സ്ഥാനം കണ്ടെത്തുന്നു
    final String relationshipTitle = resolveKinshipTitle(
      personA: personA,
      personB: personB,
      sameMotherTharavadu: sameMotherTharavadu,
      sameMoiety: sameMoiety,
      isCompatible: isAllowed,
      isCrossCousin: isCrossCousin,
    );

    // ബാഡ്ജും കളറുകളും
    final String verdictTitle;
    final String statusBadgeText;
    final Color badgeColor;
    final Color badgeBg;
    final Color badgeBorder;
    final String detailedReason;
    final double matchScore;

    if (sameGender) {
      verdictTitle = 'വിവാഹ പൊരുത്തമില്ല (Gender Mismatch)';
      statusBadgeText = 'ഒരേ ലിംഗം - പൊരുത്തമില്ല';
      badgeColor = const Color(0xFFC62828);
      badgeBg = const Color(0xFFFFEBEE);
      badgeBorder = const Color(0xFFEF9A9A);
      detailedReason = 'വരനും വധുവും വ്യത്യസ്ത ലിംഗത്തിൽ പെട്ടവരായിരിക്കണം.';
      matchScore = 0.0;
    } else if (sameMotherTharavadu) {
      verdictTitle = 'വിവാഹ പൊരുത്തമില്ല (രക്തബന്ധ വിലക്ക്)';
      statusBadgeText = 'സഹോദര തറവാട് - ആചാരപരമായ വിലക്ക്';
      badgeColor = const Color(0xFFB71C1C);
      badgeBg = const Color(0xFFFFEBEE);
      badgeBorder = const Color(0xFFE57373);
      detailedReason =
          'കുറിച്ച്യ സമുദായത്തിലെ മാതൃദായ പാരമ്പര്യപ്രകാരം (Matrilineal System) കുട്ടികൾ അമ്മയുടെ തറവാടാണ് സ്വന്തമാക്കുന്നത്. '
          '$nameA ക്കും $nameB ക്കും ഒരേ മാതൃ തറവാടാണ് ($tharavaduA). അതിനാൽ ഇവർ പരസ്പരം രക്തബന്ധമുള്ള സഹോദരീ-സഹോദരന്മാരായി കണക്കാക്കപ്പെടുന്നു. '
          'ഇവർ തമ്മിലുള്ള വിവാഹം കുറിച്ച്യ ആചാരപ്രകാരം കർശനമായി നിഷിദ്ധമാണ്.';
      matchScore = 0.0;
    } else if (sameMoiety) {
      verdictTitle = 'വിവാഹ പൊരുത്തമില്ല (ഒരേ വംശ ശാഖ)';
      statusBadgeText = 'നിഷിദ്ധം ($moietyA x $moietyB വിലക്ക്)';
      badgeColor = const Color(0xFFC62828);
      badgeBg = const Color(0xFFFFF3E0);
      badgeBorder = const Color(0xFFFFCC80);
      detailedReason =
          'കുറിച്ച്യ സമുദായം "പന്തി", "ബന്ധു" എന്നീ രണ്ട് ഉപവംശങ്ങളായി തിരിഞ്ഞിരിക്കുന്നു. '
          'കുറിച്ച്യ ആചാരപ്രകാരം പന്തി വിഭാഗത്തിൽപ്പെട്ടവർ ബന്ധു വിഭാഗത്തിൽപ്പെട്ടവരെയും, ബന്ധു വിഭാഗത്തിൽപ്പെട്ടവർ പന്തി വിഭാഗത്തിൽപ്പെട്ടവരെയുമാണ് വിവാഹം കഴിക്കേണ്ടത് (Dual-Moiety Exogamy). '
          'ഇവിടെ ഇരുവരും ഒരേ $moietyA ശാഖയിൽ പെട്ടവരായതിനാൽ വിവാഹം അനുവദനീയമല്ല.';
      matchScore = 20.0;
    } else {
      verdictTitle = 'ഉത്തമ വിവാഹ പൊരുത്തം (Match Allowed)';
      statusBadgeText = 'പൊരുത്തം ഉണ്ട് ($moietyA x $moietyB)';
      badgeColor = const Color(0xFF1B5E20);
      badgeBg = const Color(0xFFE8F5E9);
      badgeBorder = const Color(0xFF81C784);
      detailedReason =
          'കുറിച്ച്യ സമുദായ ആചാരപ്രകാരം ഏറ്റവും ഉത്തമമായ വിവാഹബന്ധമാണിത്! '
          '$nameA ($tharavaduA - $moietyA) ശാഖയിലും, $nameB ($tharavaduB - $moietyB) ശാഖയിലുമാണ് പെടുന്നത്. '
          'മാതൃ തറവാടുകൾ വ്യത്യസ്തവും വംശ ശാഖകൾ പരസ്പര പൂരകവുമായതിനാൽ (Cross-Moiety Match: പന്തി x ബന്ധു) ഈ വിവാഹം ആചാരപരമായി പൂർണ്ണമായും അനുവദനീയമാണ്.';
      matchScore = 100.0;
    }

    // പരമ്പരാഗത തലമുറ അഭിസംബോധനാ നാമങ്ങൾ
    final generationalInfo = KinshipResolver.resolveKinship(
      user: personA,
      target: personB,
    );

    return KinshipEvaluationResult(
      isAllowed: isAllowed,
      verdictTitle: verdictTitle,
      statusBadgeText: statusBadgeText,
      badgeColor: badgeColor,
      badgeBackgroundColor: badgeBg,
      badgeBorderColor: badgeBorder,
      relationshipTitle: relationshipTitle,
      personAName: nameA,
      personATharavadu: tharavaduA,
      personAMoiety: moietyA,
      personBName: nameB,
      personBTharavadu: tharavaduB,
      personBMoiety: moietyB,
      personAFatherTharavadu: fatherA.isNotEmpty ? fatherA : null,
      personBFatherTharavadu: fatherB.isNotEmpty ? fatherB : null,
      isCrossCousinMatch: isCrossCousin,
      callTargetAs: generationalInfo['callTargetAs'],
      targetCallsUserAs: generationalInfo['targetCallsUserAs'],
      relationshipNote: generationalInfo['relationshipNote'],
      isSameMoiety: sameMoiety,
      isSameMotherTharavadu: sameMotherTharavadu,
      detailedReason: detailedReason,
      ruleChecklist: checklist,
      matchPercentage: matchScore,
    );
  }

  /// 👥 പരമ്പരാഗത ബന്ധുത്വ സ്ഥാനം നിർണ്ണയിക്കുന്നു (Relationship Title Resolver)
  String resolveKinshipTitle({
    required PersonModel personA,
    required PersonModel personB,
    required bool sameMotherTharavadu,
    required bool sameMoiety,
    required bool isCompatible,
    bool isCrossCousin = false,
  }) {
    if (sameMotherTharavadu) {
      if (personA.isMale && personB.isFemale) return 'പെങ്ങൾ (സഹോദരി)';
      if (personA.isFemale && personB.isMale) return 'സഹോദരൻ (ആങ്ങള)';
      if (personA.isMale && personB.isMale) return 'സഹോദരൻ';
      return 'സഹോദരി';
    }

    if (isCompatible) {
      if (personA.isMale && personB.isFemale) {
        return isCrossCousin
            ? 'മുറപ്പെണ്ണ് (Cross-Cousin / ഉത്തമ പൊരുത്തം)'
            : 'മുറപ്പെണ്ണ് (Eligible Bride / നാത്തൂൻ)';
      } else if (personA.isFemale && personB.isMale) {
        return isCrossCousin
            ? 'മുറച്ചെറുക്കൻ (Cross-Cousin / ഉത്തമ പൊരുത്തം)'
            : 'മുറച്ചെറുക്കൻ (Eligible Groom / അളിയൻ)';
      }
      return 'അളിയൻ / നാത്തൂൻ ബന്ധം';
    }

    if (sameMoiety) {
      if (personB.isFemale) return 'സഹോദരി തുല്യ (ഒരേ ശാഖ)';
      return 'സഹോദര തുല്യൻ (ഒരേ ശാഖ)';
    }

    return 'സമുദായ അംഗം';
  }

  /// 🔄 രണ്ട് തറവാട് പേരുകൾ മാത്രം നൽകി പൊരുത്തം നോക്കാനുള്ള എളുപ്പവഴി
  KinshipEvaluationResult checkByTharavaduNames({
    required String tharavaduA,
    required String tharavaduB,
    String genderA = 'male',
    String genderB = 'female',
    String nameA = 'വരൻ',
    String nameB = 'വധു',
  }) {
    final personA = PersonModel(
      id: 'a',
      name: nameA,
      gender: genderA,
      motherTharavadu: tharavaduA,
    );
    final personB = PersonModel(
      id: 'b',
      name: nameB,
      gender: genderB,
      motherTharavadu: tharavaduB,
    );
    return checkCompatibility(personA, personB);
  }

  /// തറവാടിന് അനുയോജ്യമായ എതിർ വംശ ശാഖയിലെ തറവാടുകളുടെ ലിസ്റ്റ് നൽകുന്നു
  List<Map<String, dynamic>> getCompatibleTharavadus(String myTharavadu) {
    final myMoiety = getMoiety(myTharavadu);
    final targetMoiety = (myMoiety == 'പന്തി') ? 'ബന്ധു' : 'പന്തി';

    return TharavaduData.tharavadList.where((clan) {
      final group = (clan['clanGroup'] ?? clan['group_name'] ?? '').toString();
      final isTarget = group.contains(targetMoiety) ||
          (targetMoiety == 'പന്തി' && clan['type'] == 'PANDI') ||
          (targetMoiety == 'ബന്ധു' && clan['type'] == 'BANDHU');
      return isTarget;
    }).toList();
  }
}

/// Top-level convenience function for checking moiety compatibility directly
KinshipCompatibilityResult checkMoietyCompatibility(
  dynamic groomTharavadu,
  dynamic brideTharavadu,
) {
  return KinshipService.instance.checkMoietyCompatibility(
    groomTharavadu,
    brideTharavadu,
  );
}
