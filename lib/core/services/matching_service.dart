import '../backend/canonical_identity.dart';
import 'self_profile_matcher.dart';
import '../models/user_profile.dart';
import '../kurichiyar_logic_engine.dart';
import '../kurichiyar_clan_engine.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import 'package:kurichiyar_matrimony/core/services/clan_matching_engine.dart';

export 'package:kurichiyar_matrimony/core/services/clan_matching_engine.dart'
    show
        LineageGroupType,
        MatchingPoolCategory,
        MoietyMatchResult,
        KinshipPoolType;

class MatchingService {
  /// Resolves the kinship pool ('pureYesMatch' or 'noMatchPool') for a profile
  static KinshipPoolType getKinshipPool(UserProfile user) =>
      ClanMatchingEngine.instance.getKinshipPool(user);
  /// Dynamically resolves moiety group ('panthi' or 'bandhu') from live Tharavadu records
  static String getMoietyGroup(String tharavaduName, {int? clanId}) {
    if (clanId != null && clanId > 0) {
      final clan = getClanById(clanId);
      if (clan != null) {
        return clan.isBandhu ? 'bandhu' : 'panthi';
      }
      if (clanId >= 28 && clanId <= 57) return 'bandhu';
      if (clanId >= 1 && clanId <= 27) return 'panthi';
    }

    final clean = tharavaduName.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (clean.isEmpty) return 'unknown';

    // 1. Direct match by name/alias/Malayalam in live 57 Tharavadu master list
    final clanByName = getClanByName(tharavaduName);
    if (clanByName != null) {
      return clanByName.isBandhu ? 'bandhu' : 'panthi';
    }

    // 2. Logic engines
    final engineMoiety = KurichiyarLogicEngine.getMoiety(
      tharavaduName,
    ).toLowerCase();
    if (engineMoiety == 'panthi' || engineMoiety == 'bandhu') {
      return engineMoiety;
    }

    final clanEngineMoiety = KurichiyarClanEngine.getMoiety(
      tharavaduName,
    ).toLowerCase();
    if (clanEngineMoiety == 'panthi' || clanEngineMoiety == 'bandhu') {
      return clanEngineMoiety;
    }

    // 3. Fallback keywords
    if (clean.contains('bandhu') || clean.contains('ബന്ധു')) {
      return 'bandhu';
    }
    if (clean.contains('panthi') ||
        clean.contains('pandi') ||
        clean.contains('പന്തി')) {
      return 'panthi';
    }

    return 'unknown';
  }

  /// Resolves the strict matrilineal moiety group ('bandhu' or 'panthi') for a user profile
  static String resolveUserMoiety(UserProfile profile) {
    // 1. Check motherClanId
    if (profile.motherClanId > 0) {
      final m = getMoietyGroup('', clanId: profile.motherClanId);
      if (m == 'bandhu' || m == 'panthi') return m;
    }

    // 2. Check motherTharavadu / mothersTarawad
    final motherName =
        (profile.motherTharavadu ?? profile.mothersTarawad ?? '').trim();
    if (motherName.isNotEmpty) {
      final m = getMoietyGroup(motherName);
      if (m == 'bandhu' || m == 'panthi') return m;
    }

    // 3. Check tharavaduName (Primary tharavadu bound to mother's tharavadu)
    if (profile.tharavaduName.trim().isNotEmpty) {
      final m = getMoietyGroup(profile.tharavaduName);
      if (m == 'bandhu' || m == 'panthi') return m;
    }

    // 4. Check tharavaduId
    if (profile.tharavaduId > 0) {
      final m = getMoietyGroup('', clanId: profile.tharavaduId);
      if (m == 'bandhu' || m == 'panthi') return m;
    }

    // 5. Check maternalGroup getter
    final mg = profile.maternalGroup.trim().toLowerCase();
    if (mg == 'bandhu' || mg == 'panthi') return mg;

    // 6. Check ownIllamId / motherIllamId
    final illamId = profile.ownIllamId ?? profile.motherIllamId;
    if (illamId != null && illamId > 0) {
      final m = getMoietyGroup('', clanId: illamId);
      if (m == 'bandhu' || m == 'panthi') return m;
    }

    // 7. Exogamous fallback: if mother's clan is unknown, infer from father's clan
    if (profile.fatherClanId > 0) {
      final dadMoiety = getMoietyGroup('', clanId: profile.fatherClanId);
      if (dadMoiety == 'panthi') return 'bandhu';
      if (dadMoiety == 'bandhu') return 'panthi';
    }
    final dadName = (profile.fatherTharavadu ?? '').trim();
    if (dadName.isNotEmpty) {
      final dadMoiety = getMoietyGroup(dadName);
      if (dadMoiety == 'panthi') return 'bandhu';
      if (dadMoiety == 'bandhu') return 'panthi';
    }

    return 'unknown';
  }

  /// Returns the set of all forbidden Tharavadu IDs for this user based on cultural rules & restrictions
  static Set<int> getForbiddenTharavaduIds(
    UserProfile user, {
    bool includeEntireMoiety = true,
  }) {
    final forbidden = <int>{};
    if (includeEntireMoiety) {
      final userMoiety = resolveUserMoiety(user);
      if (userMoiety == 'bandhu') {
        for (final c in TharavaduService.bandhuClans) {
          forbidden.add(c.id);
        }
      } else if (userMoiety == 'panthi') {
        for (final c in TharavaduService.pandiClans) {
          forbidden.add(c.id);
        }
      }
    }

    // 2. User's own Mother Clan
    if (user.motherClanId > 0) forbidden.add(user.motherClanId);
    if (user.motherIllamId != null && user.motherIllamId! > 0) {
      forbidden.add(user.motherIllamId!);
    }
    if (user.ownIllamId != null && user.ownIllamId! > 0) {
      forbidden.add(user.ownIllamId!);
    }
    final momClan =
        getClanByName(user.motherTharavadu ?? user.mothersTarawad ?? '');
    if (momClan != null) forbidden.add(momClan.id);

    // 3. User's own Father Clan
    if (user.fatherClanId > 0) forbidden.add(user.fatherClanId);
    if (user.fatherIllamId != null && user.fatherIllamId! > 0) {
      forbidden.add(user.fatherIllamId!);
    }
    final dadClan = getClanByName(user.fatherTharavadu ?? '');
    if (dadClan != null) forbidden.add(dadClan.id);

    // 4. User's explicitly restricted / excluded Tharavadus (specified during registration or edit)
    forbidden.addAll(user.restrictedTharavads);
    for (final famName in user.restrictedFamilies) {
      final c = getClanByName(famName);
      if (c != null) forbidden.add(c.id);
    }

    return forbidden;
  }

  /// Returns the set of forbidden Tharavadu names/strings (normalized) for this user
  static Set<String> getForbiddenTharavaduNames(
    UserProfile user, {
    bool includeEntireMoiety = true,
  }) {
    final forbiddenNames = <String>{};
    if (includeEntireMoiety) {
      final userMoiety = resolveUserMoiety(user);
      if (userMoiety == 'bandhu') {
        for (final c in TharavaduService.bandhuClans) {
          if (c.name.isNotEmpty) forbiddenNames.add(c.name.trim().toLowerCase());
          if (c.nameMl.isNotEmpty) {
            forbiddenNames.add(c.nameMl.trim().toLowerCase());
          }
          if (c.nameEn.isNotEmpty) {
            forbiddenNames.add(c.nameEn.trim().toLowerCase());
          }
        }
      } else if (userMoiety == 'panthi') {
        for (final c in TharavaduService.pandiClans) {
          if (c.name.isNotEmpty) forbiddenNames.add(c.name.trim().toLowerCase());
          if (c.nameMl.isNotEmpty) {
            forbiddenNames.add(c.nameMl.trim().toLowerCase());
          }
          if (c.nameEn.isNotEmpty) {
            forbiddenNames.add(c.nameEn.trim().toLowerCase());
          }
        }
      }
    }

    // 2. User's own Mother Clan names
    final momName =
        (user.motherTharavadu ?? user.mothersTarawad ?? user.tharavaduName)
            .trim()
            .toLowerCase();
    if (momName.isNotEmpty) forbiddenNames.add(momName);

    // 3. User's own Father Clan names
    final dadName = (user.fatherTharavadu ?? '').trim().toLowerCase();
    if (dadName.isNotEmpty) forbiddenNames.add(dadName);

    // 4. User's explicitly restricted families
    for (final fam in user.restrictedFamilies) {
      final f = fam.trim().toLowerCase();
      if (f.isNotEmpty) forbiddenNames.add(f);
      final c = getClanByName(fam);
      if (c != null) {
        if (c.name.isNotEmpty) forbiddenNames.add(c.name.trim().toLowerCase());
        if (c.nameMl.isNotEmpty) {
          forbiddenNames.add(c.nameMl.trim().toLowerCase());
        }
      }
    }
    for (final id in user.restrictedTharavads) {
      final c = getClanById(id);
      if (c != null) {
        if (c.name.isNotEmpty) forbiddenNames.add(c.name.trim().toLowerCase());
        if (c.nameMl.isNotEmpty) {
          forbiddenNames.add(c.nameMl.trim().toLowerCase());
        }
      }
    }

    return forbiddenNames;
  }

  /// Calculates dynamic match percentage: Clan compatibility (50%) + 10 Preference Questions match (50%)
  static int calculateMatchScore(
    UserProfile me,
    UserProfile candidate, {
    List<Map<String, dynamic>>? tharavadExclusions,
  }) {
    if (!isMatchEligible(
      me,
      candidate,
      tharavadExclusions: tharavadExclusions,
    )) {
      return 0;
    }

    const int clanScore = 50;

    // 2. 10 Questions / Expectations Match (50% Maximum)
    final List<bool?> answersA = [
      me.prefJointFamily,
      me.prefRelocate,
      me.prefManageJobFamily,
      me.prefDirectTalk,
      me.prefNuclearFamily,
      me.prefShareFinances,
      me.prefNightShift,
      me.prefConsultDecisions,
      me.prefDiscloseDebts,
      me.prefTravelSocialize,
    ];

    final List<bool?> answersB = [
      candidate.prefJointFamily,
      candidate.prefRelocate,
      candidate.prefManageJobFamily,
      candidate.prefDirectTalk,
      candidate.prefNuclearFamily,
      candidate.prefShareFinances,
      candidate.prefNightShift,
      candidate.prefConsultDecisions,
      candidate.prefDiscloseDebts,
      candidate.prefTravelSocialize,
    ];

    int prefScore = 0;
    for (int i = 0; i < 10; i++) {
      if (answersA[i] != null && answersB[i] != null) {
        if (answersA[i] == answersB[i]) {
          prefScore += 5; // 5% per matching answer (10 x 5 = 50%)
        }
      } else if (answersA[i] == null && answersB[i] == null) {
        prefScore += 4; // Unset default
      } else {
        prefScore += 3; // Partial default
      }
    }

    final totalScore = clanScore + prefScore;
    return totalScore.clamp(0, 100);
  }

  static int calculateSoftMatchScore(
    UserProfile me,
    UserProfile candidate, {
    List<Map<String, dynamic>>? tharavadExclusions,
  }) {
    return calculateMatchScore(
      me,
      candidate,
      tharavadExclusions: tharavadExclusions,
    );
  }

  /// Strictly determines if candidate is eligible to be shown in discovery, matching, and search
  static bool isMatchEligible(
    UserProfile me,
    UserProfile candidate, {
    List<Map<String, dynamic>>? tharavadExclusions,
    MatchingPoolCategory? poolCategory,
  }) {
    if (SelfProfileMatcher.isOwnProfile(
      candidate: candidate,
      signedInProfile: me,
    )) {
      return false;
    }

    // 0. Curated Match Filter (Admin Controlled)
    final curatedList = me.curatedMatchUids.isNotEmpty
        ? me.curatedMatchUids
        : parseStringList(
            me.rawProfileData?['curated_match_uids'] ??
                me.rawProfileData?['curatedMatchUids'] ??
                me.rawProfileData?['curated_matches'],
          );

    if (curatedList.isNotEmpty) {
      final candEmailUid = CanonicalIdentity.resolveEmailUid(
        email: candidate.email,
        fallbackUid: candidate.id,
        rawData: candidate.rawProfileData,
      );
      final candEmail = CanonicalIdentity.normalizeEmail(candidate.email);
      final candId = candidate.id.trim();

      final matchesCurated = curatedList.any((rawUid) {
        final norm = CanonicalIdentity.normalizeEmail(rawUid);
        final target = norm.isNotEmpty ? norm : rawUid.trim().toLowerCase();
        return (candEmailUid.isNotEmpty &&
                candEmailUid.toLowerCase() == target) ||
            (candEmail.isNotEmpty && candEmail.toLowerCase() == target) ||
            (candId.isNotEmpty && candId.toLowerCase() == target);
      });

      if (!matchesCurated) return false;
    }

    // 1. Mandatory Profile Check (Tharavadu, Name, Age)
    if (!candidate.hasMandatoryDetails) return false;

    // 2. Exclude self
    if (me.id == candidate.id) return false;
    if (me.email.isNotEmpty &&
        candidate.email.isNotEmpty &&
        me.email.toLowerCase() == candidate.email.toLowerCase()) {
      return false;
    }

    // 3. Gender Filter: Strictly Opposite Gender
    if (me.gender == candidate.gender) return false;

    // 3. Prevent Same Mother Tharavadu (Direct Family Incest Taboo)
    if (me.motherClanId > 0 &&
        candidate.motherClanId > 0 &&
        me.motherClanId == candidate.motherClanId) {
      return false;
    }
    if (me.tharavaduId > 0 &&
        candidate.tharavaduId > 0 &&
        me.tharavaduId == candidate.tharavaduId) {
      return false;
    }

    final myMotherClan =
        (me.motherTharavadu ?? me.mothersTarawad ?? me.tharavaduName)
            .trim()
            .toLowerCase();
    final candMotherClan = (candidate.motherTharavadu ??
            candidate.mothersTarawad ??
            candidate.tharavaduName)
        .trim()
        .toLowerCase();

    if (myMotherClan.isNotEmpty &&
        candMotherClan.isNotEmpty &&
        myMotherClan == candMotherClan) {
      return false;
    }

    // 4. Clan Exogamy Rules:
    // - Same-group combinations (Bandhu with Bandhu, or Panthi with Panthi) must be excluded.
    // - Cross-group combinations (Bandhu with Panthi, or Panthi with Bandhu) must be treated as valid matches.
    final myMoiety = resolveUserMoiety(me);
    final candMoiety = resolveUserMoiety(candidate);

    if (myMoiety != 'unknown' && candMoiety != 'unknown') {
      if (myMoiety == candMoiety) {
        // Excluded: Same-group combination (Bandhu with Bandhu, or Panthi with Panthi)
        return false;
      }
      // Valid cross-group match (Bandhu with Panthi, or Panthi with Bandhu)
    } else {
      // Fallback check with ClanMatchingEngine if one moiety resolution returned unknown
      final engineCheck = ClanMatchingEngine.instance.checkCompatibility(
        groomProfile: me,
        brideProfile: candidate,
      );
      if (!engineCheck.isCompatible && engineCheck.code == 'SAME_MOIETY') {
        return false;
      }
    }

    // 5. Explicit user-configured restricted tharavads
    if (candidate.motherClanId > 0 &&
        me.restrictedTharavads.contains(candidate.motherClanId)) {
      return false;
    }
    if (candidate.tharavaduId > 0 &&
        me.restrictedTharavads.contains(candidate.tharavaduId)) {
      return false;
    }
    if (me.motherClanId > 0 &&
        candidate.restrictedTharavads.contains(me.motherClanId)) {
      return false;
    }
    if (me.tharavaduId > 0 &&
        candidate.restrictedTharavads.contains(me.tharavaduId)) {
      return false;
    }

    // Explicit user-configured restricted family names
    if (candMotherClan.isNotEmpty && me.restrictedFamilies.isNotEmpty) {
      for (final rf in me.restrictedFamilies) {
        final r = rf.trim().toLowerCase();
        if (r.isNotEmpty && (candMotherClan == r || candMotherClan.contains(r))) {
          return false;
        }
      }
    }
    if (myMotherClan.isNotEmpty && candidate.restrictedFamilies.isNotEmpty) {
      for (final rf in candidate.restrictedFamilies) {
        final r = rf.trim().toLowerCase();
        if (r.isNotEmpty && (myMotherClan == r || myMotherClan.contains(r))) {
          return false;
        }
      }
    }

    // 6. DB-level / Admin-level exclusions table
    if (tharavadExclusions != null && tharavadExclusions.isNotEmpty) {
      final myMomId = me.motherClanId > 0 ? me.motherClanId : me.tharavaduId;
      final candMomId = candidate.motherClanId > 0
          ? candidate.motherClanId
          : candidate.tharavaduId;
      if (myMomId > 0 && candMomId > 0) {
        final isExcluded = tharavadExclusions.any((exclusion) {
          final id1 =
              (exclusion['tharavad_id_1'] ?? exclusion['tharavad_id']) as int?;
          final id2 =
              (exclusion['tharavad_id_2'] ?? exclusion['excluded_tharavad_id'])
                  as int?;
          if (id1 == null || id2 == null) return false;
          return (id1 == myMomId && id2 == candMomId) ||
              (id1 == candMomId && id2 == myMomId);
        });
        if (isExcluded) return false;
      }
    }

    return _checkMaritalAndResidenceCompatibility(me, candidate);
  }

  static bool _checkMaritalAndResidenceCompatibility(
    UserProfile me,
    UserProfile candidate,
  ) {
    // Marital Status & Children Logic
    final bool candIsRemarriage =
        candidate.maritalStatus != MaritalStatus.first;
    final bool meIsRemarriage = me.maritalStatus != MaritalStatus.first;

    if (candIsRemarriage) {
      if (!meIsRemarriage) {
        final optIn = me.firstMarriageOpenToRemarriage?.toUpperCase();
        if (optIn != 'YES_WILLING' && optIn != 'YES') {
          return false;
        }
      }
      if (candidate.hasChildren) {
        if (!me.readyToAcceptChildren) {
          return false;
        }
      }
    }

    if (meIsRemarriage) {
      if (candidate.maritalStatus == MaritalStatus.first) {
        final optIn = candidate.firstMarriageOpenToRemarriage?.toUpperCase();
        if (optIn != 'YES_WILLING' && optIn != 'YES') {
          return false;
        }
      }
      if (me.hasChildren) {
        if (!candidate.readyToAcceptChildren) {
          return false;
        }
      }
    }

    // Residence Preference / Bride's Home Relocation
    if (me.gender == Gender.female) {
      if (me.filterByBrideHomeWillingness) {
        if (!candidate.willingToStayAtBrideHome) {
          return false;
        }
      }
    } else {
      if (candidate.filterByBrideHomeWillingness) {
        if (!me.willingToStayAtBrideHome) {
          return false;
        }
      }
    }

    return true;
  }

  static List<String> parseStringList(dynamic l) {
    if (l is List) {
      return l
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  /// Composite lineage group type based on BOTH parents (Father & Mother)
  static LineageGroupType getCompositeLineageType(UserProfile user) {
    final dadMoiety = resolveFatherMoiety(user);
    final momMoiety = resolveMotherMoiety(user);
    if (dadMoiety == 'panthi' && momMoiety == 'bandhu') return LineageGroupType.panthiBandhu;
    if (dadMoiety == 'bandhu' && momMoiety == 'panthi') return LineageGroupType.bandhuPanthi;
    if (dadMoiety == 'panthi' && momMoiety == 'panthi') return LineageGroupType.dualPanthi;
    if (dadMoiety == 'bandhu' && momMoiety == 'bandhu') return LineageGroupType.dualBandhu;
    return LineageGroupType.unknown;
  }

  /// Checks if a user has dual-same lineage (both parents Panthi or both Bandhu)
  static bool isDualSameLineage(UserProfile user) {
    final dadMoiety = resolveFatherMoiety(user);
    final momMoiety = resolveMotherMoiety(user);
    return (dadMoiety == 'panthi' && momMoiety == 'panthi') || 
           (dadMoiety == 'bandhu' && momMoiety == 'bandhu');
  }

  /// Resolves father's moiety ('panthi', 'bandhu', or 'unknown')
  static String resolveFatherMoiety(UserProfile user) {
    if (user.fatherClanId > 0) {
      return getMoietyGroup('', clanId: user.fatherClanId);
    }
    final dadName = (user.fatherTharavadu ?? '').trim();
    if (dadName.isNotEmpty) {
      return getMoietyGroup(dadName);
    }
    return 'unknown';
  }

  /// Resolves mother's moiety ('panthi', 'bandhu', or 'unknown')
  static String resolveMotherMoiety(UserProfile user) {
    return resolveUserMoiety(user);
  }
}
