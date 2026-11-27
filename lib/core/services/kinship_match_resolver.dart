import 'package:flutter/material.dart';

/// തലമുറകളുടെ ക്രമം (Generational Framework)
enum KinshipGeneration {
  gen1Self, 
  gen2Parents, 
  gen3Grandparents, 
  gen4GreatGrandparents,
}

/// നേരിട്ടുള്ള കുടുംബബന്ധമോ വിവാഹബന്ധമോ തിരിച്ചറിയാനുള്ള തരം
enum DirectRelationType {
  none, 
  father, 
  mother, 
  fatherSibling, 
  motherSibling, 
  paternalGrandparent, 
  maternalGrandparent, 
  greatGrandparent, 
  spouseParent, 
  brothersWife, 
  husbandsSister, 
  husbandsBrother,
}

class KinshipResult {
  final bool isCrossCousinMatch;
  final bool isExogamyValid;
  final String relationshipMalayalam;
  final String? subTitleMalayalam;
  final String? paternalSideTitle;
  final String? maternalSideTitle;
  final bool hasDualComplication;
  final String description;
  final Color badgeColor;

  KinshipResult({
    required this.isCrossCousinMatch,
    required this.isExogamyValid,
    required this.relationshipMalayalam,
    this.subTitleMalayalam,
    this.paternalSideTitle,
    this.maternalSideTitle,
    this.hasDualComplication = false,
    required this.description,
    required this.badgeColor,
  });
}

/// Kurichiyar Community Kinship Resolver Engine (Complete Version)
class KinshipMatchResolver {
  static KinshipResult resolveKinship({
    required String userGender,
    required String targetGender,
    required String userMaternalClan,
    required String targetMaternalClan,
    required String userPaternalClan,
    required String targetPaternalClan,
    required bool isCommunityMember,
    required bool isExtendedBloodRelation, // അച്ചച്ചൻ/അമ്മമ്മ വഴി നീളുന്ന രക്തബന്ധം
    int? userAge,
    int? targetAge,
    String? targetName, 
    KinshipGeneration generation = KinshipGeneration.gen1Self,
    DirectRelationType relationType = DirectRelationType.none,
    int? userFatherAge,
    int? userMotherAge,
    int? targetSpouseAge,
  }) {
    final bool isUserFemale = userGender.trim().toLowerCase() == 'female';
    final bool isTargetFemale = targetGender.trim().toLowerCase() == 'female';
    final String uMat = userMaternalClan.trim().toLowerCase();
    final String tMat = targetMaternalClan.trim().toLowerCase();
    final String uPat = userPaternalClan.trim().toLowerCase();
    final String tPat = targetPaternalClan.trim().toLowerCase();
    final bool isTargetOlder = (userAge != null && targetAge != null) ? targetAge > userAge : false;

    // 1. സമുദായത്തിന് പുറത്തുള്ളവർ
    if (!isCommunityMember) {
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: false,
        relationshipMalayalam: 'സമുദായംഗമല്ല',
        description: 'കുറിച്ച്യർ സമുദായത്തിന് പുറത്തുള്ള വ്യക്തി',
        badgeColor: Colors.grey,
      );
    }

    // 2. കെട്ടിയ ആളുടെ അച്ഛനും അമ്മയും (Spouse Parents)
    if (relationType == DirectRelationType.spouseParent) {
      final String traditionalTitle = isTargetFemale ? 'അമ്മായി' : 'മാമൻ';
      final String maritalTitle = isTargetFemale ? 'അമ്മ' : 'അച്ഛൻ';

      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: '$traditionalTitle ($maritalTitle)',
        subTitleMalayalam: maritalTitle,
        paternalSideTitle: traditionalTitle,
        maternalSideTitle: maritalTitle,
        hasDualComplication: true,
        description: 'കുടുംബപരമായി $traditionalTitle, വിവാഹബന്ധത്തിൽ $maritalTitle.',
        badgeColor: Colors.purple.shade700,
      );
    }

    // 3. വിവാഹബന്ധത്തിലൂടെ വരുന്നവ (ഏടത്തി, നാത്തൂൻ, പാപ്പൻ)
    if (relationType == DirectRelationType.brothersWife) {
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: 'ഏടത്തി',
        description: 'ചേട്ടന്റെ ഭാര്യ (ഏടത്തി).',
        badgeColor: Colors.indigo.shade700,
      );
    }

    if (relationType == DirectRelationType.husbandsSister) {
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: 'നാത്തൂൻ',
        description: 'ഭർത്താവിന്റെ പെങ്ങൾ (നാത്തൂൻ).',
        badgeColor: Colors.indigo.shade700,
      );
    }

    if (relationType == DirectRelationType.husbandsBrother) {
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: 'പാപ്പൻ',
        description: 'ഭർത്താവിന്റെ സഹോദരൻ.',
        badgeColor: Colors.indigo.shade700,
      );
    }

    // 4. നാലാം തലമുറ (Gen 4)
    if (generation == KinshipGeneration.gen4GreatGrandparents ||
        relationType == DirectRelationType.greatGrandparent) {
      final title = isTargetFemale ? 'മുത്തശ്ശി' : 'മുത്തച്ചൻ';
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: title,
        description: 'നാലാം തലമുറ ($title).',
        badgeColor: Colors.brown.shade700,
      );
    }

    // 5. മൂന്നാം തലമുറ (Gen 3)
    if (generation == KinshipGeneration.gen3Grandparents ||
        relationType == DirectRelationType.paternalGrandparent ||
        relationType == DirectRelationType.maternalGrandparent) {
      final bool isMaternalSide =
          relationType == DirectRelationType.maternalGrandparent ||
          (uMat.isNotEmpty && uMat == tMat);
      final String title = isMaternalSide
          ? (isTargetFemale ? 'അമ്മമ്മ' : 'അമ്മച്ചൻ')
          : (isTargetFemale ? 'അച്ചമ്മ' : 'അച്ചച്ചൻ');

      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: title,
        description: 'മൂന്നാം തലമുറ ($title).',
        badgeColor: Colors.deepPurple.shade700,
      );
    }

    // 6. രണ്ടാം തലമുറ (Gen 2)
    if (generation == KinshipGeneration.gen2Parents ||
        relationType == DirectRelationType.father ||
        relationType == DirectRelationType.mother ||
        relationType == DirectRelationType.fatherSibling ||
        relationType == DirectRelationType.motherSibling) {
      if (relationType == DirectRelationType.father) {
        return KinshipResult(
          isCrossCousinMatch: false,
          isExogamyValid: true,
          relationshipMalayalam: 'അച്ഛൻ',
          description: 'രണ്ടാം തലമുറ - അച്ഛൻ.',
          badgeColor: Colors.blueGrey.shade800,
        );
      }
      if (relationType == DirectRelationType.mother) {
        return KinshipResult(
          isCrossCousinMatch: false,
          isExogamyValid: true,
          relationshipMalayalam: 'അമ്മ',
          description: 'രണ്ടാം തലമുറ - അമ്മ.',
          badgeColor: Colors.blueGrey.shade800,
        );
      }

      if (relationType == DirectRelationType.fatherSibling) {
        if (isTargetFemale) {
          return KinshipResult(
            isCrossCousinMatch: false,
            isExogamyValid: true,
            relationshipMalayalam: 'അമ്മായി',
            description: 'അച്ഛന്റെ സഹോദരി.',
            badgeColor: Colors.teal.shade700,
          );
        } else {
          final bool isOlder = (targetAge != null && userFatherAge != null)
              ? targetAge > userFatherAge
              : true;
          final String title = isOlder ? 'മൂത്തച്ഛൻ' : 'പാപ്പൻ';
          return KinshipResult(
            isCrossCousinMatch: false,
            isExogamyValid: true,
            relationshipMalayalam: title,
            description: 'അച്ഛന്റെ സഹോദരൻ.',
            badgeColor: Colors.teal.shade700,
          );
        }
      }

      if (relationType == DirectRelationType.motherSibling) {
        if (!isTargetFemale) {
          return KinshipResult(
            isCrossCousinMatch: false,
            isExogamyValid: true,
            relationshipMalayalam: 'മാമൻ',
            description: 'അമ്മയുടെ സഹോദരൻ.',
            badgeColor: Colors.teal.shade700,
          );
        } else {
          final bool isOlder = (targetAge != null && userMotherAge != null)
              ? targetAge > userMotherAge
              : true;
          final String title = isOlder ? 'വല്യമ്മ' : 'കുഞ്ഞമ്മ';
          return KinshipResult(
            isCrossCousinMatch: false,
            isExogamyValid: true,
            relationshipMalayalam: title,
            description: 'അമ്മയുടെ സഹോദരി.',
            badgeColor: Colors.teal.shade700,
          );
        }
      }

      final String gen2Title = isTargetFemale ? 'അമ്മായി' : 'മാമൻ';
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: gen2Title,
        description: 'രണ്ടാം തലമുറയിലെ $gen2Title.',
        badgeColor: Colors.teal.shade700,
      );
    }

    // 7. ഒന്നാം തലമുറ (Gen 1 - Self): സ്വന്തം സഹോദരങ്ങൾ
    final bool isSameMaternalClan = uMat.isNotEmpty && tMat.isNotEmpty && uMat == tMat;
    final bool isSamePaternalClan = uPat.isNotEmpty && tPat.isNotEmpty && uPat == tPat;

    if (isSameMaternalClan || isSamePaternalClan) {
      final String siblingTitle = isTargetFemale
          ? 'പെങ്ങൾ'
          : (isTargetOlder ? 'ചേട്ടൻ' : 'അനിയൻ');

      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: false,
        relationshipMalayalam: siblingTitle,
        description: 'സഹോദര സ്ഥാനം ($siblingTitle).',
        badgeColor: Colors.blue.shade700,
      );
    }

    // 8. രക്തബന്ധമുള്ളവരും ബന്ധു തറവാട്ടുകാരും (Cross-Cousin / Blood Relation Match)
    final bool isDirectCrossCousin = (uMat.isNotEmpty && uMat == tPat) || (uPat.isNotEmpty && tPat == uMat);

    if (isDirectCrossCousin || isExtendedBloodRelation) {
      // എ) ആൺകുട്ടി പ്രൊഫൈൽ നോക്കുമ്പോൾ
      if (!isUserFemale) {
        if (isTargetFemale) {
          // മായയെപ്പോലെയുള്ള പെൺകുട്ടികളെ നോക്കുമ്പോൾ: മൂത്തതാണെങ്കിൽ 'ഏടത്തി', ഇളയതാണെങ്കിൽ പേര്
          final String youngerLabel = (targetName != null && targetName.trim().isNotEmpty)
              ? targetName.trim()
              : 'പേര് വിളിക്കാം';
          final String term = isTargetOlder ? 'ഏടത്തി' : youngerLabel;

          return KinshipResult(
            isCrossCousinMatch: true, // വിവാഹത്തിന് യോഗ്യമാണ്
            isExogamyValid: true,
            relationshipMalayalam: term,
            description: 'രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി ($term).',
            badgeColor: Colors.green.shade700,
          );
        } else {
          // ആൺകുട്ടിയെ നോക്കുമ്പോൾ അളിയൻ
          return KinshipResult(
            isCrossCousinMatch: false,
            isExogamyValid: true,
            relationshipMalayalam: 'അളിയൻ',
            description: 'രക്തബന്ധത്തിലുള്ള അളിയൻ.',
            badgeColor: Colors.teal.shade700,
          );
        }
      }
      // ബി) പെൺകുട്ടി പ്രൊഫൈൽ നോക്കുമ്പോൾ
      else {
        if (!isTargetFemale) {
          // ആൺകുട്ടിയെ നോക്കുമ്പോൾ ചേട്ടൻ (മുറച്ചെറുക്കൻ)
          return KinshipResult(
            isCrossCousinMatch: true, // വിവാഹത്തിന് യോഗ്യമാണ്
            isExogamyValid: true,
            relationshipMalayalam: 'ചേട്ടൻ (മുറച്ചെറുക്കൻ)',
            subTitleMalayalam: 'മുറച്ചെറുക്കൻ',
            description: 'രക്തബന്ധത്തിലുള്ള മുറച്ചെറുക്കൻ.',
            badgeColor: Colors.green.shade700,
          );
        } else {
          // പെൺകുട്ടി പെൺകുട്ടിയെ നോക്കുമ്പോൾ: മൂത്തതാണെങ്കിൽ 'ഏടത്തി', ഇളയതാണെങ്കിൽ പേര്
          final String youngerLabel = (targetName != null && targetName.trim().isNotEmpty)
              ? targetName.trim()
              : 'പേര് വിളിക്കാം';
          final String term = isTargetOlder ? 'ഏടത്തി' : youngerLabel;

          return KinshipResult(
            isCrossCousinMatch: false, 
            isExogamyValid: true,
            relationshipMalayalam: term,
            description: 'രക്തബന്ധത്തിലുള്ള പെൺകുട്ടി ($term).',
            badgeColor: Colors.teal.shade700,
          );
        }
      }
    }

    // 9. മറ്റ് രക്തബന്ധമില്ലാത്ത ബന്ധു തറവാടുകൾ (Non-Blood General Bandhu Clans)
    if (!isUserFemale) {
      final String youngerLabel = (targetName != null && targetName.trim().isNotEmpty)
          ? targetName.trim()
          : 'പേര് വിളിക്കാം';
      final String term = isTargetFemale ? (isTargetOlder ? 'ഏടത്തി' : youngerLabel) : 'അളിയൻ';
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: term,
        description: 'ബന്ധു തറവാട്ട് അംഗം.',
        badgeColor: Colors.teal.shade700,
      );
    } else {
      final String youngerLabel = (targetName != null && targetName.trim().isNotEmpty)
          ? targetName.trim()
          : 'പേര് വിളിക്കാം';
      final String term = isTargetFemale
          ? (isTargetOlder ? 'ഏടത്തി' : youngerLabel)
          : (isTargetOlder ? 'ചേട്ടൻ' : youngerLabel);
      return KinshipResult(
        isCrossCousinMatch: false,
        isExogamyValid: true,
        relationshipMalayalam: term,
        description: 'ബന്ധു തറവാട്ട് അംഗം.',
        badgeColor: Colors.teal.shade700,
      );
    }
  }
}
