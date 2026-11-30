import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../security/guest_security_service.dart';
import '../services/guest_favorites_service.dart';
import '../utils/photo_helper.dart';
import '../../features/profile_detail/profile_detail_page.dart';
import 'watermarked_image.dart';
import 'clan_display_widget.dart';

/// Universal Standardized Profile Card across the entire app.
///
/// Features:
/// 1. Card Container:
///    - Rounded corners: BorderRadius.circular(20)
///    - Subtle soft shadow: BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))
///    - Clean margins and padding
///    - VIP styling support (golden border if VIP)
/// 2. Image Section (Top):
///    - ClipRRect(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))
///    - AspectRatio: 3 / 4 (or 4 / 5)
///    - WatermarkedImage / Image.network with fit: BoxFit.cover and alignment: Alignment(0.0, -0.85)
///      so the image fills the full container width without side gaps while keeping faces intact
///    - Subtle dark top gradient overlay to make top action badges clearly legible without obscuring faces
///    - Customizable topLeadingBadge and topTrailingBadge (or default lock badge if isGuest: true)
///    - Interactive guest-friendly Heart / Favorite button overlay (❤️)
/// 3. Info Section (Bottom):
///    - Light beige / warm white background (Color(0xFFFFFBF5))
///    - Bold large name: checks all candidate name fields, never defaults to Unknown
///    - Subtitle line: Home icon (Icons.home_outlined), Age with "(.. Yrs)", Tharavadu / Clan name,
///      and Location separated by bullets (•)
///    - Action Row: Guest-friendly Like button (with active toggle state) and Share button
class UniversalProfileCard extends StatelessWidget {
  final UserProfile? profile;
  final Map<String, dynamic>? rawProfileData;
  final bool isGuest;
  final bool isGrid;
  final double aspectRatio;
  final EdgeInsetsGeometry margin;
  final Widget? topLeadingBadge;
  final Widget? topTrailingBadge;
  final Widget? trailingNameWidget;
  final List<Widget>? extraDetails;
  final Widget? actionFooter;
  final VoidCallback? onTap;
  final VoidCallback? onRegisterLogin;
  final bool? isVip;
  final Color backgroundColor;
  final bool showLikeOverlay;
  final bool showDefaultActionRow;
  final bool hideTharavaduAndMoiety;
  final BoxFit imageFit;

  const UniversalProfileCard({
    super.key,
    this.profile,
    this.rawProfileData,
    this.isGuest = false,
    this.isGrid = false,
    this.aspectRatio = 3 / 4,
    this.imageFit = BoxFit.cover,
    this.margin = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.topLeadingBadge,
    this.topTrailingBadge,
    this.trailingNameWidget,
    this.extraDetails,
    this.actionFooter,
    this.onTap,
    this.onRegisterLogin,
    this.isVip,
    this.backgroundColor = const Color(0xFFFFFBF5),
    this.showLikeOverlay = true,
    this.showDefaultActionRow = true,
    this.hideTharavaduAndMoiety = false,
  }) : assert(
  profile != null || rawProfileData != null,
  'Either profile or rawProfileData must be provided',
  );

  bool get _isVipUser =>
      isVip ??
          profile?.isVip ??
          rawProfileData?['is_vip'] == true ||
              rawProfileData?['is_vip']?.toString().toLowerCase() == 'true';

  String get _profileId {
    if (profile != null && profile!.id.isNotEmpty) return profile!.id;
    return (rawProfileData?['id'] ??
        rawProfileData?['profile_id'] ??
        rawProfileData?['user_id'] ??
        rawProfileData?['uuid'] ??
        '')
        .toString();
  }

  String get _name {
    final List<dynamic> candidates = [
      profile?.fullName,
      profile?.name,
      rawProfileData?['full_name'],
      rawProfileData?['fullName'],
      rawProfileData?['display_name'],
      rawProfileData?['displayName'],
      rawProfileData?['name'],
      rawProfileData?['candidate_name'],
      rawProfileData?['candidateName'],
      rawProfileData?['user_name'],
      rawProfileData?['userName'],
      rawProfileData?['member_name'],
      rawProfileData?['memberName'],
      rawProfileData?['first_name'],
      rawProfileData?['firstName'],
    ];

    for (final c in candidates) {
      if (c == null) continue;
      final s = c.toString().trim();
      final lower = s.toLowerCase();
      if (s.isNotEmpty &&
          lower != 'unknown' &&
          lower != 'null' &&
          lower != 'അംഗം' &&
          lower != 'undefined' &&
          lower != 'guest' &&
          lower != 'guest user') {
        return s;
      }
    }

    final sub = _subName;
    if (sub != null && sub.isNotEmpty) {
      return sub;
    }

    return 'അംഗം';
  }

  String get _age {
    final candidateAge =
        profile?.age.toString() ?? rawProfileData?['age']?.toString();

    if (candidateAge != null &&
        candidateAge.trim().isNotEmpty &&
        candidateAge != '0' &&
        candidateAge != 'null') {
      return candidateAge.trim();
    }
    return '25';
  }

  String? get _subName {
    final List<dynamic> subCandidates = [
      profile?.subName,
      profile?.subTharavadName,
      profile?.motherSubTharavad,
      profile?.lineageDetails.motherSubTharavad,
      rawProfileData?['sub_name'],
      rawProfileData?['subName'],
      rawProfileData?['sub_tharavad'],
      rawProfileData?['subTharavad'],
      rawProfileData?['sub_tharavadu'],
      rawProfileData?['subTharavadu'],
      rawProfileData?['tharavadu_sub_name'],
      rawProfileData?['tharavad_sub_name'],
      rawProfileData?['sub_taravad'],
      rawProfileData?['subTaravad'],
      rawProfileData?['sub_taravadu'],
      rawProfileData?['subTaravadu'],
      rawProfileData?['sub_clan'],
      rawProfileData?['subClan'],
      rawProfileData?['sub_clan_name'],
      rawProfileData?['branch_name'],
      rawProfileData?['branch'],
      rawProfileData?['mother_sub_taravad'],
      rawProfileData?['mother_sub_tharavad'],
      rawProfileData?['mother_sub_name'],
      rawProfileData?['father_sub_taravad'],
      rawProfileData?['father_sub_tharavad'],
      rawProfileData?['father_sub_name'],
      if (rawProfileData?['lineage_details'] is Map) ...[
        (rawProfileData!['lineage_details'] as Map)['sub_name'],
        (rawProfileData!['lineage_details'] as Map)['subName'],
        (rawProfileData!['lineage_details'] as Map)['sub_tharavad'],
        (rawProfileData!['lineage_details'] as Map)['subTharavad'],
        (rawProfileData!['lineage_details'] as Map)['mother_sub_taravad'],
        (rawProfileData!['lineage_details'] as Map)['mother_sub_tharavad'],
        (rawProfileData!['lineage_details'] as Map)['mother_sub_name'],
      ],
      profile?.houseName,
      profile?.familyDetails.houseName,
      rawProfileData?['house_name'],
      rawProfileData?['houseName'],
      rawProfileData?['family_house_name'],
      if (rawProfileData?['family_details'] is Map) ...[
        (rawProfileData!['family_details'] as Map)['house_name'],
        (rawProfileData!['family_details'] as Map)['houseName'],
        (rawProfileData!['family_details'] as Map)['family_house_name'],
      ],
    ];

    for (final s in subCandidates) {
      if (s == null) continue;
      final str = s.toString().trim();
      final lower = str.toLowerCase();
      if (str.isNotEmpty &&
          lower != 'null' &&
          lower != 'unknown' &&
          lower != 'none' &&
          lower != 'n/a' &&
          lower != 'nil') {
        return str;
      }
    }
    return null;
  }

  int? get _clanId {
    if (profile != null) {
      if (profile!.motherClanId > 0) return profile!.motherClanId;
      if (profile!.fatherClanId > 0) return profile!.fatherClanId;
    }
    return int.tryParse(
      rawProfileData?['clan_id']?.toString() ??
          rawProfileData?['clanId']?.toString() ??
          rawProfileData?['mother_clan_id']?.toString() ??
          '',
    );
  }

  String? get _mainTharavad {
    final List<dynamic> clanCandidates = [
      profile?.motherTharavadu,
      profile?.tharavaduName.isNotEmpty == true ? profile?.tharavaduName : null,
      profile?.clan,
      profile?.fatherTharavadu,
      rawProfileData?['taravad'],
      rawProfileData?['taravadu'],
      rawProfileData?['tharavadu'],
      rawProfileData?['tharavad'],
      rawProfileData?['mother_tharavadu'],
      rawProfileData?['mother_taravad'],
      rawProfileData?['father_tharavadu'],
      rawProfileData?['father_taravad'],
      rawProfileData?['clan_name'],
      rawProfileData?['clanName'],
      rawProfileData?['clan'],
    ];

    for (final c in clanCandidates) {
      if (c == null) continue;
      final str = c.toString().trim();
      final lower = str.toLowerCase();
      if (str.isNotEmpty &&
          lower != 'null' &&
          lower != 'unknown' &&
          lower != 'none' &&
          lower != 'n/a') {
        return str;
      }
    }
    return null;
  }

  String? get _clanOrTharavadu {
    final subName = _subName;
    final clan = _mainTharavad;

    if (clan != null && clan.isNotEmpty) {
      final clanId = _clanId;
      return ClanDisplayWidget.resolveClanName(
        clanId: clanId != null && clanId > 0 ? clanId : null,
        rawName: clan,
        subName: subName,
      );
    } else if (subName != null && subName.isNotEmpty) {
      return subName;
    }
    return null;
  }

  String? get _location {
    String? loc =
        (profile?.region.isNotEmpty == true ? profile?.region : null) ??
            profile?.familyDetails.prefDistrict ??
            rawProfileData?['district']?.toString() ??
            rawProfileData?['native_district']?.toString() ??
            rawProfileData?['location']?.toString() ??
            rawProfileData?['region']?.toString() ??
            rawProfileData?['native_place']?.toString() ??
            rawProfileData?['place']?.toString();

    if (loc != null &&
        loc.trim().isNotEmpty &&
        loc.trim().toLowerCase() != 'null' &&
        loc.trim().toLowerCase() != 'unknown') {
      return loc.trim();
    }
    return null;
  }

  String get _photoUrl {
    if (rawProfileData != null) {
      final fromRaw = getSafePhotoUrl(rawProfileData);
      if (fromRaw.isNotEmpty) return fromRaw;
    }
    if (profile?.rawProfileData != null) {
      final fromProfRaw = getSafePhotoUrl(profile!.rawProfileData);
      if (fromProfRaw.isNotEmpty) return fromProfRaw;
    }
    final fromProfile = getSafePhotoUrl(profile);
    if (fromProfile.isNotEmpty) return fromProfile;
    return '';
  }

  Uint8List? get _photoBytes {
    if (rawProfileData != null) {
      final rawBytes = getSafePhotoBytes(rawProfileData);
      if (rawBytes != null && rawBytes.isNotEmpty) return rawBytes;
    }
    if (profile?.rawProfileData != null) {
      final profRawBytes = getSafePhotoBytes(profile!.rawProfileData);
      if (profRawBytes != null && profRawBytes.isNotEmpty) return profRawBytes;
    }
    if (profile?.imageBytes != null && profile!.imageBytes!.isNotEmpty) {
      return profile!.imageBytes;
    }
    final bytes = getSafePhotoBytes(profile);
    if (bytes != null && bytes.isNotEmpty) return bytes;
    return null;
  }

  /// Ensures the image fills the full card width and is strictly centered inside the container.
  BoxFit get _effectiveFit =>
      imageFit == BoxFit.contain ? BoxFit.cover : imageFit;

  Alignment get _effectiveAlignment => Alignment.center;

  void _handleTap(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }

    if (isGuest) {
      GuestSecurityService.showGuestProfileAccessModal(
        context,
        onRegisterLogin: onRegisterLogin,
      );
      return;
    }

    if (profile != null && profile!.id.isNotEmpty) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              ProfileDetailPage(profileId: profile!.id),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 350),
        ),
      );
    }
  }

  Future<void> _handleFavoriteToggle(BuildContext context) async {
    final pid = _profileId;
    if (pid.isEmpty) return;

    final next = await GuestFavoritesService.instance.toggleFavorite(
      pid,
      profileName: _name,
      profile: profile,
      rawProfile: rawProfileData,
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                next ? Icons.favorite : Icons.favorite_border,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  next
                      ? '$_name താല്പര്യങ്ങളിൽ ചേർത്തു'
                      : '$_name താല്പര്യങ്ങളിൽ നിന്ന് ഒഴിവാക്കി',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
          next ? const Color(0xFFD81B60) : Colors.grey.shade800,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _handleShare() {
    final clan = _clanOrTharavadu ?? 'കുറിച്ച്യർ ഗോത്രം';
    final loc = _location ?? 'കേരളം';
    final text =
        'കുറിച്ച്യർ മാട്രിമോണി പ്രൊഫൈൽ: $_name ($_age വയസ്സ്)\n'
        'തറവാട് / ഗോത്രം: $clan\n'
        'സ്ഥലം: $loc\n\n'
        'കൂടുതൽ വിവരങ്ങൾക്ക് കുറിച്ച്യർ മാട്രിമോണി ആപ്പ് സന്ദർശിക്കുക:\n'
        'https://kurichiyarmatrimony.com';

    Share.share(text, subject: '$_name - Kurichiyar Matrimony Profile');
  }

  @override
  Widget build(BuildContext context) {
    if (kDebugMode &&
        (_name.toLowerCase().contains('maya') ||
            _profileId.toLowerCase().contains('maya'))) {
      final raw = rawProfileData ?? profile?.rawProfileData;
      debugPrint('=== [UniversalProfileCard DEBUG: MAYA] ===');
      debugPrint('Profile "$_name" (id: $_profileId):');
      debugPrint(
        '  _photoUrl: ${_photoUrl.isNotEmpty ? (_photoUrl.length > 80 ? "${_photoUrl.substring(0, 80)}... (len=${_photoUrl.length})" : _photoUrl) : "<EMPTY>"}',
      );
      debugPrint(
        '  _photoBytes: ${_photoBytes != null ? "<len=${_photoBytes!.length}>" : null}',
      );
      debugPrint('  raw keys: ${raw?.keys.toList()}');
      debugPrint('=========================================');
    }
    return isGrid ? _buildGridCard(context) : _buildListCard(context);
  }

  // ── 1. Standard List Card ──
  Widget _buildListCard(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: _isVipUser
            ? Border.all(color: const Color(0xFFB8860B), width: 2)
            : null,
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleTap(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Image Section (Full-width cover + face-safe top alignment)
              ClipRRect(
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFF0F172A),
                  child: AspectRatio(
                    aspectRatio: aspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Full-width Photo
                        Positioned.fill(
                          child: WatermarkedImage(
                            imageUrl: _photoUrl,
                            imageBytes: _photoBytes,
                            fit: _effectiveFit,
                            alignment: _effectiveAlignment,
                            constraints: const BoxConstraints.expand(),
                          ),
                        ),

                        // Subtle Dark Gradient Overlay at Top
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 90,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.65),
                                  Colors.black.withValues(alpha: 0.3),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Top Leading Badge (e.g., Caste, Verification)
                        if (topLeadingBadge != null)
                          Positioned(
                            top: 14,
                            left: 14,
                            child: topLeadingBadge!,
                          ),

                        // Top Trailing Badge (e.g., Match score, Tier badge, or Lock badge)
                        if (topTrailingBadge != null)
                          Positioned(
                            top: 14,
                            right: 14,
                            child: topTrailingBadge!,
                          )
                        else if (isGuest)
                          Positioned(
                            top: 14,
                            right: 14,
                            child: _buildLockBadge(),
                          ),

                        // Heart overlay on bottom-right of photo
                        if (showLikeOverlay && _profileId.isNotEmpty)
                          Positioned(
                            bottom: 12,
                            right: 12,
                            child: _buildFloatingHeartButton(context),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom Info Section
              Container(
                color: backgroundColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 14.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Row: Bold Name + Age badge
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E1E1E),
                                    letterSpacing: 0.1,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$_age Yrs',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (trailingNameWidget != null)
                          trailingNameWidget!
                        else if (isGuest)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.05),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: Color(0xFF1E1E1E),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Info badge (when guest / hidden tharavadu) OR Tharavadu with ClanDisplayWidget
                    if (hideTharavaduAndMoiety || isGuest)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF000080).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF000080).withValues(alpha: 0.2)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF000080)),
                            SizedBox(width: 5),
                            Text(
                              'ഇൻഫോ (Info)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF000080),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          ClanDisplayWidget(
                            clanId: _clanId,
                            clanName: _mainTharavad,
                            subName: _subName,
                            showMoietyBadge: true,
                            fallbackText:
                            _clanOrTharavadu ?? 'രേഖപ്പെടുത്തിയിട്ടില്ല',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF000080),
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 6),

                    // Location / details row
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            _location ?? 'വയനാട് (Wayanad)',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),

                    // Optional Extra Details (e.g., tags, compatibility)
                    if (extraDetails != null && extraDetails!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ...extraDetails!,
                    ],

                    // Action Footer or Default Guest Action Row
                    if (actionFooter != null) ...[
                      const SizedBox(height: 12),
                      actionFooter!,
                    ] else if (showDefaultActionRow) ...[
                      const SizedBox(height: 12),
                      _buildDefaultActionRow(context),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 2. Standard Grid Card ──
  Widget _buildGridCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: _isVipUser
            ? Border.all(color: const Color(0xFFB8860B), width: 2)
            : null,
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleTap(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFF0F172A),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: WatermarkedImage(
                            imageUrl: _photoUrl,
                            imageBytes: _photoBytes,
                            fit: _effectiveFit,
                            alignment: _effectiveAlignment,
                            constraints: const BoxConstraints.expand(),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 60,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.6),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (topLeadingBadge != null)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: topLeadingBadge!,
                          ),
                        if (topTrailingBadge != null)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: topTrailingBadge!,
                          )
                        else if (isGuest)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                '🔒',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        if (showLikeOverlay && _profileId.isNotEmpty)
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: _buildFloatingHeartButton(
                              context,
                              isCompact: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                color: backgroundColor,
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name and Age
                    Text(
                      '$_name, $_age Yrs',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E1E1E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    // Info badge (when guest / hidden tharavadu) OR Tharavad with Moiety badge
                    if (hideTharavaduAndMoiety || isGuest)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF000080).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF000080).withValues(alpha: 0.2)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline_rounded, size: 12, color: Color(0xFF000080)),
                            SizedBox(width: 4),
                            Text(
                              'ഇൻഫോ (Info)',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF000080),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ClanDisplayWidget(
                        clanId: _clanId,
                        clanName: _mainTharavad,
                        subName: _subName,
                        showMoietyBadge: true,
                        fallbackText:
                        _clanOrTharavadu ?? 'രേഖപ്പെടുത്തിയിട്ടില്ല',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF000080),
                        ),
                      ),
                    if (actionFooter != null) ...[
                      const SizedBox(height: 8),
                      actionFooter!,
                    ] else if (showDefaultActionRow) ...[
                      const SizedBox(height: 8),
                      _buildCompactGridActionRow(context),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingHeartButton(
      BuildContext context, {
        bool isCompact = false,
      }) {
    return ListenableBuilder(
      listenable: GuestFavoritesService.instance,
      builder: (context, _) {
        final isLiked = GuestFavoritesService.instance.isFavorite(_profileId);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _handleFavoriteToggle(context),
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: EdgeInsets.all(isCompact ? 6 : 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isLiked
                      ? Colors.redAccent.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                isLiked ? Icons.favorite : Icons.favorite_border,
                color: isLiked ? Colors.redAccent : Colors.white,
                size: isCompact ? 16 : 20,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDefaultActionRow(BuildContext context) {
    return ListenableBuilder(
      listenable: GuestFavoritesService.instance,
      builder: (context, _) {
        final isLiked = GuestFavoritesService.instance.isFavorite(_profileId);
        return Row(
          children: [
            // Like Button with active toggle state (spans full row width)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _handleFavoriteToggle(context),
                icon: Icon(
                  isLiked ? Icons.favorite : Icons.favorite_border,
                  color:
                  isLiked ? const Color(0xFFD81B60) : Colors.grey.shade700,
                  size: 18,
                ),
                label: Text(
                  isLiked ? 'താല്പര്യമുണ്ട് (Liked ❤️)' : 'താല്പര്യം (Like)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: isLiked
                        ? const Color(0xFFD81B60)
                        : Colors.grey.shade800,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: isLiked
                      ? const Color(0xFFD81B60).withValues(alpha: 0.08)
                      : Colors.transparent,
                  side: BorderSide(
                    color:
                    isLiked ? const Color(0xFFD81B60) : Colors.grey.shade300,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCompactGridActionRow(BuildContext context) {
    return ListenableBuilder(
      listenable: GuestFavoritesService.instance,
      builder: (context, _) {
        final isLiked = GuestFavoritesService.instance.isFavorite(_profileId);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _handleFavoriteToggle(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isLiked
                        ? const Color(0xFFD81B60).withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isLiked
                          ? const Color(0xFFD81B60)
                          : Colors.transparent,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked
                            ? const Color(0xFFD81B60)
                            : Colors.grey.shade700,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isLiked ? 'Liked' : 'Like',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isLiked
                              ? const Color(0xFFD81B60)
                              : Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLockBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Text(
        'കൂടുതൽ വിവരങ്ങൾക്ക് 🔒',
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
