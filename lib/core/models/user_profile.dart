import 'dart:typed_data';
import 'enums.dart';
import 'profile/user_education_career.dart';
import 'profile/user_family_details.dart';
import 'profile/user_lineage_details.dart';
import 'profile/user_account_status.dart';
import 'profile/user_profile_compatibility.dart';
import 'profile/user_profile_serialization.dart';
import 'profile/view_record.dart';
import '../utils/photo_helper.dart' as ph;

export 'enums.dart';
export 'profile/user_education_career.dart';
export 'profile/user_family_details.dart';
export 'profile/user_lineage_details.dart';
export 'profile/user_account_status.dart';
export 'profile/view_record.dart';

class UserProfile with UserProfileCompatibilityMixin {
  final String id;
  final String email;
  final String name;
  final int age;
  final String photoUrl;
  final String? fullLengthPhotoUrl;
  final List<String> additionalPhotos;
  final Uint8List? imageBytes;
  final Map<String, dynamic>? rawProfileData;
  final Gender gender;
  final MaritalStatus maritalStatus;
  final String? bio;
  final DateTime? dob;
  final DateTime? dateOfBirth;
  final SubscriptionTier subscriptionTier;
  final List<String> viewedProfileIds;
  final List<String> favoriteProfileIds;
  final List<String> agreedMutualMatches;
  final List<String> mutedUserIds;
  final List<ProfileVisitor> visitors;
  final DateTime? createdAt;
  final DateTime? lastSeen;
  final Map<String, dynamic> lifestyleAnswers;
  final List<String> hobbies;
  final bool isElder;
  final int elderVouchesCount;
  final int memberVouchesCount;
  final String trustBadge;
  final DateTime? boostedUntil;

  // Subscription & privacy fields
  final DateTime? subscriptionStartDate;
  final DateTime? subscriptionEndDate;
  final int profileViewsUsed;
  final int viewQuota;
  final List<String> curatedMatchUids;
  final List<String> photoAllowedUids;

  @override
  final UserEducationCareer educationCareer;
  @override
  final UserFamilyDetails familyDetails;
  @override
  final UserLineageDetails lineageDetails;
  @override
  final UserAccountStatus accountStatusDetails;

  UserProfile({
    required this.id,
    required this.email,
    required this.name,
    required this.age,
    required this.photoUrl,
    this.fullLengthPhotoUrl,
    this.additionalPhotos = const [],
    this.imageBytes,
    this.rawProfileData,
    required this.gender,
    required this.maritalStatus,
    this.bio,
    this.dob,
    this.dateOfBirth,
    this.subscriptionTier = SubscriptionTier.free,
    this.viewedProfileIds = const [],
    this.favoriteProfileIds = const [],
    this.agreedMutualMatches = const [],
    this.mutedUserIds = const [],
    this.visitors = const [],
    this.createdAt,
    this.lastSeen,
    this.lifestyleAnswers = const {},
    this.hobbies = const [],
    this.isElder = false,
    this.elderVouchesCount = 0,
    this.memberVouchesCount = 0,
    this.trustBadge = 'standard',
    this.boostedUntil,
    this.subscriptionStartDate,
    this.subscriptionEndDate,
    this.profileViewsUsed = 0,
    this.viewQuota = 50,
    this.curatedMatchUids = const [],
    this.photoAllowedUids = const [],
    this.educationCareer = const UserEducationCareer(),
    UserFamilyDetails familyDetails = const UserFamilyDetails(),
    UserLineageDetails lineageDetails = const UserLineageDetails(),
    UserAccountStatus accountStatusDetails = const UserAccountStatus(),
    // Direct Clan / Tharavadu parameters:
    dynamic fatherClanId,
    dynamic motherClanId,
    String? fatherTharavadu,
    String? motherTharavadu,
    bool isOutOfCaste = false,
    // Direct Subscription & Privacy / Account / Status fields:
    String? planTier,
    bool? isPremium,
    String? planStatus,
    bool isStealthActiveMode = false,
    bool allowDirectMessages = true,
    bool allowScreenshot = false,
    dynamic accountStatus,
    dynamic profileStatus,
    String? rejectionReason,
    // Direct Partner Preferences fields:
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
    // Direct Coordinates:
    double? homeLat,
    double? homeLng,
    String? digipin,
  })  : familyDetails = _buildFamilyDetails(
          familyDetails,
          prefJointFamily: prefJointFamily,
          prefRelocate: prefRelocate,
          prefManageJobFamily: prefManageJobFamily,
          prefDirectTalk: prefDirectTalk,
          prefNuclearFamily: prefNuclearFamily,
          prefShareFinances: prefShareFinances,
          prefNightShift: prefNightShift,
          prefConsultDecisions: prefConsultDecisions,
          prefDiscloseDebts: prefDiscloseDebts,
          prefTravelSocialize: prefTravelSocialize,
          homeLat: homeLat,
          homeLng: homeLng,
          digipin: digipin,
        ),
        lineageDetails = _buildLineageDetails(
          lineageDetails,
          fatherClanId: fatherClanId,
          motherClanId: motherClanId,
          fatherTharavadu: fatherTharavadu,
          motherTharavadu: motherTharavadu,
          isOutOfCaste: isOutOfCaste,
        ),
        accountStatusDetails = _buildAccountStatusDetails(
          accountStatusDetails,
          accountStatus: accountStatus,
          profileStatus: profileStatus,
          rejectionReason: rejectionReason,
          planTier: planTier,
          isPremium: isPremium,
          planStatus: planStatus,
          allowDirectMessages: allowDirectMessages,
          allowScreenshot: allowScreenshot,
          isStealthActiveMode: isStealthActiveMode,
        );

  static int _parseInt(dynamic val, [int fallback = 0]) {
    if (val == null) return fallback;
    if (val is int) return val;
    return int.tryParse(val.toString()) ?? fallback;
  }

  static UserLineageDetails _buildLineageDetails(
    UserLineageDetails base, {
    dynamic fatherClanId,
    dynamic motherClanId,
    String? fatherTharavadu,
    String? motherTharavadu,
    bool isOutOfCaste = false,
  }) {
    if (fatherClanId == null &&
        motherClanId == null &&
        fatherTharavadu == null &&
        motherTharavadu == null &&
        !isOutOfCaste) {
      return base;
    }
    return base.copyWith(
      fatherClanId: fatherClanId != null ? _parseInt(fatherClanId, base.fatherClanId) : null,
      motherClanId: motherClanId != null ? _parseInt(motherClanId, base.motherClanId) : null,
      fatherTharavadu: fatherTharavadu ?? base.fatherTharavadu,
      motherTharavadu: motherTharavadu ?? base.motherTharavadu,
      isOutOfCaste: isOutOfCaste || base.isOutOfCaste,
    );
  }

  static UserFamilyDetails _buildFamilyDetails(
    UserFamilyDetails base, {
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
    double? homeLat,
    double? homeLng,
    String? digipin,
  }) {
    if (prefJointFamily == null &&
        prefRelocate == null &&
        prefManageJobFamily == null &&
        prefDirectTalk == null &&
        prefNuclearFamily == null &&
        prefShareFinances == null &&
        prefNightShift == null &&
        prefConsultDecisions == null &&
        prefDiscloseDebts == null &&
        prefTravelSocialize == null &&
        homeLat == null &&
        homeLng == null &&
        digipin == null) {
      return base;
    }
    return base.copyWith(
      prefJointFamily: prefJointFamily ?? base.prefJointFamily,
      prefRelocate: prefRelocate ?? base.prefRelocate,
      prefManageJobFamily: prefManageJobFamily ?? base.prefManageJobFamily,
      prefDirectTalk: prefDirectTalk ?? base.prefDirectTalk,
      prefNuclearFamily: prefNuclearFamily ?? base.prefNuclearFamily,
      prefShareFinances: prefShareFinances ?? base.prefShareFinances,
      prefNightShift: prefNightShift ?? base.prefNightShift,
      prefConsultDecisions: prefConsultDecisions ?? base.prefConsultDecisions,
      prefDiscloseDebts: prefDiscloseDebts ?? base.prefDiscloseDebts,
      prefTravelSocialize: prefTravelSocialize ?? base.prefTravelSocialize,
      homeLat: homeLat ?? base.homeLat,
      homeLng: homeLng ?? base.homeLng,
      digipin: digipin ?? base.digipin,
    );
  }

  static UserAccountStatus _buildAccountStatusDetails(
    UserAccountStatus base, {
    dynamic accountStatus,
    dynamic profileStatus,
    String? rejectionReason,
    String? planTier,
    bool? isPremium,
    String? planStatus,
    bool? allowDirectMessages,
    bool? allowScreenshot,
    bool isStealthActiveMode = false,
  }) {
    AccountStatus? parsedAccountStatus;
    if (accountStatus is AccountStatus) {
      parsedAccountStatus = accountStatus;
    } else if (accountStatus is String) {
      final s = accountStatus.toLowerCase().trim();
      parsedAccountStatus = AccountStatus.values.firstWhere(
        (e) => e.name.toLowerCase() == s,
        orElse: () => base.accountStatus,
      );
    }

    ProfileStatus? parsedProfileStatus;
    if (profileStatus is ProfileStatus) {
      parsedProfileStatus = profileStatus;
    } else if (profileStatus is String) {
      final s = profileStatus.toLowerCase().trim();
      parsedProfileStatus = ProfileStatus.values.firstWhere(
        (e) => e.name.toLowerCase() == s,
        orElse: () => base.profileStatus,
      );
    }

    return base.copyWith(
      accountStatus: parsedAccountStatus,
      profileStatus: parsedProfileStatus,
      rejectionReason: rejectionReason ?? base.rejectionReason,
      planTier: planTier ?? base.planTier,
      isPremium: isPremium ?? base.isPremium,
      planStatus: planStatus ?? base.planStatus,
      allowDirectMessages: allowDirectMessages ?? base.allowDirectMessages,
      allowScreenshot: allowScreenshot ?? base.allowScreenshot,
      isStealthActive: isStealthActiveMode || base.isStealthActive,
    );
  }

  String get status => accountStatusDetails.status;
  @override
  bool? get isBlocked => accountStatusDetails.isBlocked;
  @override
  String? get blockReason => accountStatusDetails.blockReason;
  bool get isActive => status == 'ACTIVE' && !(isBlocked ?? false);

  String get phone => publicDisplayNumber ?? guardianPhone ?? '';
  List<String> get photoUrls {
    final primary = safePhotoUrl;
    final others = additionalPhotos.map((p) => ph.resolveGsUrl(p)).where((p) => p.isNotEmpty);
    final Set<String> seen = {if (primary.isNotEmpty) primary};
    final List<String> result = [if (primary.isNotEmpty) primary];
    for (final p in others) {
      if (seen.add(p)) {
        result.add(p);
      }
    }
    return result;
  }
  Uint8List? get photoBytes => imageBytes;
  String get tharavadu => tharavaduName;
  String get moietyGroup => maternalGroup;
  String get fullName => name;
  String get avatarUrl => safePhotoUrl;
  String? get motherTharavadName => motherTharavadu;
  String? get profession => job.isNotEmpty ? job : null;
  String? get occupation => job.isNotEmpty ? job : null;

  bool get isGoldTrust => trustBadge == 'gold' || elderVouchesCount >= 5;
  bool get isSilverTrust => trustBadge == 'silver' || (!isGoldTrust && elderVouchesCount >= 2);
  bool get isVip => subscriptionTier == SubscriptionTier.tier3;
  bool get isBoosted => boostedUntil != null && boostedUntil!.isAfter(DateTime.now());

  // Restored Getters & Methods
  bool get isPremium =>
      accountStatusDetails.isPremium ||
      accountStatusDetails.planStatus?.toLowerCase() == 'active' ||
      (planTier != null &&
          planTier!.toUpperCase() != 'FREE' &&
          planTier!.toUpperCase() != 'NONE') ||
      isSubscriptionActive ||
      subscriptionTier != SubscriptionTier.free;
  bool get isPremiumUser => isPremium;
  bool get isSubscriptionActive =>
      subscriptionEndDate != null && subscriptionEndDate!.isAfter(DateTime.now());
  bool get isApproved => accountStatusDetails.isApproved;
  bool get isDeleted => accountStatusDetails.isDeleted;

  /// Mandatory Profile Check (Tharavadu, Name, Age)
  /// Requires non-empty name, valid age >= 18, and valid parental Tharavadu details.
  bool get hasMandatoryDetails {
    final cleanName = name.trim();
    final hasValidName = cleanName.isNotEmpty &&
        cleanName != 'Unknown' &&
        cleanName != 'Unknown User' &&
        cleanName != '—' &&
        cleanName != '-';
    final hasValidAge = age >= 18;
    final hasTharavadu = hasValidTharavadu;
    return hasValidName && hasValidAge && hasTharavadu;
  }

  bool get isCompleteAndDiscoverable =>
      hasMandatoryDetails &&
      (isApproved ||
          status.toUpperCase() == 'ACTIVE' ||
          status.toUpperCase() == 'APPROVED' ||
          verificationStatus.toUpperCase() == 'VERIFIED' ||
          verificationStatus.toUpperCase() == 'APPROVED' ||
          accountStatus == AccountStatus.approved) &&
      !(isBlocked ?? false) &&
      !(accountStatusDetails.isBanned) &&
      !isDeleted;
  int get viewsRemaining => viewQuota - profileViewsUsed;
  bool canViewProfile([String? targetProfileId]) => isPremium || viewsRemaining > 0;
  double get priorityScore => isPremium ? 100.0 : 50.0;
  bool get isStealthActiveMode => isStealthActive;

  factory UserProfile.guest() => UserProfileSerialization.guest();
  factory UserProfile.fromMap(Map<String, dynamic> row) => UserProfileSerialization.fromMap(row);
  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfileSerialization.fromMap(json);
  Map<String, dynamic> toMap() => UserProfileSerialization.toMap(this);
  Map<String, dynamic> toJson() => UserProfileSerialization.toMap(this);

  /// Helper to get safe photo URL or fallback community portrait
  String getOrCreatePhotoUrl({String fallback = ''}) => getSafePhotoUrl(fallback: fallback);

  String getSafePhotoUrl({String fallback = ''}) {
    final candidate = ph.getSafePhotoUrl(this, rawProfileData: rawProfileData, fallback: '');
    if (candidate.isNotEmpty) return candidate;
    if (photoUrl.trim().isNotEmpty && photoUrl != 'null' && photoUrl != 'undefined') {
      return ph.resolveGsUrl(photoUrl.trim());
    }
    if (fullLengthPhotoUrl != null &&
        fullLengthPhotoUrl!.trim().isNotEmpty &&
        fullLengthPhotoUrl != 'null' &&
        fullLengthPhotoUrl != 'undefined') {
      return ph.resolveGsUrl(fullLengthPhotoUrl!.trim());
    }
    for (final extra in additionalPhotos) {
      if (extra.trim().isNotEmpty && extra != 'null' && extra != 'undefined') {
        return ph.resolveGsUrl(extra.trim());
      }
    }
    if (fallback.isNotEmpty) return ph.resolveGsUrl(fallback);
    return '';
  }

  Uint8List? getSafePhotoBytes() {
    if (imageBytes != null && imageBytes!.isNotEmpty) return imageBytes;
    return ph.getSafePhotoBytes(this, rawProfileData: rawProfileData);
  }

  String get safePhotoUrl => getSafePhotoUrl();

  UserProfile copyWith({
    String? id,
    String? email,
    String? name,
    int? age,
    String? photoUrl,
    String? fullLengthPhotoUrl,
    List<String>? additionalPhotos,
    Uint8List? imageBytes,
    Map<String, dynamic>? rawProfileData,
    Gender? gender,
    MaritalStatus? maritalStatus,
    String? bio,
    DateTime? dob,
    DateTime? dateOfBirth,
    SubscriptionTier? subscriptionTier,
    List<String>? viewedProfileIds,
    List<String>? favoriteProfileIds,
    List<String>? agreedMutualMatches,
    List<String>? mutedUserIds,
    List<ProfileVisitor>? visitors,
    DateTime? createdAt,
    DateTime? lastSeen,
    Map<String, dynamic>? lifestyleAnswers,
    List<String>? hobbies,
    bool? isElder,
    int? elderVouchesCount,
    int? memberVouchesCount,
    String? trustBadge,
    DateTime? boostedUntil,
    DateTime? subscriptionStartDate,
    DateTime? subscriptionEndDate,
    int? profileViewsUsed,
    int? viewQuota,
    UserEducationCareer? educationCareer,
    UserFamilyDetails? familyDetails,
    UserLineageDetails? lineageDetails,
    UserAccountStatus? accountStatusDetails,
    // Direct Clan / Tharavadu:
    dynamic fatherClanId,
    dynamic motherClanId,
    String? fatherTharavadu,
    String? motherTharavadu,
    bool? isOutOfCaste,
    // Direct Account / Status:
    dynamic accountStatus,
    dynamic profileStatus,
    String? rejectionReason,
    String? planTier,
    bool? isPremium,
    String? planStatus,
    bool? allowDirectMessages,
    bool? allowScreenshot,
    bool? isStealthActiveMode,
    // Direct Preferences:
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
    double? homeLat,
    double? homeLng,
    String? digipin,
  }) =>
      UserProfileSerialization.copyWith(
        this,
        id: id,
        email: email,
        name: name,
        age: age,
        photoUrl: photoUrl,
        fullLengthPhotoUrl: fullLengthPhotoUrl,
        additionalPhotos: additionalPhotos,
        imageBytes: imageBytes,
        rawProfileData: rawProfileData,
        gender: gender,
        maritalStatus: maritalStatus,
        bio: bio,
        dob: dob,
        dateOfBirth: dateOfBirth,
        subscriptionTier: subscriptionTier,
        viewedProfileIds: viewedProfileIds,
        favoriteProfileIds: favoriteProfileIds,
        agreedMutualMatches: agreedMutualMatches,
        mutedUserIds: mutedUserIds,
        visitors: visitors,
        createdAt: createdAt,
        lastSeen: lastSeen,
        lifestyleAnswers: lifestyleAnswers,
        hobbies: hobbies,
        isElder: isElder,
        elderVouchesCount: elderVouchesCount,
        memberVouchesCount: memberVouchesCount,
        trustBadge: trustBadge,
        boostedUntil: boostedUntil,
        subscriptionStartDate: subscriptionStartDate,
        subscriptionEndDate: subscriptionEndDate,
        profileViewsUsed: profileViewsUsed,
        viewQuota: viewQuota,
        educationCareer: educationCareer,
        familyDetails: familyDetails,
        lineageDetails: lineageDetails,
        accountStatusDetails: accountStatusDetails,
        fatherClanId: fatherClanId,
        motherClanId: motherClanId,
        fatherTharavadu: fatherTharavadu,
        motherTharavadu: motherTharavadu,
        isOutOfCaste: isOutOfCaste,
        accountStatus: accountStatus,
        profileStatus: profileStatus,
        rejectionReason: rejectionReason,
        planTier: planTier,
        isPremium: isPremium,
        planStatus: planStatus,
        allowDirectMessages: allowDirectMessages,
        allowScreenshot: allowScreenshot,
        isStealthActiveMode: isStealthActiveMode,
        prefJointFamily: prefJointFamily,
        prefRelocate: prefRelocate,
        prefManageJobFamily: prefManageJobFamily,
        prefDirectTalk: prefDirectTalk,
        prefNuclearFamily: prefNuclearFamily,
        prefShareFinances: prefShareFinances,
        prefNightShift: prefNightShift,
        prefConsultDecisions: prefConsultDecisions,
        prefDiscloseDebts: prefDiscloseDebts,
        prefTravelSocialize: prefTravelSocialize,
        homeLat: homeLat,
        homeLng: homeLng,
        digipin: digipin,
      );
}
