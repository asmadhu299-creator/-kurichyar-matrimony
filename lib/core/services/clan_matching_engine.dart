import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import 'global_features_service.dart';

/// Dual-Parent Lineage Composite Types
enum LineageGroupType {
  /// Standard cross lineage: Father Bandhu + Mother Panthi, or Father Panthi + Mother Bandhu
  standardCross,

  /// Father Panthi + Mother Bandhu
  panthiBandhu,

  /// Father Bandhu + Mother Panthi
  bandhuPanthi,

  /// Dual-Same Lineage: Father Panthi + Mother Panthi
  dualPanthi,

  /// Dual-Same Lineage: Father Bandhu + Mother Bandhu
  dualBandhu,

  /// Incomplete or unknown parent data (treated as standard matrilineal)
  unknown,
}

/// Matching Pool Categories for presentation & filtering
enum MatchingPoolCategory {
  /// Primary standard matches (Traditional Cross-Lineage)
  primaryStandard,

  /// Recalculation pool for Dual-Same lineage (both parents Panthi or both Bandhu)
  dualSameRecalculation,
}

/// Kinship Pool Categories (Two Isolated Universes)
enum KinshipPoolType {
  /// Category A: Parents strictly follow traditional opposite-moiety marriage (Bandhu ↔ Panthi).
  /// Can ONLY view, match, and marry candidates who are strictly PURE_YES_MATCH and belong to the opposite clan. Zero exceptions.
  pureYesMatch,

  /// Category B: Parents belong to the same moiety (Bandhu+Bandhu OR Panthi+Panthi) OR isOutOfCaste == true.
  /// FULL FREEDOM within their pool without clan/moiety restrictions.
  noMatchPool,
}

/// Centralized Moiety & Clan Matching Engine for Kurichiyar Matrimony
/// Enforces Kurichiyar Exogamy Rules (പന്തി 1 / Moiety A ↔ പന്തി 2 / Moiety B)
/// and Dual-Parent Lineage Recalculation Pools. Production ready.
class ClanMatchingEngine {
  ClanMatchingEngine._();
  static final ClanMatchingEngine instance = ClanMatchingEngine._();

  /// Categorizes profile into Category A ('PURE_YES_MATCH') or Category B ('NO_MATCH_POOL')
  KinshipPoolType getKinshipPool(UserProfile? profile) {
    if (profile == null) return KinshipPoolType.pureYesMatch;
    if (profile.isOutOfCaste) return KinshipPoolType.noMatchPool;

    final f = getFatherMoiety(profile);
    final m = getMotherMoiety(profile);

    // If both parents belong to the same moiety (Panthi+Panthi or Bandhu+Bandhu)
    if ((f == 'PANDI' && m == 'PANDI') || (f == 'BANDHU' && m == 'BANDHU')) {
      return KinshipPoolType.noMatchPool;
    }

    return KinshipPoolType.pureYesMatch;
  }

  /// Resolve Moiety ('PANDI' or 'BANDHU') for a clan ID, Clan object, or type string
  String getMoietyForClan(dynamic input) {
    if (input == null) return 'UNKNOWN';

    int? clanId;
    String? typeStr;
    String? nameStr;

    if (input is Clan) {
      if (input.isBandhu) return 'BANDHU';
      if (input.isPanthi) return 'PANDI';
      clanId = input.id;
      typeStr = input.type;
      nameStr = input.name;
    } else if (input is int) {
      clanId = input;
      final found = getClanById(input);
      if (found != null) {
        return found.isBandhu ? 'BANDHU' : 'PANDI';
      }
    } else if (input is String) {
      final parsed = int.tryParse(input);
      if (parsed != null) {
        return getMoietyForClan(parsed);
      }
      typeStr = input;
      final found = getClanByName(input);
      if (found != null) {
        return found.isBandhu ? 'BANDHU' : 'PANDI';
      }
    }

    // 1. Dynamic Check via TharavaduService / allClans
    if (clanId != null && clanId > 0) {
      final clanObj = getClanById(clanId);
      if (clanObj != null) {
        return clanObj.isBandhu ? 'BANDHU' : 'PANDI';
      }
      // Canonical Kurichiyar Lineage: IDs 1-27 are Panthi, 28-57 are Bandhu
      if (clanId >= 28 && clanId <= 57) return 'BANDHU';
      if (clanId >= 1 && clanId <= 27) return 'PANDI';
    }

    // 2. Type String Normalization Check
    final normType = (typeStr ?? '').toLowerCase().trim();
    final normName = (nameStr ?? '').toLowerCase().trim();

    if (normType.contains('bandhu') ||
        normType.contains('ബന്ധു') ||
        normName.contains('bandhu') ||
        normName.contains('ബന്ധു')) {
      return 'BANDHU';
    }
    if (normType.contains('pandi') ||
        normType.contains('panthi') ||
        normType.contains('പന്തി') ||
        normName.contains('pandi') ||
        normName.contains('panthi') ||
        normName.contains('പന്തി')) {
      return 'PANDI';
    }

    // 3. Fallback by Clan ID ranges
    if (clanId != null && clanId > 0) {
      if (clanId >= 28 && clanId <= 57) return 'BANDHU';
      if (clanId >= 1 && clanId <= 27) return 'PANDI';
    }

    return 'UNKNOWN';
  }

  /// Resolve Father's moiety ('PANDI', 'BANDHU', or 'UNKNOWN')
  String getFatherMoiety(UserProfile? profile) {
    if (profile == null) return 'UNKNOWN';
    if (profile.fatherClanId > 0) {
      final m = getMoietyForClan(profile.fatherClanId);
      if (m != 'UNKNOWN') return m;
    }
    final dadName = (profile.fatherTharavadu ?? '').trim();
    if (dadName.isNotEmpty) {
      final m = getMoietyForClan(dadName);
      if (m != 'UNKNOWN') return m;
    }
    if (profile.fatherIllamId != null && profile.fatherIllamId! > 0) {
      final m = getMoietyForClan(profile.fatherIllamId!);
      if (m != 'UNKNOWN') return m;
    }
    return 'UNKNOWN';
  }

  /// Resolve Mother's moiety ('PANDI', 'BANDHU', or 'UNKNOWN')
  String getMotherMoiety(UserProfile? profile) {
    if (profile == null) return 'UNKNOWN';
    if (profile.motherClanId > 0) {
      final m = getMoietyForClan(profile.motherClanId);
      if (m != 'UNKNOWN') return m;
    }
    final momName = (profile.motherTharavadu ??
            profile.mothersTarawad ??
            profile.tharavaduName)
        .trim();
    if (momName.isNotEmpty) {
      final m = getMoietyForClan(momName);
      if (m != 'UNKNOWN') return m;
    }
    if (profile.ownIllamId != null && profile.ownIllamId! > 0) {
      final m = getMoietyForClan(profile.ownIllamId!);
      if (m != 'UNKNOWN') return m;
    }
    if (profile.motherIllamId != null && profile.motherIllamId! > 0) {
      final m = getMoietyForClan(profile.motherIllamId!);
      if (m != 'UNKNOWN') return m;
    }
    return 'UNKNOWN';
  }

  /// Get primary moiety for a user profile based on Mother's Tharavadu (matrilineal rule)
  String getMoietyForProfile(UserProfile? profile) {
    if (profile == null) return 'UNKNOWN';
    final momMoiety = getMotherMoiety(profile);
    if (momMoiety != 'UNKNOWN') return momMoiety;

    // Fallback to father's clan opposite moiety if mother clan is unassigned
    final dadMoiety = getFatherMoiety(profile);
    if (dadMoiety == 'PANDI') return 'BANDHU';
    if (dadMoiety == 'BANDHU') return 'PANDI';

    return 'UNKNOWN';
  }

  /// Determine user's composite lineage classification based on BOTH parents
  LineageGroupType getCompositeLineageType(UserProfile? profile) {
    if (profile == null) return LineageGroupType.unknown;
    final f = getFatherMoiety(profile);
    final m = getMotherMoiety(profile);

    if (f == 'PANDI' && m == 'PANDI') {
      return LineageGroupType.dualPanthi;
    }
    if (f == 'BANDHU' && m == 'BANDHU') {
      return LineageGroupType.dualBandhu;
    }
    if ((f == 'PANDI' && m == 'BANDHU') || (f == 'BANDHU' && m == 'PANDI')) {
      return LineageGroupType.standardCross;
    }
    if (m != 'UNKNOWN') {
      return LineageGroupType.standardCross;
    }
    return LineageGroupType.unknown;
  }

  /// Checks if a profile belongs to the Dual-Same Lineage Group (both parents Panthi or both Bandhu)
  bool isDualSameLineage(UserProfile? profile) {
    final type = getCompositeLineageType(profile);
    return type == LineageGroupType.dualPanthi ||
        type == LineageGroupType.dualBandhu;
  }

  /// Comprehensive compatibility check between two profiles or clans
  MoietyMatchResult checkCompatibility({
    UserProfile? groomProfile,
    UserProfile? brideProfile,
    dynamic groomClanInput,
    dynamic brideClanInput,
    MatchingPoolCategory? poolCategory,
  }) {
    // Determine Moieties
    String groomMoiety = 'UNKNOWN';
    String brideMoiety = 'UNKNOWN';
    int groomMotherClanId = 0;
    int brideMotherClanId = 0;

    LineageGroupType groomLineage = LineageGroupType.unknown;
    LineageGroupType brideLineage = LineageGroupType.unknown;

    if (groomProfile != null) {
      groomMoiety = getMotherMoiety(groomProfile);
      if (groomMoiety == 'UNKNOWN') {
        groomMoiety = getMoietyForProfile(groomProfile);
      }
      groomMotherClanId = groomProfile.motherClanId;
      groomLineage = getCompositeLineageType(groomProfile);
    } else if (groomClanInput != null) {
      groomMoiety = getMoietyForClan(groomClanInput);
      if (groomClanInput is Clan) groomMotherClanId = groomClanInput.id;
      if (groomClanInput is int) groomMotherClanId = groomClanInput;
    }

    if (brideProfile != null) {
      brideMoiety = getMotherMoiety(brideProfile);
      if (brideMoiety == 'UNKNOWN') {
        brideMoiety = getMoietyForProfile(brideProfile);
      }
      brideMotherClanId = brideProfile.motherClanId;
      brideLineage = getCompositeLineageType(brideProfile);
    } else if (brideClanInput != null) {
      brideMoiety = getMoietyForClan(brideClanInput);
      if (brideClanInput is Clan) brideMotherClanId = brideClanInput.id;
      if (brideClanInput is int) brideMotherClanId = brideClanInput;
    }

    // Check exogamy toggle setting
    final bool isEngineActive =
        GlobalFeaturesService.instance.panthiBandhuCheck;

    bool isMatch = false;
    String titleMl = '';
    String explanationMl = '';
    String voiceMessageMl = '';
    String code = '';
    MatchingPoolCategory resolvedCategory =
        poolCategory ?? MatchingPoolCategory.primaryStandard;

    if (!isEngineActive) {
      isMatch = true;
      code = 'CHECK_DISABLED';
      titleMl = 'പൊരുത്തമുണ്ട് (വിവാഹ യോഗ്യം)';
      explanationMl =
          'ഇല്ലപ്പൊരുത്ത പരിശോധന താത്കാലികമായി നിഷ്‌ക്രിയമാക്കിയിരിക്കുന്നു.';
      voiceMessageMl = explanationMl;
    } else if (groomMotherClanId > 0 &&
        brideMotherClanId > 0 &&
        groomMotherClanId == brideMotherClanId) {
      // 1. Exact Same Mother Tharavadu
      isMatch = false;
      code = 'SAME_THARAVADU';
      titleMl = 'നിഷിദ്ധം (പൊരുത്തമില്ല)';
      explanationMl =
          'രണ്ടുപേരും ഒരേ തറവാട്ടിൽ നിന്നുള്ളവരാണ്. കുറിച്ച്യർ പാരമ്പര്യ നിയമപ്രകാരം ഒരേ തറവാട്ടുകാർ തമ്മിലുള്ള വിവാഹം നിഷിദ്ധമാണ്.';
      voiceMessageMl = explanationMl;
    } else if (groomProfile != null &&
        brideProfile != null &&
        groomProfile.tharavaduId > 0 &&
        brideProfile.tharavaduId > 0 &&
        groomProfile.tharavaduId == brideProfile.tharavaduId) {
      // Exact same tharavadu ID
      isMatch = false;
      code = 'SAME_THARAVADU';
      titleMl = 'നിഷിദ്ധം (പൊരുത്തമില്ല)';
      explanationMl =
          'രണ്ടുപേരും ഒരേ തറവാട്ടിൽ നിന്നുള്ളവരാണ്. ഒരേ തറവാട്ടുകാർ തമ്മിലുള്ള വിവാഹം നിഷിദ്ധമാണ്.';
      voiceMessageMl = explanationMl;
    } else if (groomProfile != null &&
        brideProfile != null &&
        (groomProfile.restrictedTharavads.contains(brideMotherClanId) ||
            groomProfile.restrictedTharavads
                .contains(brideProfile.tharavaduId) ||
            brideProfile.restrictedTharavads.contains(groomMotherClanId) ||
            brideProfile.restrictedTharavads
                .contains(groomProfile.tharavaduId))) {
      // Custom Mutual Restricted Tharavadu Constraint
      isMatch = false;
      code = 'RESTRICTED_THARAVADU';
      titleMl = 'നിഷിദ്ധം (കുടുംബ വിലക്ക്)';
      explanationMl =
          'പരസ്പര കുടുംബ നിയന്ത്രണങ്ങൾ കാരണം ഈ പ്രൊഫൈലുകൾ തമ്മിൽ വിവാഹം അനുവദനീയമല്ല.';
      voiceMessageMl = 'കുടുംബ വിലക്ക് കാരണം ഈ വിവാഹം അനുവദനീയമല്ല.';
    } else if (groomMoiety != 'UNKNOWN' &&
        brideMoiety != 'UNKNOWN' &&
        groomMoiety == brideMoiety) {
      // Same-group combinations (Bandhu with Bandhu, or Panthi with Panthi) must be excluded.
      isMatch = false;
      code = 'SAME_MOIETY';
      titleMl = 'നിഷിദ്ധം (പൊരുത്തമില്ല)';
      explanationMl =
          'വരനും വധുവും ഒരേ കൂട്ടത്തിൽ പെട്ടവരായതിനാൽ (ഒരേ ഇല്ലം / ഒരേ പന്തി / ഒരേ ബന്ധു) ഈ വിവാഹം അനുവദനീയമല്ല.';
      voiceMessageMl =
          'പൊരുത്തമില്ല, ഇത് നിഷിദ്ധമാണ്. വരനും വധുവും ഒരേ കൂട്ടത്തിൽ പെട്ടവരായതിനാൽ വിവാഹം അനുവദനീയമല്ല.';
    } else if ((groomMoiety == 'PANDI' && brideMoiety == 'BANDHU') ||
        (groomMoiety == 'BANDHU' && brideMoiety == 'PANDI')) {
      // Cross-group combinations (Bandhu with Panthi, or Panthi with Bandhu) must be treated as valid matches.
      isMatch = true;
      code = 'COMPATIBLE';
      titleMl = 'വിവാഹ പൊരുത്തമുണ്ട് (അനുവദനീയം)';
      explanationMl =
          'വരനും വധുവും വ്യത്യസ്ത കൂട്ടങ്ങളിൽ (ബന്ധു ↔ പന്തി) പെട്ടവരായതിനാൽ ഈ വിവാഹം അനുവദനീയമാണ്.';
      voiceMessageMl =
          'വിവാഹ പൊരുത്തമുണ്ട്. വരനും വധുവും ബന്ധു, പന്തി കൂട്ടങ്ങളിൽ പെട്ടവരായതിനാൽ ഈ വിവാഹം അനുവദനീയമാണ്.';
    } else {
      isMatch = true;
      code = 'UNKNOWN_COMPATIBLE';
      titleMl = 'പൊരുത്തമുണ്ട് (അനുവദനീയം)';
      explanationMl =
          'ഇല്ലപ്പൊരുത്ത പരിശോധനയിൽ തടസ്സങ്ങളൊന്നും കണ്ടെത്തിയില്ല.';
      voiceMessageMl = explanationMl;
    }

    debugPrint(
      "Matching Check -> Groom Moiety: $groomMoiety | Bride Moiety: $brideMoiety | Pool: $resolvedCategory -> Compatible: $isMatch ($code)",
    );

    return MoietyMatchResult(
      isCompatible: isMatch,
      groomMoiety: groomMoiety,
      brideMoiety: brideMoiety,
      titleMl: titleMl,
      explanationMl: explanationMl,
      voiceMessageMl: voiceMessageMl,
      code: code,
      poolCategory: resolvedCategory,
      groomLineageType: groomLineage,
      brideLineageType: brideLineage,
    );
  }

  /// Synchronous boolean helper to check profile compatibility
  bool areProfilesCompatible(
    UserProfile? a,
    UserProfile? b, {
    MatchingPoolCategory? poolCategory,
  }) {
    if (a == null || b == null) return true;
    return checkCompatibility(
      groomProfile: a,
      brideProfile: b,
      poolCategory: poolCategory,
    ).isCompatible;
  }

  /// Synchronous boolean helper to check clan compatibility
  bool areClansCompatible(dynamic clanA, dynamic clanB) {
    return checkCompatibility(
      groomClanInput: clanA,
      brideClanInput: clanB,
    ).isCompatible;
  }
}

/// Compatibility result data model
class MoietyMatchResult {
  final bool isCompatible;
  final String groomMoiety;
  final String brideMoiety;
  final String titleMl;
  final String explanationMl;
  final String voiceMessageMl;
  final String code;
  final MatchingPoolCategory poolCategory;
  final LineageGroupType? groomLineageType;
  final LineageGroupType? brideLineageType;

  const MoietyMatchResult({
    required this.isCompatible,
    this.groomMoiety = 'UNKNOWN',
    this.brideMoiety = 'UNKNOWN',
    required this.titleMl,
    required this.explanationMl,
    required this.voiceMessageMl,
    required this.code,
    this.poolCategory = MatchingPoolCategory.primaryStandard,
    this.groomLineageType,
    this.brideLineageType,
  });
}
