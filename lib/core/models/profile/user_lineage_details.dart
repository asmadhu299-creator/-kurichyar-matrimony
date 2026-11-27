import '../../../features/clan_feed/tharavadu_list.dart';
import '../../kurichiyar_clan_engine.dart';

class UserLineageDetails {
  final int fatherClanId;
  final int motherClanId;
  final String? fatherTharavadu;
  final String? motherTharavadu;
  final String? mothersTarawad;
  final int? ownIllamId;
  final int? fatherIllamId;
  final int? motherIllamId;
  final bool isOutOfCaste;
  final bool hasFamilyRestriction;
  final List<String> restrictedFamilies;
  final List<int> restrictedTharavads;
  final String? gotram;
  final String? moiety;
  final String? fatherSubTharavad;
  final String? motherSubTharavad;

  const UserLineageDetails({
    this.fatherClanId = 0,
    this.motherClanId = 0,
    this.fatherTharavadu,
    this.motherTharavadu,
    this.mothersTarawad,
    this.ownIllamId,
    this.fatherIllamId,
    this.motherIllamId,
    this.isOutOfCaste = false,
    this.hasFamilyRestriction = false,
    this.restrictedFamilies = const [],
    this.restrictedTharavads = const [],
    this.gotram,
    this.moiety,
    this.fatherSubTharavad,
    this.motherSubTharavad,
  });

  String get tharavaduName => (motherTharavadu?.isNotEmpty == true)
      ? motherTharavadu!
      : (fatherTharavadu?.isNotEmpty == true
          ? fatherTharavadu!
          : (mothersTarawad ?? ''));

  int get tharavaduId => motherClanId != 0
      ? motherClanId
      : (fatherClanId != 0
          ? fatherClanId
          : (ownIllamId ?? motherIllamId ?? fatherIllamId ?? 0));

  String get maternalGroup {
    final String motherStr = (motherTharavadu ?? mothersTarawad ?? '').trim();
    if (motherStr.isNotEmpty) {
      return KurichiyarClanEngine.getMoiety(motherStr).toLowerCase();
    }
    if (motherClanId > 0) {
      final clan = getClanById(motherClanId);
      if (clan != null) {
        return KurichiyarClanEngine.getMoiety(clan.name).toLowerCase();
      }
    }
    return (motherClanId % 2 == 0) ? 'bandhu' : 'panthi';
  }

  List<String> get eligibleTharavadsList {
    final String motherStr = (motherTharavadu ?? mothersTarawad ?? '').trim();
    final String oppositeMoiety = KurichiyarClanEngine.getOppositeTargetMoiety(motherStr);
    final matches = allClans.where((c) {
      if (!c.isActive || c.id == 9999) return false;
      if (motherClanId > 0 && c.id == motherClanId) return false;
      if (fatherClanId > 0 && c.id == fatherClanId) return false;
      if (restrictedTharavads.isNotEmpty && restrictedTharavads.contains(c.id)) return false;
      final cMoiety = KurichiyarClanEngine.getMoiety(c.name);
      return cMoiety == oppositeMoiety;
    }).toList();
    return matches.map((c) => c.nameMl.isNotEmpty ? c.nameMl : c.name).toList();
  }

  bool get hasValidTharavadu {
    final f = (fatherTharavadu ?? '').trim();
    final m = (motherTharavadu ?? mothersTarawad ?? '').trim();
    final hasFather = (f.isNotEmpty && f != '—' && f != '-' && f != 'null') || fatherClanId > 0;
    final hasMother = (m.isNotEmpty && m != '—' && m != '-' && m != 'null') || motherClanId > 0;
    return hasFather && hasMother;
  }

  factory UserLineageDetails.fromMap(Map<String, dynamic> row) {
    int parseInt(dynamic val) => val is int ? val : int.tryParse(val?.toString() ?? '') ?? 0;
    int fClanId = parseInt(row['father_clan_id'] ?? row['fatherClanId']);
    int mClanId = parseInt(row['mother_clan_id'] ?? row['motherClanId']);
    final String? rawFTharavadu = (row['father_tharavadu'] ??
            row['fatherTharavadu'] ??
            row['father_clan'] ??
            row['fatherClan'] ??
            row['father_tharavad'] ??
            row['fathers_tarawad'] ??
            row['fathersTarawad'] ??
            row['father_taravad'])
        ?.toString()
        .trim();

    final String? rawMTharavadu = (row['mother_tharavadu'] ??
            row['motherTharavadu'] ??
            row['mothers_tarawad'] ??
            row['mothersTarawad'] ??
            row['mother_clan'] ??
            row['motherClan'] ??
            row['mother_tharavad'] ??
            row['mother_taravad'] ??
            row['taravad'] ??
            row['tharavadu'] ??
            row['tharavad'])
        ?.toString()
        .trim();

    final houseName = (row['house_name'] ?? row['houseName'])?.toString().trim();

    String? fTharavadu = (rawFTharavadu != null && rawFTharavadu.isNotEmpty && rawFTharavadu != 'null')
        ? rawFTharavadu
        : null;
    String? mTharavadu = (rawMTharavadu != null && rawMTharavadu.isNotEmpty && rawMTharavadu != 'null')
        ? rawMTharavadu
        : null;

    // Strip any accidental appending of the house name from database tharavadu fields
    if (houseName != null && houseName.isNotEmpty) {
      final housePattern = RegExp(r'\b' + RegExp.escape(houseName) + r'\b', caseSensitive: false);
      if (fTharavadu != null && fTharavadu.toLowerCase().contains(houseName.toLowerCase())) {
        fTharavadu = fTharavadu
            .replaceAll(housePattern, '')
            .replaceAll(RegExp(r'[\(\)]'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (fTharavadu.isEmpty) fTharavadu = null;
      }
      if (mTharavadu != null && mTharavadu.toLowerCase().contains(houseName.toLowerCase())) {
        mTharavadu = mTharavadu
            .replaceAll(housePattern, '')
            .replaceAll(RegExp(r'[\(\)]'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (mTharavadu.isEmpty) mTharavadu = null;
      }
    }

    final fSub = (row['father_sub_taravad'] ??
            row['father_sub_name'] ??
            row['father_sub_tharavad'] ??
            row['father_sub_tharavadu'] ??
            row['fatherSubTharavad'] ??
            row['fatherSubName'])
        ?.toString()
        .trim();

    final mSub = (row['mother_sub_taravad'] ??
            row['mother_sub_tharavad'] ??
            row['mother_sub_tharavadu'] ??
            row['mother_sub_name'] ??
            row['motherSubTharavad'] ??
            row['motherSubName'] ??
            row['sub_tharavad'] ??
            row['sub_tharavadu'] ??
            row['subTharavad'] ??
            row['subTharavadu'] ??
            row['tharavadu_sub_name'] ??
            row['tharavad_sub_name'] ??
            row['sub_name'] ??
            row['subName'] ??
            row['sub_taravad'] ??
            row['subTaravad'] ??
            row['sub_taravadu'] ??
            row['subTaravadu'])
        ?.toString()
        .trim();

    // Dynamically sync and reconcile clan IDs while preserving exact database tharavadu names cleanly
    if (fTharavadu != null && fTharavadu.isNotEmpty) {
      final fMatch = TharavaduService.getClanByName(fTharavadu);
      if (fMatch != null) {
        fClanId = fMatch.id;
      }
      fTharavadu = fTharavadu.trim();
    } else if (fClanId > 0) {
      final fClan = TharavaduService.getClanById(fClanId);
      if (fClan != null) {
        fTharavadu = fClan.nameMl.isNotEmpty ? fClan.nameMl : fClan.name;
      }
    }

    if (mTharavadu != null && mTharavadu.isNotEmpty) {
      final mMatch = TharavaduService.getClanByName(mTharavadu);
      if (mMatch != null) {
        mClanId = mMatch.id;
      }
      mTharavadu = mTharavadu.trim();
    } else if (mClanId > 0) {
      final mClan = TharavaduService.getClanById(mClanId);
      if (mClan != null) {
        mTharavadu = mClan.nameMl.isNotEmpty ? mClan.nameMl : mClan.name;
      }
    }

    final cleanMSub = (mSub != null && mSub.isNotEmpty) ? mSub : null;
    final cleanFSub = (fSub != null && fSub.isNotEmpty) ? fSub : null;

    return UserLineageDetails(
      fatherClanId: fClanId,
      motherClanId: mClanId,
      fatherTharavadu: fTharavadu,
      motherTharavadu: mTharavadu,
      mothersTarawad: mTharavadu,
      fatherSubTharavad: cleanFSub,
      motherSubTharavad: cleanMSub,
      ownIllamId: row['own_illam_id'] != null ? parseInt(row['own_illam_id']) : null,
      fatherIllamId: row['father_illam_id'] != null ? parseInt(row['father_illam_id']) : null,
      motherIllamId: row['mother_illam_id'] != null ? parseInt(row['mother_illam_id']) : null,
      isOutOfCaste: row['is_out_of_caste'] == true || row['isOutOfCaste'] == true,
      hasFamilyRestriction: row['has_family_restriction'] == true || row['hasFamilyRestriction'] == true,
      restrictedFamilies: (row['restricted_families'] is List)
          ? (row['restricted_families'] as List).map((e) => e.toString()).toList()
          : const [],
      restrictedTharavads: (row['restricted_tharavads'] is List)
          ? (row['restricted_tharavads'] as List).map((e) => parseInt(e)).toList()
          : ((row['restricted_tharavadu_ids'] is List)
              ? (row['restricted_tharavadu_ids'] as List).map((e) => parseInt(e)).toList()
              : ((row['restrictedTharavaduIds'] is List)
                  ? (row['restrictedTharavaduIds'] as List).map((e) => parseInt(e)).toList()
                  : const [])),
      gotram: row['gotram']?.toString(),
      moiety: row['moiety']?.toString() ??
          (mTharavadu != null && mTharavadu.trim().isNotEmpty
              ? KurichiyarClanEngine.getMoiety(mTharavadu)
              : null),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'father_clan_id': fatherClanId,
      'mother_clan_id': motherClanId,
      'father_tharavadu': fatherTharavadu,
      'father_tharavad': fatherTharavadu,
      'father_clan': fatherTharavadu,
      'fathers_tarawad': fatherTharavadu,
      'mother_tharavadu': motherTharavadu,
      'mother_tharavad': motherTharavadu,
      'mother_clan': motherTharavadu,
      'mothers_tarawad': mothersTarawad ?? motherTharavadu,
      'own_illam_id': ownIllamId,
      'father_illam_id': fatherIllamId,
      'mother_illam_id': motherIllamId,
      'is_out_of_caste': isOutOfCaste,
      'has_family_restriction': hasFamilyRestriction,
      'restricted_families': restrictedFamilies,
      'restricted_tharavads': restrictedTharavads,
      'restricted_tharavadu_ids': restrictedTharavads,
      'gotram': gotram,
      'moiety': moiety,
    };
  }

  UserLineageDetails copyWith({
    int? fatherClanId,
    int? motherClanId,
    String? fatherTharavadu,
    String? motherTharavadu,
    String? mothersTarawad,
    int? ownIllamId,
    int? fatherIllamId,
    int? motherIllamId,
    bool? isOutOfCaste,
    bool? hasFamilyRestriction,
    List<String>? restrictedFamilies,
    List<int>? restrictedTharavads,
    String? gotram,
    String? moiety,
  }) {
    return UserLineageDetails(
      fatherClanId: fatherClanId ?? this.fatherClanId,
      motherClanId: motherClanId ?? this.motherClanId,
      fatherTharavadu: fatherTharavadu ?? this.fatherTharavadu,
      motherTharavadu: motherTharavadu ?? this.motherTharavadu,
      mothersTarawad: mothersTarawad ?? this.mothersTarawad,
      ownIllamId: ownIllamId ?? this.ownIllamId,
      fatherIllamId: fatherIllamId ?? this.fatherIllamId,
      motherIllamId: motherIllamId ?? this.motherIllamId,
      isOutOfCaste: isOutOfCaste ?? this.isOutOfCaste,
      hasFamilyRestriction: hasFamilyRestriction ?? this.hasFamilyRestriction,
      restrictedFamilies: restrictedFamilies ?? this.restrictedFamilies,
      restrictedTharavads: restrictedTharavads ?? this.restrictedTharavads,
      gotram: gotram ?? this.gotram,
      moiety: moiety ?? this.moiety,
    );
  }
}
