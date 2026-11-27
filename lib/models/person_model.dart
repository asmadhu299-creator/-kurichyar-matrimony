import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/models/enums.dart';
import '../core/utils/photo_helper.dart';
import '../features/clan_feed/tharavadu_list.dart';

export '../core/models/enums.dart' show Gender, LineageGroup;

/// 👤 വ്യക്തിഗത വിവര മോഡൽ (User / Person Data Model)
/// ക്യുആർ സ്കാനിംഗിനും കുറിച്ച്യർ സമുദായ ബന്ധുത്വ പരിശോധനയ്ക്കും (Kinship Check) ഉപയോഗിക്കുന്നു.
class PersonModel {
  final String id;
  final String name;
  final String? photoUrl;
  final String tharavadu; // അഡ്മിൻ പാനലിൽ നൽകുന്ന തറവാട്ടുപേര്
  final String relationRole; // അച്ഛൻ, അമ്മ, ഞാൻ...

  // അനുബന്ധ ഫീൽഡുകൾ
  final String gender; // 'male' / 'female'
  final int? age;
  final String? phone;
  final String? fatherTharavadu;
  final String? moiety; // 'പന്തി' അല്ലെങ്കിൽ 'ബന്ധു'
  final String? subClan;
  final String? houseName;
  final String? location;
  final String? occupation;
  final String? education;
  final String? bio;
  final String? motherId;
  final String? fatherId;
  bool isLifetimePaid;
  final bool isTreeLinked;
  final bool isDeceased;
  final String? motherType; // 'biological' (സ്വന്തം അമ്മ) or 'step' (ഇളയമ്മ/രണ്ടാം ഭാര്യ)
  final DateTime? dateOfBirth;
  final String? birthYear; // ഉദ്ദേശ ജനന വർഷം (Approximate birth year)
  final String? relativeRank; // 'elder' (മൂത്തയാൾ), 'younger' (ഇളയയാൾ), 'none'
  final String? kinshipTitle; // കണക്കാക്കിയ ബന്ധുത്വ പദവി (വല്യച്ഛൻ, ചിറ്റപ്പൻ, മാമൻ...)
  final Map<String, dynamic> extraData;

  PersonModel({
    required this.id,
    required this.name,
    this.photoUrl,
    String? tharavadu,
    String? motherTharavadu,
    this.relationRole = '',
    this.gender = 'male',
    this.age,
    this.dateOfBirth,
    this.phone,
    this.fatherTharavadu,
    this.moiety,
    this.subClan,
    this.houseName,
    this.location,
    this.occupation,
    this.education,
    this.bio,
    this.motherId,
    this.fatherId,
    this.isLifetimePaid = false,
    this.isTreeLinked = false,
    this.isDeceased = false,
    this.motherType,
    dynamic birthYear,
    this.relativeRank,
    this.kinshipTitle,
    this.extraData = const {},
  })  : birthYear = birthYear?.toString(),
        tharavadu = tharavadu ?? motherTharavadu ?? 'തറവാട് ലഭ്യമല്ല';

  /// മാതൃ തറവാട് (tharavadu പ്രോപ്പർട്ടിയുടെ തന്നെ അപരനാമം)
  String get motherTharavadu => tharavadu;

  /// ഫോൺ നമ്പർ (phone പ്രോപ്പർട്ടിയുടെ തന്നെ അപരനാമം)
  String? get phoneNumber => phone;

  /// നിർണ്ണയിക്കപ്പെട്ട പ്രായം (Effective Age)
  int? get effectiveAge {
    if (age != null && age! > 0) return age;
    if (dateOfBirth != null) {
      final now = DateTime.now();
      int a = now.year - dateOfBirth!.year;
      if (now.month < dateOfBirth!.month || (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
        a--;
      }
      return a;
    }
    if (birthYear != null) {
      final y = int.tryParse(birthYear!.trim());
      if (y != null && y > 1900 && y <= DateTime.now().year) {
        return DateTime.now().year - y;
      }
    }
    return null;
  }

  /// നിർണ്ണയിക്കപ്പെട്ട ജനന വർഷം (Effective Birth Year)
  int? get effectiveBirthYear {
    if (dateOfBirth != null) return dateOfBirth!.year;
    if (birthYear != null) {
      final y = int.tryParse(birthYear!.trim());
      if (y != null && y > 1900) return y;
    }
    if (age != null && age! > 0) {
      return DateTime.now().year - age!;
    }
    return null;
  }

  /// പുരുഷനാണോ എന്ന് പരിശോധിക്കുന്നു
  bool get isMale =>
      gender.toLowerCase() == 'male' ||
      gender.toLowerCase() == 'm' ||
      gender == 'ആൺ' ||
      gender == 'പുരുഷൻ';

  /// സ്ത്രീയാണോ എന്ന് പരിശോധിക്കുന്നു
  bool get isFemale => !isMale;

  /// മലയാളത്തിലുള്ള ലിംഗ നാമം
  String get genderMalayalam => isMale ? 'വരൻ (പുരുഷൻ)' : 'വധു (സ്ത്രീ)';

  /// പ്രാഥമിക തറവാട് പേര്
  String get primaryTharavadu =>
      tharavadu.trim().isNotEmpty ? tharavadu.trim() : 'ലഭ്യമല്ല';

  /// പ്രദർശിപ്പിക്കേണ്ട വംശ ശാഖ (Moiety)
  String get displayMoiety {
    if (moiety != null && moiety!.trim().isNotEmpty) {
      return moiety!.trim();
    }
    return '';
  }

  /// 🌿 വംശ ശാഖ / മൊയ്‌റ്റി (Lineage Group: panthi / bandhu)
  /// ഫാമിലി ട്രീ വിവരങ്ങൾ അപൂർണ്ണമാണെങ്കിലോ തറവാട് ലഭ്യമല്ലെങ്കിലോ null നൽകുന്നു
  LineageGroup? get lineage {
    if (moiety != null && moiety!.trim().isNotEmpty) {
      if (moiety!.contains('പന്തി')) return LineageGroup.panthi;
      if (moiety!.contains('ബന്ധു')) return LineageGroup.bandhu;
    }
    if (tharavadu.isNotEmpty && tharavadu != 'തറവാട് ലഭ്യമല്ല') {
      return tharavadu.hashCode.abs() % 2 == 0
          ? LineageGroup.panthi
          : LineageGroup.bandhu;
    }
    return null;
  }

  /// Map-ൽ നിന്നും Document ID-യിൽ നിന്നും ഒബ്ജക്റ്റ് നിർമ്മിക്കുന്നു
  factory PersonModel.fromMap(Map<String, dynamic> data, [String? docId]) {
    final rawDocId = docId ?? data['id'] ?? data['uid'] ?? data['user_id'] ?? '';
    final rawName = data['name'] ??
        data['full_name'] ??
        data['fullName'] ??
        data['display_name'] ??
        '';
    final safePhoto = getSafePhotoUrl(data);
    final rawPhoto = safePhoto.isNotEmpty
        ? safePhoto
        : (data['photo_url'] ??
            data['profile_image_url'] ??
            data['photoUrl'] ??
            data['image_url'] ??
            data['imageUrl'] ??
            data['profile_photo'] ??
            data['profilePhoto'] ??
            data['profile_image'] ??
            data['profileImage'] ??
            data['profile_picture'] ??
            data['profilePicture'] ??
            data['avatar'] ??
            data['avatar_url'] ??
            data['avatarUrl'])
        ?.toString();

    // അഡ്മിൻ പാനലിൽ സേവ് ചെയ്യുന്ന അതേ കീ തന്നെ ഇവിടെ കൊടുക്കുക
    var rawTharavadu = data['tharavadu'] ??
        data['family_house_name'] ??
        data['mother_tharavadu'] ??
        data['motherTharavadu'] ??
        data['mothers_tarawad'] ??
        data['mother_clan'] ??
        data['mother_tharavad'] ??
        '';
    if (rawTharavadu.toString().trim().isEmpty || rawTharavadu == 'തറവാട് ലഭ്യമല്ല') {
      final mId = int.tryParse((data['mother_clan_id'] ?? data['motherClanId'] ?? data['mother_tharavadu_id'])?.toString() ?? '');
      if (mId != null && mId > 0) {
        final c = getClanById(mId);
        if (c != null) rawTharavadu = c.displayLabel;
      }
    }
    if (rawTharavadu.toString().trim().isEmpty) {
      rawTharavadu = 'തറവാട് ലഭ്യമല്ല';
    }

    final rawRole = data['relation_role'] ??
        data['relationRole'] ??
        data['role'] ??
        '';

    final rawGender = (data['gender'] ?? data['sex'] ?? 'male').toString();

    var dadTharavadu = (data['father_tharavadu'] ??
            data['fatherTharavadu'] ??
            data['fathers_tarawad'] ??
            data['father_clan'] ??
            data['father_tharavad'] ??
            data['bandhu_tharavadu'])
        ?.toString();
    if (dadTharavadu == null || dadTharavadu.trim().isEmpty) {
      final fId = int.tryParse((data['father_clan_id'] ?? data['fatherClanId'] ?? data['father_tharavadu_id'])?.toString() ?? '');
      if (fId != null && fId > 0) {
        final c = getClanById(fId);
        if (c != null) dadTharavadu = c.displayLabel;
      }
    }

    final mGroup = (data['moiety'] ??
            data['clanGroup'] ??
            data['group_name'] ??
            data['clan_group'])
        ?.toString();

    DateTime? parsedDob;
    final rawDob = data['date_of_birth'] ??
        data['dob'] ??
        data['dateOfBirth'] ??
        data['birth_date'] ??
        data['birthDate'];
    if (rawDob != null) {
      if (rawDob is Timestamp) {
        parsedDob = rawDob.toDate();
      } else if (rawDob is DateTime) {
        parsedDob = rawDob;
      } else if (rawDob is String && rawDob.trim().isNotEmpty) {
        parsedDob = DateTime.tryParse(rawDob.trim());
      }
    }

    int? parsedAge;
    if (data['age'] != null) {
      parsedAge = int.tryParse(data['age'].toString());
    }
    if (parsedAge == null && parsedDob != null) {
      final now = DateTime.now();
      parsedAge = now.year - parsedDob.year;
      if (now.month < parsedDob.month || (now.month == parsedDob.month && now.day < parsedDob.day)) {
        parsedAge--;
      }
    }

    String? parsedBirthYear = (data['birth_year'] ?? data['approx_birth_year'] ?? data['birthYear'])?.toString();
    if (parsedBirthYear == null && parsedDob != null) {
      parsedBirthYear = parsedDob.year.toString();
    } else if (parsedBirthYear == null && parsedAge != null && parsedAge > 0) {
      parsedBirthYear = (DateTime.now().year - parsedAge).toString();
    }
    if (parsedAge == null && parsedBirthYear != null) {
      final y = int.tryParse(parsedBirthYear);
      if (y != null && y > 1900 && y <= DateTime.now().year) {
        parsedAge = DateTime.now().year - y;
      }
    }

    return PersonModel(
      id: rawDocId.toString(),
      name: rawName.toString(),
      photoUrl: rawPhoto?.toString(),
      tharavadu: rawTharavadu.toString(),
      relationRole: rawRole.toString(),
      gender: rawGender,
      age: parsedAge,
      dateOfBirth: parsedDob,
      phone: (data['phone'] ?? data['mobile_number'])?.toString(),
      fatherTharavadu: dadTharavadu != null && dadTharavadu.trim().isNotEmpty ? dadTharavadu.trim() : null,
      moiety: mGroup != null && mGroup.trim().isNotEmpty ? mGroup.trim() : null,
      subClan: (data['sub_clan'] ?? data['subClan'] ?? data['sub_name'])?.toString(),
      houseName: (data['house_name'] ?? data['houseName'])?.toString(),
      location: (data['location'] ?? data['district'] ?? data['place'])?.toString(),
      occupation: (data['occupation'] ?? data['job'])?.toString(),
      education: data['education']?.toString(),
      bio: data['bio']?.toString(),
      motherId: (data['mother_id'] ?? data['motherUid'])?.toString(),
      fatherId: (data['father_id'] ?? data['fatherUid'])?.toString(),
      isLifetimePaid: data['is_lifetime_paid'] == true ||
          data['is_paid'] == true ||
          data['paid'] == true,
      isTreeLinked: data['is_tree_linked'] == true ||
          data['isTreeLinked'] == true ||
          (data['mother_id'] != null && data['mother_id'].toString().isNotEmpty) ||
          (data['father_id'] != null && data['father_id'].toString().isNotEmpty),
      isDeceased: data['is_deceased'] == true ||
          data['isDeceased'] == true ||
          data['deceased'] == true,
      motherType: (data['mother_type'] ?? data['motherType'])?.toString(),
      birthYear: parsedBirthYear,
      relativeRank: (data['relative_rank'] ?? data['older_younger'])?.toString(),
      kinshipTitle: (data['kinship_title'] ?? data['computed_kinship'])?.toString(),
      extraData: data,
    );
  }

  /// JSON-ൽ നിന്ന് ഒബ്ജക്റ്റ് നിർമ്മിക്കുന്നു
  factory PersonModel.fromJson(Map<String, dynamic> json) =>
      PersonModel.fromMap(json);

  /// Firestore DocumentSnapshot-ൽ നിന്ന് ഒബ്ജക്റ്റ് നിർമ്മിക്കുന്നു
  factory PersonModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return PersonModel.fromMap(data, doc.id);
  }

  /// 📷 QR കോഡ് സ്കാൻ സ്ട്രിംഗിൽ നിന്ന് ഒബ്ജക്റ്റ് നിർമ്മിക്കുന്നു
  factory PersonModel.fromQrString(String qrString) {
    final trimmed = qrString.trim();

    // 1. JSON ഫോർമാറ്റ് ആണെങ്കിൽ
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed) as Map<String, dynamic>;
        return PersonModel.fromMap(decoded);
      } catch (_) {}
    }

    // 2. KM_MEMBER:id:phone:tharavadu:gender:name[:age:dob] ഫോർമാറ്റ്
    if (trimmed.startsWith('KM_MEMBER:')) {
      final parts = trimmed.split(':');
      final uid = parts.length > 1 ? parts[1] : '';
      final phone = parts.length > 2 ? parts[2] : null;
      final tharavadu = parts.length > 3 ? parts[3] : '';
      final gender = parts.length > 4 ? parts[4] : 'male';
      final name = parts.length > 5 ? parts[5] : 'അംഗം';
      final ageStr = parts.length > 6 ? parts[6] : null;
      final dobStr = parts.length > 7 ? parts[7] : null;

      int? parsedAge = int.tryParse(ageStr ?? '');
      DateTime? parsedDob = dobStr != null ? DateTime.tryParse(dobStr) : null;
      String? parsedBirthYear;
      if (parsedDob != null) {
        parsedBirthYear = parsedDob.year.toString();
        parsedAge ??= DateTime.now().year - parsedDob.year;
      } else if (parsedAge != null && parsedAge > 0) {
        parsedBirthYear = (DateTime.now().year - parsedAge).toString();
      }

      return PersonModel(
        id: uid,
        name: name.isNotEmpty ? name : 'അംഗം',
        gender: gender,
        phone: phone,
        tharavadu: tharavadu,
        motherTharavadu: tharavadu,
        age: parsedAge,
        dateOfBirth: parsedDob,
        birthYear: parsedBirthYear,
      );
    }

    // 3. സാധാരണ UID അല്ലെങ്കിൽ ഫോൺ നമ്പർ ആണെങ്കിൽ
    return PersonModel(
      id: trimmed,
      name: 'അംഗം ($trimmed)',
      gender: 'male',
      tharavadu: '',
      motherTharavadu: '',
    );
  }

  /// UserProfile മോഡലിൽ നിന്ന് നിർമ്മിക്കുന്നു (Interoperability)
  factory PersonModel.fromUserProfile(dynamic profile) {
    if (profile == null) {
      return PersonModel(id: '', name: 'അജ്ഞാതൻ', gender: 'male', motherTharavadu: '');
    }
    try {
      final id = profile.id?.toString() ?? '';
      final name = profile.name?.toString() ?? 'അംഗം';
      final genderStr = profile.gender?.toString().split('.').last ?? 'male';
      final photo = profile.photoUrl?.toString();
      var momTharavad = (profile.motherTharavadu ?? profile.mothersTarawad ?? profile.clan ?? '')?.toString() ?? '';
      var dadTharavad = (profile.fatherTharavadu ?? profile.fathersTarawad ?? '')?.toString();
      if (momTharavad.isEmpty && profile.motherClanId != null && profile.motherClanId > 0) {
        momTharavad = getClanById(profile.motherClanId)?.displayName ?? '';
      }
      if ((dadTharavad == null || dadTharavad.isEmpty) && profile.fatherClanId != null && profile.fatherClanId > 0) {
        dadTharavad = getClanById(profile.fatherClanId)?.displayName;
      }
      final ageVal = profile.age is int ? profile.age as int : null;

      return PersonModel(
        id: id,
        name: name,
        gender: genderStr,
        age: ageVal,
        photoUrl: photo,
        motherTharavadu: momTharavad,
        fatherTharavadu: dadTharavad,
      );
    } catch (_) {
      return PersonModel(
        id: profile.toString(),
        name: 'കുടുംബാംഗം',
        gender: 'male',
        motherTharavadu: '',
      );
    }
  }

  /// Map ആക്കി മാറ്റുന്നു
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'photo_url': photoUrl,
      'photoUrl': photoUrl,
      'profile_image': photoUrl,
      'profileImage': photoUrl,
      'profile_photo': photoUrl,
      'profilePhoto': photoUrl,
      'image_url': photoUrl,
      'imageUrl': photoUrl,
      'avatar': photoUrl,
      'tharavadu': tharavadu,
      'relation_role': relationRole,
      'gender': gender,
      'age': age,
      'date_of_birth': dateOfBirth?.toIso8601String(),
      'phone': phone,
      'mother_tharavadu': motherTharavadu,
      'father_tharavadu': fatherTharavadu,
      'moiety': moiety,
      'sub_clan': subClan,
      'house_name': houseName,
      'location': location,
      'occupation': occupation,
      'education': education,
      'bio': bio,
      'mother_id': motherId,
      'father_id': fatherId,
      'is_lifetime_paid': isLifetimePaid,
      'is_tree_linked': isTreeLinked,
      'is_deceased': isDeceased,
      'isDeceased': isDeceased,
      'mother_type': motherType,
      'motherType': motherType,
      'birth_year': birthYear,
      'approx_birth_year': birthYear,
      'relative_rank': relativeRank,
      'kinship_title': kinshipTitle,
      ...extraData,
    };
  }

  /// JSON സ്ട്രിംഗാക്കി മാറ്റുന്നു
  String toJson() => jsonEncode(toMap());

  /// കോപ്പി വിത്ത് മെത്തേഡ്
  PersonModel copyWith({
    String? id,
    String? name,
    String? photoUrl,
    String? tharavadu,
    String? relationRole,
    String? gender,
    int? age,
    DateTime? dateOfBirth,
    String? phone,
    String? motherTharavadu,
    String? fatherTharavadu,
    String? moiety,
    String? subClan,
    String? houseName,
    String? location,
    String? occupation,
    String? education,
    String? bio,
    String? motherId,
    String? fatherId,
    bool? isLifetimePaid,
    bool? isTreeLinked,
    bool? isDeceased,
    String? motherType,
    dynamic birthYear,
    String? relativeRank,
    String? kinshipTitle,
    Map<String, dynamic>? extraData,
  }) {
    return PersonModel(
      id: id ?? this.id,
      name: name ?? this.name,
      photoUrl: photoUrl ?? this.photoUrl,
      tharavadu: tharavadu ?? motherTharavadu ?? this.tharavadu,
      relationRole: relationRole ?? this.relationRole,
      gender: gender ?? this.gender,
      age: age ?? this.age,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      phone: phone ?? this.phone,
      fatherTharavadu: fatherTharavadu ?? this.fatherTharavadu,
      moiety: moiety ?? this.moiety,
      subClan: subClan ?? this.subClan,
      houseName: houseName ?? this.houseName,
      location: location ?? this.location,
      occupation: occupation ?? this.occupation,
      education: education ?? this.education,
      bio: bio ?? this.bio,
      motherId: motherId ?? this.motherId,
      fatherId: fatherId ?? this.fatherId,
      isLifetimePaid: isLifetimePaid ?? this.isLifetimePaid,
      isTreeLinked: isTreeLinked ?? this.isTreeLinked,
      isDeceased: isDeceased ?? this.isDeceased,
      motherType: motherType ?? this.motherType,
      birthYear: birthYear != null ? birthYear.toString() : this.birthYear,
      relativeRank: relativeRank ?? this.relativeRank,
      kinshipTitle: kinshipTitle ?? this.kinshipTitle,
      extraData: extraData ?? this.extraData,
    );
  }

  /// PersonNode ലേക്ക് പരിവർത്തനം ചെയ്യുന്നു
  PersonNode toPersonNode({int generationLevel = 2, DateTime? dateOfBirth}) {
    return PersonNode.fromPersonModel(
      this,
      generationLevel: generationLevel,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    );
  }
}

/// 🌳 കുറിച്ച്യർ വംശ തലമുറ നോഡ് (Person Node for Kinship & Generational Hierarchy)
class PersonNode {
  final String id;
  final String name;
  final Gender gender;
  final DateTime dateOfBirth;
  final LineageGroup lineage;
  final int generationLevel; // Root = 0, Parents = 1, User = 2, Children = 3 etc.
  final bool isDeceased;

  PersonNode({
    required this.id,
    required this.name,
    required this.gender,
    required this.dateOfBirth,
    required this.lineage,
    required this.generationLevel,
    this.isDeceased = false,
  });

  /// PersonModel-ൽ നിന്ന് PersonNode നിർമ്മിക്കുന്നു
  factory PersonNode.fromPersonModel(
    PersonModel person, {
    int generationLevel = 2,
    DateTime? dateOfBirth,
  }) {
    final isMale = person.isMale;
    final gender = isMale ? Gender.male : Gender.female;

    final lineageStr = (person.moiety ?? '').toLowerCase();
    final isPanthi = lineageStr.contains('പന്തി') ||
        lineageStr.contains('panthi') ||
        lineageStr.contains('pandi');
    final lineage = isPanthi ? LineageGroup.panthi : LineageGroup.bandhu;

    final dob = dateOfBirth ??
        person.dateOfBirth ??
        (person.age != null
            ? DateTime(DateTime.now().year - person.age!, 1, 1)
            : (person.effectiveBirthYear != null
                ? DateTime(person.effectiveBirthYear!, 1, 1)
                : DateTime(2000, 1, 1)));

    return PersonNode(
      id: person.id,
      name: person.name.isNotEmpty ? person.name : 'അംഗം',
      gender: gender,
      dateOfBirth: dob,
      lineage: lineage,
      generationLevel: generationLevel,
      isDeceased: person.isDeceased,
    );
  }

  /// Map-ൽ നിന്ന് നിർമ്മിക്കുന്നു
  factory PersonNode.fromMap(Map<String, dynamic> map, {String defaultId = 'id'}) {
    final rawGender = (map['gender'] ?? map['sex'] ?? 'male').toString().toLowerCase();
    final isMale = rawGender == 'male' || rawGender == 'm' || rawGender == 'പുരുഷൻ';
    final gender = isMale ? Gender.male : Gender.female;

    final rawLineage = (map['lineage'] ?? map['moiety'] ?? map['clanGroup'] ?? '').toString().toLowerCase();
    final isPanthi = rawLineage.contains('panthi') || rawLineage.contains('pandi') || rawLineage.contains('പന്തി');
    final lineage = isPanthi ? LineageGroup.panthi : LineageGroup.bandhu;

    DateTime dob = DateTime(2000, 1, 1);
    if (map['dateOfBirth'] is DateTime) {
      dob = map['dateOfBirth'] as DateTime;
    } else if (map['dateOfBirth'] != null) {
      final s = map['dateOfBirth'].toString().trim();
      final dateOnly = s.contains('T')
          ? s.split('T')[0]
          : (s.contains(' ') ? s.split(' ')[0] : s);
      dob = DateTime.tryParse(dateOnly) ??
          DateTime.tryParse(s) ??
          DateTime(2000, 1, 1);
    } else if (map['age'] != null) {
      final age = int.tryParse(map['age'].toString()) ?? 25;
      dob = DateTime.now().subtract(Duration(days: age * 365));
    }

    final genLevel = int.tryParse(map['generationLevel']?.toString() ?? '2') ?? 2;
    final isDeceased = map['isDeceased'] == true ||
        map['is_deceased'] == true ||
        map['deceased'] == true;

    return PersonNode(
      id: (map['id'] ?? map['uid'] ?? defaultId).toString(),
      name: (map['name'] ?? map['fullName'] ?? 'അംഗം').toString(),
      gender: gender,
      dateOfBirth: dob,
      lineage: lineage,
      generationLevel: genLevel,
      isDeceased: isDeceased,
    );
  }

  Map<String, dynamic> toMap() {
    final y = dateOfBirth.year.toString().padLeft(4, '0');
    final m = dateOfBirth.month.toString().padLeft(2, '0');
    final d = dateOfBirth.day.toString().padLeft(2, '0');
    final formattedDob = '$y-$m-$d';
    return {
      'id': id,
      'name': name,
      'gender': gender.name,
      'dateOfBirth': formattedDob,
      'dob': formattedDob,
      'lineage': lineage.name,
      'generationLevel': generationLevel,
      'isDeceased': isDeceased,
      'is_deceased': isDeceased,
    };
  }

  PersonNode copyWith({
    String? id,
    String? name,
    Gender? gender,
    DateTime? dateOfBirth,
    LineageGroup? lineage,
    int? generationLevel,
    bool? isDeceased,
  }) {
    return PersonNode(
      id: id ?? this.id,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      lineage: lineage ?? this.lineage,
      generationLevel: generationLevel ?? this.generationLevel,
      isDeceased: isDeceased ?? this.isDeceased,
    );
  }
}
