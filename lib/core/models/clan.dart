import 'package:flutter/widgets.dart';
import 'enums.dart';

class Clan {
  final int id;
  final String _englishName;
  final String nameMl;
  final String nameEn;
  final String subName; // Secondary sub-branch name (e.g. "ചായമൽ" / "ചയിമ്മൽ")
  final String type; // 'bandhu' or 'pandi'
  final String groupName;
  final String? description;
  final String? location;
  final String? imageUrl;
  final bool isActive;

  final String clanGroup; // 'ബന്ധു' or 'പന്തി'
  final List<dynamic> restrictedTharavads;
  final int? tharavaduNumber;
  final String? adminId;
  final String? adminName;
  final String? adminSelectedAt;

  bool get isBandhu =>
      (id >= 28 && id <= 57) ||
      clanGroup.contains('ബന്ധു') ||
      type.toLowerCase().contains('bandhu') ||
      groupName.contains('ബന്ധു');

  bool get isPanthi => !isBandhu;

  String get name {
    final base = (nameMl.isNotEmpty ? nameMl : (_englishName.isNotEmpty ? _englishName : nameEn)).trim();
    if (subName.isNotEmpty) {
      final cleanSub = subName.replaceAll('(', '').replaceAll(')', '').trim();
      if (cleanSub.isNotEmpty) {
        final baseLower = base.toLowerCase();
        final subLower = cleanSub.toLowerCase();

        // If base already contains duplicate subName words (e.g. 'edamana edamana' or 'പെരിഞ്ചോല പെരിഞ്ചോല'), preserve as is
        final doubledSub = '$subLower $subLower';
        if (baseLower == doubledSub || baseLower.contains(doubledSub)) {
          return base;
        }

        // If main name and sub-name are identical (e.g. 'Edappadi' & 'Edappadi', 'Edamana' & 'Edamana', 'പെരിഞ്ചോല' & 'പെരിഞ്ചോല')
        // ensure both parts are preserved identically: 'Edappadi Edappadi'
        if (baseLower == subLower) {
          return '$base $cleanSub'.trim();
        } else if (!baseLower.contains(subLower)) {
          return '$base $cleanSub'.trim();
        }
      }
    }
    return base;
  }

  const Clan({
    required this.id,
    String name = '',
    this.nameMl = '',
    this.nameEn = '',
    this.subName = '',
    this.type = '',
    this.groupName = '',
    this.description,
    this.location,
    this.imageUrl,
    this.isActive = true,
    this.clanGroup = '',
    this.restrictedTharavads = const [],
    this.tharavaduNumber,
    this.adminId,
    this.adminName,
    this.adminSelectedAt,
  }) : _englishName = name;

  Map<String, dynamic> toMap() {
    final normType =
        type.toLowerCase().contains('bandhu') || groupName.contains('ബന്ധു')
        ? 'bandhu'
        : 'pandi';
    return {
      'id': id,
      'name_ml': displayName,
      'name_en': nameEn.isNotEmpty ? nameEn : _englishName,
      'name': displayName,
      'display_name': displayName,
      'display_label': displayLabel,
      'sub_name': subName,
      'subName': subName,
      'type': normType,
      'group_name': groupName.isNotEmpty
          ? groupName
          : (normType == 'bandhu' ? 'ബന്ധു ഗ്രൂപ്പ്' : 'പന്തി ഗ്രൂപ്പ്'),
      'description': description,
      'location': location ?? (subName.isNotEmpty ? subName : extractedLocation),
      'image_url': imageUrl,
      'is_active': isActive,
      'clanGroup': clanGroup.isNotEmpty ? clanGroup : (normType == 'bandhu' ? 'ബന്ധു' : 'പന്തി'),
      'restrictedTharavads': restrictedTharavads,
      'tharavaduNumber': tharavaduNumber,
      'admin_id': adminId,
      'admin_name': adminName,
      'admin_selected_at': adminSelectedAt,
    };
  }

  factory Clan.fromMap(Map<String, dynamic> map) {
    final int parsedId = map['id'] is int
        ? map['id'] as int
        : (int.tryParse(map['id']?.toString() ?? '') ?? 0);

    final rawType = (map['gothram'] ??
            map['type'] ??
            map['group_name'] ??
            map['group_type'] ??
            map['category'] ??
            map['moiety'] ??
            map['moiety_group'] ??
            map['clanGroup'] ??
            map['clan_group'] ??
            '')
        .toString()
        .trim()
        .toLowerCase();

    // Dynamically normalize group names into standard 'bandhu' or 'pandi'
    String normalizedType = 'pandi';
    String derivedGroup = 'പന്തി';
    if ((parsedId >= 28 && parsedId <= 57) ||
        rawType.contains('bandhu') ||
        (map['group_name'] ?? '').toString().contains('ബന്ധു') ||
        (map['group_type'] ?? '').toString().contains('ബന്ധു') ||
        (map['category'] ?? '').toString().contains('ബന്ധു') ||
        (map['clanGroup'] ?? '').toString().contains('ബന്ധു') ||
        (map['clan_group'] ?? '').toString().contains('ബന്ധു') ||
        (map['type'] ?? '').toString().contains('ബന്ധു')) {
      normalizedType = 'bandhu';
      derivedGroup = 'ബന്ധു';
    } else {
      normalizedType = 'pandi';
      derivedGroup = 'പന്തി';
    }

    final rawLoc = (map['location'] ?? '').toString().trim();
    String nameMlVal = '';
    final mlCandidates = [
      map['display_name'],
      map['display_label'],
      map['displayLabel'],
      map['name_ml'],
      map['nameMl'],
      map['tharavadu_ml'],
      map['name'],
      map['tharavadu_name'],
      map['clan_name'],
    ];
    for (final c in mlCandidates) {
      if (c != null) {
        final s = c.toString().trim();
        if (s.isNotEmpty && RegExp(r'[\u0D00-\u0D7F]').hasMatch(s)) {
          nameMlVal = s;
          break;
        }
      }
    }
    if (nameMlVal.isEmpty) {
      nameMlVal = (map['display_name'] ?? map['display_label'] ?? map['name_ml'] ?? map['tharavadu_ml'] ?? map['name'] ?? '').toString().trim();
    }

    String nameEnVal = (map['name_en'] ?? map['nameEn'] ?? '').toString().trim();
    if (nameEnVal.isEmpty && !RegExp(r'[\u0D00-\u0D7F]').hasMatch(map['name']?.toString() ?? '')) {
      nameEnVal = (map['name'] ?? '').toString().trim();
    }
    final descVal = (map['description'] ?? '').toString().trim();

    final rawSub = (map['subName'] ??
            map['sub_name'] ??
            map['subBranch'] ??
            map['sub_branch'] ??
            '')
        .toString()
        .trim();

    final explicitClanGroup = (map['clanGroup'] ?? map['clan_group'])?.toString().trim();
    final finalClanGroup = explicitClanGroup != null && explicitClanGroup.isNotEmpty
        ? (explicitClanGroup.contains('ബന്ധു') || explicitClanGroup.toLowerCase().contains('bandhu') ? 'ബന്ധു' : 'പന്തി')
        : derivedGroup;

    final restrictedRaw = map['restrictedTharavads'] ??
        map['restricted_tharavads'] ??
        map['restricted_families'] ??
        [];
    final List<dynamic> restrictedList =
        restrictedRaw is List ? List<dynamic>.from(restrictedRaw) : [];

    final rawNumber = map['tharavaduNumber'] ??
        map['tharavadu_number'] ??
        map['number'] ??
        map['tharavadu_no'];
    final int? tharavaduNum = rawNumber is int
        ? rawNumber
        : int.tryParse(rawNumber?.toString() ?? '');

    // പ്രധാന പേരും ഉപനാമവും ഒന്നിച്ച് ചേർക്കുന്ന ലോജിക്
    String finalName = nameMlVal.isNotEmpty ? nameMlVal : nameEnVal;
    if (rawSub.isNotEmpty) {
      if (nameMlVal != rawSub && !nameMlVal.contains(rawSub)) {
        finalName = '$nameMlVal $rawSub'; // ഉദാഹരണത്തിന്: "പുച്ചേരി ചായമിൽ"
      } else {
        finalName = nameMlVal; // ഉദാഹരണത്തിന്: "എടപ്പടി എടപ്പടി" (ഒരേപോലെ ഉള്ളവ)
      }
    }

    return Clan(
      id: parsedId,
      name: finalName,
      nameMl: finalName, // <-- ഇവിടെ ഫുൾ നെയിം നൽകുക
      nameEn: nameEnVal,
      subName: rawSub,
      type: normalizedType,
      groupName: (map['group_name'] ?? '').toString().isNotEmpty
          ? map['group_name'].toString()
          : (normalizedType == 'bandhu' ? 'ബന്ധു ഗ്രൂപ്പ്' : 'പന്തി ഗ്രൂപ്പ്'),
      description: descVal.isNotEmpty ? descVal : null,
      location: rawLoc.isNotEmpty ? rawLoc : (rawSub.isNotEmpty ? rawSub : null),
      imageUrl: map['image_url'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      clanGroup: finalClanGroup,
      restrictedTharavads: restrictedList,
      tharavaduNumber: tharavaduNum,
      adminId: map['admin_id']?.toString() ?? map['adminId']?.toString(),
      adminName: map['admin_name']?.toString() ?? map['adminName']?.toString(),
      adminSelectedAt: map['admin_selected_at']?.toString() ?? map['adminSelectedAt']?.toString(),
    );
  }

  Clan copyWith({
    int? id,
    String? name,
    String? nameMl,
    String? nameEn,
    String? subName,
    String? type,
    String? groupName,
    String? description,
    String? location,
    String? imageUrl,
    bool? isActive,
    String? clanGroup,
    List<dynamic>? restrictedTharavads,
    int? tharavaduNumber,
    String? adminId,
    String? adminName,
    String? adminSelectedAt,
  }) {
    return Clan(
      id: id ?? this.id,
      name: name ?? _englishName,
      nameMl: nameMl ?? this.nameMl,
      nameEn: nameEn ?? this.nameEn,
      subName: subName ?? this.subName,
      type: type ?? this.type,
      groupName: groupName ?? this.groupName,
      description: description ?? this.description,
      location: location ?? this.location,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      clanGroup: clanGroup ?? this.clanGroup,
      restrictedTharavads: restrictedTharavads ?? this.restrictedTharavads,
      tharavaduNumber: tharavaduNumber ?? this.tharavaduNumber,
      adminId: adminId ?? this.adminId,
      adminName: adminName ?? this.adminName,
      adminSelectedAt: adminSelectedAt ?? this.adminSelectedAt,
    );
  }

  /// The tharavad family name
  String get tharavadName => name;

  /// The sub-tharavad family branch name (സബ് തറവാട് പേര്)
  String? get subTharavadName => subName.isNotEmpty ? subName.trim() : null;

  /// The location/house name from explicit field or trailing parentheses.
  String get extractedLocation {
    if (subName.isNotEmpty) return subName.trim();
    if (location != null && location!.trim().isNotEmpty) {
      return location!.trim();
    }
    final src = nameMl.isNotEmpty ? nameMl : _englishName;
    final match = RegExp(r'\(([^)]+)\)$').firstMatch(src);
    return match?.group(1)?.trim() ?? '';
  }

  /// പ്രൊഫൈൽ പേജിൽ തറവാട് കാണിക്കുന്ന ഭാഗത്ത് ഫുൾ നെയിം റിസോൾവ് ചെയ്യുന്ന ലോജിക്:
  String get fullClanName => subName.isNotEmpty && !nameMl.contains(subName)
      ? '$nameMl $subName'
      : nameMl;

  /// Formatted display name showing authoritative name with complete extension:
  String get displayName => fullClanName.isNotEmpty ? fullClanName : name;

  /// Formatted display label: delegates to displayName.
  String get displayLabel => displayName;

  /// Returns authoritative Malayalam display label for Tharavadu names.
  String getLabelForLocale([BuildContext? context]) {
    return displayLabel;
  }

  /// English-only display label for fallback/search indexing.
  String get displayLabelEn => nameEn.isNotEmpty ? nameEn.trim() : name;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Clan && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

class ClanPhotoSubmission {
  final String id;
  final int clanId;
  final String submitterId;
  final String photoUrl;
  final ClanPhotoStatus status;
  final DateTime submittedAt;
  final bool isProfilePhoto;
  final int likesCount;

  const ClanPhotoSubmission({
    required this.id,
    required this.clanId,
    required this.submitterId,
    required this.photoUrl,
    this.status = ClanPhotoStatus.pending,
    required this.submittedAt,
    this.isProfilePhoto = true,
    this.likesCount = 0,
  });

  ClanPhotoSubmission copyWith({
    ClanPhotoStatus? status,
    bool? isProfilePhoto,
    int? likesCount,
  }) {
    return ClanPhotoSubmission(
      id: id,
      clanId: clanId,
      submitterId: submitterId,
      photoUrl: photoUrl,
      status: status ?? this.status,
      submittedAt: submittedAt,
      isProfilePhoto: isProfilePhoto ?? this.isProfilePhoto,
      likesCount: likesCount ?? this.likesCount,
    );
  }
}
