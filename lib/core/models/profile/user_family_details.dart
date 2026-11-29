import 'user_profile_parse_helpers.dart';

class UserFamilyDetails {
  final String? fatherName;
  final String? motherName;
  final String? spouseName;
  final bool isFatherDeceased;
  final bool isMotherDeceased;
  final String? houseName;
  final String region;
  final String? guardianPhone;
  final String? publicDisplayNumber;
  final int childrenCount;
  final List<Map<String, dynamic>> childrenDetails;
  final bool hasChildren;
  final bool readyToAcceptChildren;
  final String? acceptChildrenStatus;
  final String? adoptionPreference;
  final String? groomStayWifeHouse;
  final String? brideHusbandStayHome;
  final String? firstMarriageOpenToRemarriage;
  final String? firstMarriageAdoptChildren;
  final String? firstMarriageMaxChildren;
  final String? residencePreference;
  final String? parentCarePreference;
  final String? profileFor;
  final String? timeline;
  final bool willingToStayAtBrideHome;
  final bool filterByBrideHomeWillingness;
  final bool prefRelocateToBrideHome;

  // Preferences & Habits
  final int prefAgeMin;
  final int prefAgeMax;
  final String? prefDistrict;
  final String? prefHabits;
  final bool? prefJointFamily;
  final bool? prefRelocate;
  final bool? prefManageJobFamily;
  final bool? prefDirectTalk;
  final bool? prefNuclearFamily;
  final bool? prefShareFinances;
  final bool? prefNightShift;
  final bool? prefConsultDecisions;
  final bool? prefDiscloseDebts;
  final bool? prefTravelSocialize;
  final String? prefLocation;

  // Physical & Health
  final String? height;
  final String? weight;
  final int? heightCm;
  final int? weightKg;
  final String? bloodGroup;
  final String physicalStatus;
  final String? smokingHabit;
  final String? drinkingHabit;
  final String? confidentialPhotoUrl;
  final bool adminOnlyMediator;

  // Address & Region Details
  final String? district;
  final String? taluk;
  final String? panchayath;
  final String? postOffice;
  final String? pincode;

  // Cultural & Language
  final String? motherTongue;
  final List<String> languagesKnown;
  final List<String> coreValues;

  // Children breakdown
  final int boysCount;
  final int girlsCount;

  // GPS & Location Coordinates
  final double? homeLat;
  final double? homeLng;
  final String? digipin;

  const UserFamilyDetails({
    this.fatherName,
    this.motherName,
    this.spouseName,
    this.isFatherDeceased = false,
    this.isMotherDeceased = false,
    this.houseName,
    this.region = '',
    this.guardianPhone,
    this.publicDisplayNumber,
    this.childrenCount = 0,
    this.childrenDetails = const [],
    this.hasChildren = false,
    this.readyToAcceptChildren = false,
    this.acceptChildrenStatus,
    this.adoptionPreference,
    this.groomStayWifeHouse,
    this.brideHusbandStayHome,
    this.firstMarriageOpenToRemarriage,
    this.firstMarriageAdoptChildren,
    this.firstMarriageMaxChildren,
    this.residencePreference,
    this.parentCarePreference,
    this.profileFor,
    this.timeline,
    this.willingToStayAtBrideHome = false,
    this.filterByBrideHomeWillingness = false,
    this.prefRelocateToBrideHome = false,
    this.prefAgeMin = 20,
    this.prefAgeMax = 50,
    this.prefDistrict,
    this.prefHabits,
    this.prefJointFamily,
    this.prefRelocate,
    this.prefManageJobFamily,
    this.prefDirectTalk,
    this.prefNuclearFamily,
    this.prefShareFinances,
    this.prefNightShift,
    this.prefConsultDecisions,
    this.prefDiscloseDebts,
    this.prefTravelSocialize,
    this.prefLocation,
    this.height,
    this.weight,
    this.heightCm,
    this.weightKg,
    this.bloodGroup,
    this.physicalStatus = 'Normal / Fit',
    this.smokingHabit,
    this.drinkingHabit,
    this.confidentialPhotoUrl,
    this.adminOnlyMediator = false,
    this.district,
    this.taluk,
    this.panchayath,
    this.postOffice,
    this.pincode,
    this.motherTongue,
    this.languagesKnown = const [],
    this.coreValues = const [],
    this.boysCount = 0,
    this.girlsCount = 0,
    this.homeLat,
    this.homeLng,
    this.digipin,
  });

  factory UserFamilyDetails.fromMap(Map<String, dynamic> row) {
    int parseInt(dynamic val, [int fallback = 0]) =>
        val is int ? val : int.tryParse(val?.toString() ?? '') ?? fallback;

    List<String> parseList(dynamic v) {
      if (v is List) {
        return v.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
      }
      if (v is String && v.trim().isNotEmpty) {
        return v.split(',').map((e) => e.trim()).where((s) => s.isNotEmpty).toList();
      }
      return const [];
    }

    final parsedBoys = parseInt(row['boys_count'] ?? row['boysCount']);
    final parsedGirls = parseInt(row['girls_count'] ?? row['girlsCount']);
    final parsedTotalChildren = parseInt(row['children_count'] ?? row['childrenCount']);
    final effectiveChildrenCount = parsedTotalChildren > 0
        ? parsedTotalChildren
        : (parsedBoys + parsedGirls);

    return UserFamilyDetails(
      fatherName: row['father_name']?.toString() ?? row['fatherName']?.toString(),
      motherName: row['mother_name']?.toString() ?? row['motherName']?.toString(),
      spouseName: row['spouse_name']?.toString() ?? row['spouseName']?.toString() ?? row['wife_name']?.toString() ?? row['husband_name']?.toString(),
      isFatherDeceased: row['is_father_deceased'] == true || row['is_father_deceased']?.toString().toLowerCase() == 'true',
      isMotherDeceased: row['is_mother_deceased'] == true || row['is_mother_deceased']?.toString().toLowerCase() == 'true',
      houseName: row['house_name']?.toString() ??
          row['houseName']?.toString() ??
          row['family_house_name']?.toString(),
      region: row['region']?.toString() ?? row['location']?.toString() ?? '',
      guardianPhone: row['guardian_phone']?.toString() ?? row['guardianPhone']?.toString(),
      publicDisplayNumber: row['public_display_number']?.toString() ?? row['publicDisplayNumber']?.toString(),
      childrenCount: effectiveChildrenCount,
      childrenDetails: (row['children_details'] is List)
          ? (row['children_details'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : ((row['childrenDetails'] is List)
              ? (row['childrenDetails'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
              : const []),
      hasChildren: row['has_children'] == true || row['has_children']?.toString().toLowerCase() == 'true',
      readyToAcceptChildren: row['ready_to_accept_children'] == true || row['ready_to_accept_children']?.toString().toLowerCase() == 'true',
      acceptChildrenStatus: row['accept_children_status']?.toString() ?? row['acceptChildrenStatus']?.toString(),
      adoptionPreference: row['adoption_preference']?.toString() ?? row['adoptionPreference']?.toString(),
      groomStayWifeHouse: row['groom_stay_wife_house']?.toString() ?? row['groom_staying_at_wifes_house_preference']?.toString(),
      brideHusbandStayHome: row['bride_husband_stay_home']?.toString() ?? row['bride_husband_staying_at_home_preference']?.toString(),
      firstMarriageOpenToRemarriage: row['first_marriage_open_to_remarriage']?.toString() ??
          row['first_marriage_open_to_remarriage_preference']?.toString() ??
          row['willing_marry_remarriage']?.toString(),
      firstMarriageAdoptChildren: row['first_marriage_adopt_children']?.toString() ??
          row['first_marriage_adopt_children_preference']?.toString(),
      firstMarriageMaxChildren: row['first_marriage_max_children']?.toString() ??
          row['first_marriage_max_children_count']?.toString(),
      residencePreference: row['residence_preference']?.toString() ?? row['residencePreference']?.toString(),
      parentCarePreference: row['parent_care_preference']?.toString() ?? row['parentCarePreference']?.toString(),
      profileFor: row['profile_for']?.toString() ?? row['profileFor']?.toString(),
      timeline: row['timeline']?.toString() ?? row['marriage_timeline']?.toString(),
      willingToStayAtBrideHome: row['willing_to_stay_at_bride_home'] == true || row['willing_to_stay_at_bride_home']?.toString().toLowerCase() == 'true',
      filterByBrideHomeWillingness: row['filter_by_bride_home_willingness'] == true || row['filter_by_bride_home_willingness']?.toString().toLowerCase() == 'true',
      prefRelocateToBrideHome: row['pref_relocate_to_bride_home'] == true || row['pref_relocate_to_bride_home']?.toString().toLowerCase() == 'true',
      prefAgeMin: parseInt(row['pref_age_min'] ?? row['prefAgeMin'], 20),
      prefAgeMax: parseInt(row['pref_age_max'] ?? row['prefAgeMax'], 50),
      prefDistrict: row['pref_district']?.toString() ?? row['prefDistrict']?.toString(),
      prefHabits: row['pref_habits']?.toString() ?? row['prefHabits']?.toString(),
      prefJointFamily: UserProfileParseHelpers.parseNullableBool(row['pref_joint_family'] ?? row['prefJointFamily']),
      prefRelocate: UserProfileParseHelpers.parseNullableBool(row['pref_relocate'] ?? row['prefRelocate']),
      prefManageJobFamily: UserProfileParseHelpers.parseNullableBool(row['pref_manage_job_family'] ?? row['prefManageJobFamily']),
      prefDirectTalk: UserProfileParseHelpers.parseNullableBool(row['pref_direct_talk'] ?? row['prefDirectTalk']),
      prefNuclearFamily: UserProfileParseHelpers.parseNullableBool(row['pref_nuclear_family'] ?? row['prefNuclearFamily']),
      prefShareFinances: UserProfileParseHelpers.parseNullableBool(row['pref_share_finances'] ?? row['prefShareFinances']),
      prefNightShift: UserProfileParseHelpers.parseNullableBool(row['pref_night_shift'] ?? row['prefNightShift']),
      prefConsultDecisions: UserProfileParseHelpers.parseNullableBool(row['pref_consult_decisions'] ?? row['prefConsultDecisions']),
      prefDiscloseDebts: UserProfileParseHelpers.parseNullableBool(row['pref_disclose_debts'] ?? row['prefDiscloseDebts']),
      prefTravelSocialize: UserProfileParseHelpers.parseNullableBool(row['pref_travel_socialize'] ?? row['prefTravelSocialize']),
      prefLocation: row['pref_location']?.toString() ?? row['prefLocation']?.toString(),
      height: row['height']?.toString() ?? row['height_cm']?.toString() ?? row['heightCm']?.toString(),
      weight: row['weight']?.toString() ?? row['weight_kg']?.toString() ?? row['weightKg']?.toString(),
      heightCm: row['height_cm'] != null ? parseInt(row['height_cm']) : (row['heightCm'] != null ? parseInt(row['heightCm']) : (row['height'] != null ? int.tryParse(row['height'].toString().replaceAll(RegExp(r'[^0-9]'), '')) : null)),
      weightKg: row['weight_kg'] != null ? parseInt(row['weight_kg']) : (row['weightKg'] != null ? parseInt(row['weightKg']) : (row['weight'] != null ? int.tryParse(row['weight'].toString().replaceAll(RegExp(r'[^0-9]'), '')) : null)),
      bloodGroup: row['blood_group']?.toString() ?? row['bloodGroup']?.toString(),
      physicalStatus: (row['physical_status'] ?? row['physicalStatus'] ?? 'Normal / Fit').toString(),
      smokingHabit: row['smoking_habit']?.toString() ?? row['smokingHabit']?.toString(),
      drinkingHabit: row['drinking_habit']?.toString() ?? row['drinkingHabit']?.toString(),
      confidentialPhotoUrl: row['confidential_photo_url']?.toString() ?? row['confidentialPhotoUrl']?.toString(),
      adminOnlyMediator: row['admin_only_mediator'] == true,
      district: row['district']?.toString() ?? row['native_district']?.toString(),
      taluk: row['taluk']?.toString(),
      panchayath: row['panchayath']?.toString() ?? row['grama_panchayath']?.toString(),
      postOffice: row['post_office']?.toString() ?? row['postOffice']?.toString(),
      pincode: row['pincode']?.toString(),
      motherTongue: row['mother_tongue']?.toString() ?? row['motherTongue']?.toString(),
      languagesKnown: parseList(row['languages_known'] ?? row['languagesKnown']),
      coreValues: parseList(row['core_values'] ?? row['coreValues']),
      boysCount: parsedBoys,
      girlsCount: parsedGirls,
      homeLat: row['home_lat'] != null
          ? double.tryParse(row['home_lat'].toString())
          : (row['homeLat'] != null
              ? double.tryParse(row['homeLat'].toString())
              : (row['latitude'] != null
                  ? double.tryParse(row['latitude'].toString())
                  : (row['lat'] != null ? double.tryParse(row['lat'].toString()) : null))),
      homeLng: row['home_lng'] != null
          ? double.tryParse(row['home_lng'].toString())
          : (row['homeLng'] != null
              ? double.tryParse(row['homeLng'].toString())
              : (row['longitude'] != null
                  ? double.tryParse(row['longitude'].toString())
                  : (row['lng'] != null ? double.tryParse(row['lng'].toString()) : null))),
      digipin: row['digipin']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'father_name': fatherName,
      'mother_name': motherName,
      'spouse_name': spouseName,
      'is_father_deceased': isFatherDeceased,
      'is_mother_deceased': isMotherDeceased,
      'house_name': houseName,
      'region': region,
      'guardian_phone': guardianPhone,
      'public_display_number': publicDisplayNumber,
      'children_count': childrenCount,
      'children_details': childrenDetails,
      'has_children': hasChildren,
      'ready_to_accept_children': readyToAcceptChildren,
      'accept_children_status': acceptChildrenStatus,
      'adoption_preference': adoptionPreference,
      'groom_stay_wife_house': groomStayWifeHouse,
      'bride_husband_stay_home': brideHusbandStayHome,
      'first_marriage_open_to_remarriage': firstMarriageOpenToRemarriage,
      'first_marriage_adopt_children': firstMarriageAdoptChildren,
      'first_marriage_max_children': firstMarriageMaxChildren,
      'residence_preference': residencePreference,
      'parent_care_preference': parentCarePreference,
      'profile_for': profileFor,
      'timeline': timeline,
      'willing_to_stay_at_bride_home': willingToStayAtBrideHome,
      'filter_by_bride_home_willingness': filterByBrideHomeWillingness,
      'pref_relocate_to_bride_home': prefRelocateToBrideHome,
      'pref_age_min': prefAgeMin,
      'pref_age_max': prefAgeMax,
      'pref_district': prefDistrict,
      'pref_habits': prefHabits,
      'pref_joint_family': prefJointFamily,
      'pref_relocate': prefRelocate,
      'pref_manage_job_family': prefManageJobFamily,
      'pref_direct_talk': prefDirectTalk,
      'pref_nuclear_family': prefNuclearFamily,
      'pref_share_finances': prefShareFinances,
      'pref_night_shift': prefNightShift,
      'pref_consult_decisions': prefConsultDecisions,
      'pref_disclose_debts': prefDiscloseDebts,
      'pref_travel_socialize': prefTravelSocialize,
      'pref_location': prefLocation,
      'height': height,
      'weight': weight,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'blood_group': bloodGroup,
      'physical_status': physicalStatus,
      'smoking_habit': smokingHabit,
      'drinking_habit': drinkingHabit,
      'confidential_photo_url': confidentialPhotoUrl,
      'admin_only_mediator': adminOnlyMediator,
      'district': district,
      'taluk': taluk,
      'panchayath': panchayath,
      'post_office': postOffice,
      'pincode': pincode,
      'mother_tongue': motherTongue,
      'languages_known': languagesKnown,
      'core_values': coreValues,
      'boys_count': boysCount,
      'girls_count': girlsCount,
      'home_lat': homeLat,
      'home_lng': homeLng,
      'digipin': digipin,
    };
  }

  UserFamilyDetails copyWith({
    String? fatherName,
    String? motherName,
    String? spouseName,
    bool? isFatherDeceased,
    bool? isMotherDeceased,
    String? houseName,
    String? region,
    String? guardianPhone,
    String? publicDisplayNumber,
    int? childrenCount,
    List<Map<String, dynamic>>? childrenDetails,
    bool? hasChildren,
    bool? readyToAcceptChildren,
    String? acceptChildrenStatus,
    String? adoptionPreference,
    String? groomStayWifeHouse,
    String? brideHusbandStayHome,
    String? firstMarriageOpenToRemarriage,
    String? firstMarriageAdoptChildren,
    String? firstMarriageMaxChildren,
    String? residencePreference,
    String? parentCarePreference,
    String? profileFor,
    String? timeline,
    bool? willingToStayAtBrideHome,
    bool? filterByBrideHomeWillingness,
    bool? prefRelocateToBrideHome,
    int? prefAgeMin,
    int? prefAgeMax,
    String? prefDistrict,
    String? prefHabits,
    bool? prefJointFamily,
    bool? prefRelocate,
    bool? prefManageJobFamily,
    bool? prefDirectTalk,
    bool? prefNuclearFamily,
    bool? prefShareFinances,
    bool? prefNightShift,
    bool? prefConsultDecisions,
    bool? prefDiscloseDebts,
    bool? prefTravelSocialize,
    String? prefLocation,
    String? height,
    String? weight,
    int? heightCm,
    int? weightKg,
    String? bloodGroup,
    String? physicalStatus,
    String? smokingHabit,
    String? drinkingHabit,
    String? confidentialPhotoUrl,
    bool? adminOnlyMediator,
    String? district,
    String? taluk,
    String? panchayath,
    String? postOffice,
    String? pincode,
    String? motherTongue,
    List<String>? languagesKnown,
    List<String>? coreValues,
    int? boysCount,
    int? girlsCount,
    double? homeLat,
    double? homeLng,
    String? digipin,
  }) {
    return UserFamilyDetails(
      fatherName: fatherName ?? this.fatherName,
      motherName: motherName ?? this.motherName,
      spouseName: spouseName ?? this.spouseName,
      isFatherDeceased: isFatherDeceased ?? this.isFatherDeceased,
      isMotherDeceased: isMotherDeceased ?? this.isMotherDeceased,
      houseName: houseName ?? this.houseName,
      region: region ?? this.region,
      guardianPhone: guardianPhone ?? this.guardianPhone,
      publicDisplayNumber: publicDisplayNumber ?? this.publicDisplayNumber,
      childrenCount: childrenCount ?? this.childrenCount,
      childrenDetails: childrenDetails ?? this.childrenDetails,
      hasChildren: hasChildren ?? this.hasChildren,
      readyToAcceptChildren: readyToAcceptChildren ?? this.readyToAcceptChildren,
      acceptChildrenStatus: acceptChildrenStatus ?? this.acceptChildrenStatus,
      adoptionPreference: adoptionPreference ?? this.adoptionPreference,
      groomStayWifeHouse: groomStayWifeHouse ?? this.groomStayWifeHouse,
      brideHusbandStayHome: brideHusbandStayHome ?? this.brideHusbandStayHome,
      firstMarriageOpenToRemarriage: firstMarriageOpenToRemarriage ?? this.firstMarriageOpenToRemarriage,
      firstMarriageAdoptChildren: firstMarriageAdoptChildren ?? this.firstMarriageAdoptChildren,
      firstMarriageMaxChildren: firstMarriageMaxChildren ?? this.firstMarriageMaxChildren,
      residencePreference: residencePreference ?? this.residencePreference,
      parentCarePreference: parentCarePreference ?? this.parentCarePreference,
      profileFor: profileFor ?? this.profileFor,
      timeline: timeline ?? this.timeline,
      willingToStayAtBrideHome: willingToStayAtBrideHome ?? this.willingToStayAtBrideHome,
      filterByBrideHomeWillingness: filterByBrideHomeWillingness ?? this.filterByBrideHomeWillingness,
      prefRelocateToBrideHome: prefRelocateToBrideHome ?? this.prefRelocateToBrideHome,
      prefAgeMin: prefAgeMin ?? this.prefAgeMin,
      prefAgeMax: prefAgeMax ?? this.prefAgeMax,
      prefDistrict: prefDistrict ?? this.prefDistrict,
      prefHabits: prefHabits ?? this.prefHabits,
      prefJointFamily: prefJointFamily ?? this.prefJointFamily,
      prefRelocate: prefRelocate ?? this.prefRelocate,
      prefManageJobFamily: prefManageJobFamily ?? this.prefManageJobFamily,
      prefDirectTalk: prefDirectTalk ?? this.prefDirectTalk,
      prefNuclearFamily: prefNuclearFamily ?? this.prefNuclearFamily,
      prefShareFinances: prefShareFinances ?? this.prefShareFinances,
      prefNightShift: prefNightShift ?? this.prefNightShift,
      prefConsultDecisions: prefConsultDecisions ?? this.prefConsultDecisions,
      prefDiscloseDebts: prefDiscloseDebts ?? this.prefDiscloseDebts,
      prefTravelSocialize: prefTravelSocialize ?? this.prefTravelSocialize,
      prefLocation: prefLocation ?? this.prefLocation,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      physicalStatus: physicalStatus ?? this.physicalStatus,
      smokingHabit: smokingHabit ?? this.smokingHabit,
      drinkingHabit: drinkingHabit ?? this.drinkingHabit,
      confidentialPhotoUrl: confidentialPhotoUrl ?? this.confidentialPhotoUrl,
      adminOnlyMediator: adminOnlyMediator ?? this.adminOnlyMediator,
      district: district ?? this.district,
      taluk: taluk ?? this.taluk,
      panchayath: panchayath ?? this.panchayath,
      postOffice: postOffice ?? this.postOffice,
      pincode: pincode ?? this.pincode,
      motherTongue: motherTongue ?? this.motherTongue,
      languagesKnown: languagesKnown ?? this.languagesKnown,
      coreValues: coreValues ?? this.coreValues,
      boysCount: boysCount ?? this.boysCount,
      girlsCount: girlsCount ?? this.girlsCount,
      homeLat: homeLat ?? this.homeLat,
      homeLng: homeLng ?? this.homeLng,
      digipin: digipin ?? this.digipin,
    );
  }
}
