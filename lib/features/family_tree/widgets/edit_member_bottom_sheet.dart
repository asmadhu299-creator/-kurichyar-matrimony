import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/photo_options_sheet.dart';
import '../controllers/family_tree_controller.dart';
import '../family_tree_constants.dart';
import 'family_tree_node_card.dart';
import 'tharavadu_approval_request_dialog.dart';

/// ── തിരുത്തൽ ഷീറ്റ് (Self & Deceased Ancestor Custodian Handling) ──────────
void showEditMemberBottomSheet(
  BuildContext context,
  String userId,
  Map<String, dynamic> targetData, {
  String roleKey = 'self',
  String roleLabel = 'ഞാൻ',
  bool isWifePerspective = false,
  bool isCustodian = false,
  List<Map<String, dynamic>> connectedSiblings = const [],
  Map<String, dynamic>? selfData,
  required void Function(
    Map<String, dynamic> updatedData,
    String roleKey,
    bool isCustodian,
    bool isWifePerspective,
  ) onSaved,
}) {
  final nameCtrl = TextEditingController(
    text: targetData['name']?.toString() ?? targetData['full_name']?.toString() ?? '',
  );
  final tharavaduCtrl = TextEditingController(
    text: targetData['tharavadu']?.toString() ?? '',
  );
  final dobCtrl = TextEditingController(
    text: (targetData['dob'] ?? targetData['birth_date'] ?? targetData['birth_year'] ?? targetData['approx_birth_year'])?.toString() ?? '',
  );
  final birthYearCtrl = TextEditingController(
    text: (targetData['birth_year'] ?? targetData['approx_birth_year'])?.toString() ?? '',
  );
  final rKeyLower = roleKey.toLowerCase();
  final bool isSelf = rKeyLower == 'self' ||
      rKeyLower == 'me' ||
      rKeyLower == 'myself' ||
      targetData['isSelf'] == true ||
      targetData['isCurrentUser'] == true;

  final bool isGrandParentOrAncestor = rKeyLower.contains('grand') ||
      rKeyLower.contains('ancestor') ||
      roleLabel.contains('മുത്തശ്ശ') ||
      roleLabel.contains('അച്ചാച്ചൻ') ||
      roleLabel.contains('അച്ചമ്മ') ||
      roleLabel.contains('തടിയച്ചൻ') ||
      roleLabel.contains('തടിയമ്മ') ||
      roleLabel.contains('പൂപ്പൻ') ||
      roleLabel.contains('ചാച്ചി');

  final bool isAuntOrUncle = roleLabel.contains('വലിയമ്മ') ||
      roleLabel.contains('ചിറ്റമ്മ') ||
      roleLabel.contains('വല്യച്ഛൻ') ||
      roleLabel.contains('ചിറ്റപ്പൻ') ||
      roleLabel.contains('അമ്മായി');

  final bool isParent = !isGrandParentOrAncestor &&
      !isAuntOrUncle &&
      (rKeyLower == 'father' ||
          rKeyLower == 'mother' ||
          rKeyLower == 'wife_father' ||
          rKeyLower == 'wife_mother' ||
          rKeyLower == 'husband_father' ||
          rKeyLower == 'husband_mother' ||
          rKeyLower == 'step_mother' ||
          rKeyLower == 'step_father' ||
          roleLabel.contains('അച്ഛൻ') ||
          roleLabel.contains('അമ്മ') ||
          roleLabel.contains('പിതാവ്') ||
          roleLabel.contains('മാതാവ്') ||
          (targetData['role']?.toString().toLowerCase() == 'father') ||
          (targetData['role']?.toString().toLowerCase() == 'mother') ||
          (targetData['relation']?.toString() == 'അച്ഛൻ') ||
          (targetData['relation']?.toString() == 'അമ്മ') ||
          (targetData['relation']?.toString() == 'പിതാവ്') ||
          (targetData['relation']?.toString() == 'മാതാവ്'));

  String relativeRankVal = isParent ? 'none' : (targetData['relative_rank'] ?? 'none').toString();
  bool isDeceasedVal = isSelf
      ? false
      : (isCustodian
          ? true
          : (targetData['is_deceased'] == true ||
              targetData['isDeceased'] == true));
  bool syncAcrossSiblingsVal = true;
  final gender = targetData['gender']?.toString() ?? (roleKey.contains('mother') ? 'female' : 'male');
  final bool isMale = gender == 'male' || gender == 'ആൺ' || gender == 'പുരുഷൻ';
  String? currentPhotoUrl = FamilyTreeController.findFirstValidString([
    targetData['image_url'],
    targetData['photo_url'],
    targetData['photoUrl'],
    targetData['profile_photo'],
  ]);

  final List<String> maritalStatusOptions = [
    AppStrings.of(context, 'ftSingle'),
    AppStrings.of(context, 'ftMarried'),
    AppStrings.of(context, 'ftDivorced'),
    AppStrings.of(context, 'ftWidowed'),
  ];
  String selectedMaritalStatus = (targetData['marital_status'] ?? targetData['status'] ?? AppStrings.of(context, 'ftMarried')).toString();
  if (!maritalStatusOptions.contains(selectedMaritalStatus)) {
    if (selectedMaritalStatus.toLowerCase().contains('single') || selectedMaritalStatus.contains('അവിവാഹിത')) {
      selectedMaritalStatus = maritalStatusOptions[0];
    } else if (selectedMaritalStatus.toLowerCase().contains('divorce') || selectedMaritalStatus.contains('വേർപിരി')) {
      selectedMaritalStatus = maritalStatusOptions[2];
    } else if (selectedMaritalStatus.toLowerCase().contains('widow') || selectedMaritalStatus.contains('വിധവ')) {
      selectedMaritalStatus = maritalStatusOptions[3];
    } else {
      selectedMaritalStatus = maritalStatusOptions[1];
    }
  }

  // 🏛️ പൂർവ്വിക പരമ്പര പദവി ഓപ്ഷനുകൾ (Male: അച്ചാച്ചൻ, തടിയച്ചൻ, പൂപ്പൻ | Female: അച്ചമ്മ, തടിയമ്മ, ചാച്ചി)
  final List<String> maleAncestralOptions = ['അച്ചാച്ചൻ', 'തടിയച്ചൻ', 'പൂപ്പൻ'];
  final List<String> femaleAncestralOptions = ['അച്ചമ്മ', 'തടിയമ്മ', 'ചാച്ചി'];
  final List<String> ancestralOptions = isMale ? maleAncestralOptions : femaleAncestralOptions;

  String selectedAncestralTitle = (targetData['ancestral_title'] ?? (isCustodian ? targetData['kinship_title'] : ''))?.toString() ?? '';
  if (selectedAncestralTitle == 'അച്ചാമ്മ' || selectedAncestralTitle == 'ആച്ചമ്മ') selectedAncestralTitle = 'അച്ചമ്മ';
  if (isCustodian && !ancestralOptions.contains(selectedAncestralTitle)) {
    if (relativeRankVal == 'elder') {
      selectedAncestralTitle = isMale ? 'തടിയച്ചൻ' : 'തടിയമ്മ';
    } else {
      selectedAncestralTitle = isMale ? 'അച്ചാച്ചൻ' : 'അച്ചമ്മ';
    }
  }

  int? parseYear(dynamic value) {
    if (value == null) return null;
    if (value is int) {
      if (value > 1850 && value < 2100) return value;
      if (value > 0 && value < 130) return DateTime.now().year - value;
      return null;
    }
    final str = value.toString().trim();
    if (str.isEmpty) return null;
    final match = RegExp(r'\b(19\d\d|20\d\d)\b').firstMatch(str);
    if (match != null) {
      return int.tryParse(match.group(0)!);
    }
    final numVal = int.tryParse(str);
    if (numVal != null) {
      if (numVal > 1850 && numVal < 2100) return numVal;
      if (numVal > 0 && numVal < 130) return DateTime.now().year - numVal;
    }
    return null;
  }

  final int? userBirthYear = parseYear(
    selfData?['birth_year'] ??
        selfData?['approx_birth_year'] ??
        selfData?['dob'] ??
        selfData?['birth_date'] ??
        selfData?['age'],
  );

  int? parseTargetYear() {
    return parseYear(
      birthYearCtrl.text.trim().isNotEmpty
          ? birthYearCtrl.text.trim()
          : (dobCtrl.text.trim().isNotEmpty
              ? dobCtrl.text.trim()
              : (targetData['birth_year'] ??
                  targetData['approx_birth_year'] ??
                  targetData['dob'] ??
                  targetData['birth_date'] ??
                  targetData['age'])),
    );
  }

  String computeKinship(String rank) {
    if (isCustodian) {
      return selectedAncestralTitle;
    }

    final isTargetMale = gender == 'male' || gender == 'ആൺ' || gender == 'പുരുഷൻ';
    final isUserMale = selfData != null
        ? (selfData['gender'] == 'male' || selfData['gender'] == 'ആൺ' || selfData['gender'] == 'പുരുഷൻ')
        : (!isWifePerspective);

    // 1. Determine effective seniority (elder vs younger)
    String effectiveRank = rank;
    if (effectiveRank != 'elder' && effectiveRank != 'younger') {
      final tYear = parseTargetYear();
      final uYear = userBirthYear;
      if (tYear != null && uYear != null) {
        if (tYear < uYear) {
          effectiveRank = 'elder';
        } else if (tYear > uYear) {
          effectiveRank = 'younger';
        }
      } else if (targetData['isTargetOlder'] == true) {
        effectiveRank = 'elder';
      } else if (targetData['isTargetOlder'] == false) {
        effectiveRank = 'younger';
      }
    }

    final rKey = roleKey.toLowerCase();

    // 1. ഞാൻ (Self)
    if (isSelf || rKey == 'self' || rKey == 'me' || rKey == 'myself') {
      return 'ഞാൻ';
    }

    // 2. പങ്കാളി (Spouse)
    if (rKey == 'spouse' || rKey == 'wife' || rKey == 'husband') {
      return isTargetMale ? 'ഭർത്താവ്' : 'ഭാര്യ';
    }

    // 3. മക്കൾ (Children)
    if (rKey == 'child' || rKey == 'son' || rKey == 'daughter' || rKey == 'children') {
      return isTargetMale ? 'മകൻ' : 'മകൾ';
    }

    // 4. മാതാപിതാക്കൾ (Father / Mother / Parents) - സഹോദര ക്രമം ബാധകമല്ല
    if (isParent) {
      if (rKey == 'step_mother' || rKey == 'stepmother' || roleLabel.contains('ഇളയമ്മ')) {
        return 'ഇളയമ്മ / രണ്ടാം ഭാര്യ';
      }
      if (rKey == 'wife_father' || rKey == 'husband_father') {
        return isTargetMale ? 'അമ്മായിയപ്പൻ (അച്ഛൻ)' : 'അമ്മായിയമ്മ (അമ്മ)';
      }
      if (rKey == 'wife_mother' || rKey == 'husband_mother') {
        return isTargetMale ? 'അമ്മായിയപ്പൻ (അച്ഛൻ)' : 'അമ്മായിയമ്മ (അമ്മ)';
      }
      return isTargetMale ? 'അച്ഛൻ' : 'അമ്മ';
    }

    // 7. സഹോദരങ്ങൾ (Siblings: brother, sister, sibling, sibling_self)
    if (rKey == 'sibling' ||
        rKey == 'sibling_self' ||
        rKey == 'brother' ||
        rKey == 'sister' ||
        rKey.contains('sibling')) {
      if (isTargetMale) {
        if (effectiveRank == 'younger') return 'അനിയൻ';
        return 'ചേട്ടൻ';
      } else {
        if (effectiveRank == 'younger') return 'അനിയത്തി';
        return 'ചേച്ചി';
      }
    }

    // 8. പങ്കാളിയുടെ സഹോദരങ്ങൾ / അളിയൻ-നാത്തൂൻ (sibling_spouse)
    if (rKey == 'sibling_spouse' || rKey == 'in_law') {
      if (isUserMale) {
        if (isTargetMale) {
          return effectiveRank == 'younger' ? 'അളിയൻ / കൊഴുന്തൻ' : 'അളിയൻ';
        } else {
          return effectiveRank == 'younger' ? 'മച്ചിനിച്ചി' : 'ഏടത്തി';
        }
      } else {
        if (isTargetMale) {
          return effectiveRank == 'younger' ? 'കൊഴുന്തൻ' : 'അളിയൻ';
        } else {
          return 'നാത്തൂൻ';
        }
      }
    }

    // 9. മറ്റ് പൂർവ്വിക പദവികൾ ഉണ്ടെങ്കിൽ അത് അല്ലെങ്കിൽ റോൾ ലേബൽ
    if (selectedAncestralTitle.isNotEmpty && ancestralOptions.contains(selectedAncestralTitle)) {
      return selectedAncestralTitle;
    }

    return roleLabel.isNotEmpty ? roleLabel : (isTargetMale ? 'സഹോദരൻ' : 'സഹോദരി');
  }

  String getAgeComparisonNote(String rank) {
    if (isParent) return '';
    final tYear = parseTargetYear();
    final uYear = userBirthYear;
    if (tYear != null && uYear != null) {
      if (tYear < uYear) {
        return AppStrings.of(context, 'ftAgeOlder', args: {'t': '$tYear', 'u': '$uYear'});
      } else if (tYear > uYear) {
        return AppStrings.of(context, 'ftAgeYounger', args: {'t': '$tYear', 'u': '$uYear'});
      } else {
        return AppStrings.of(context, 'ftAgeSame', args: {'t': '$tYear'});
      }
    }
    if (rank == 'elder') {
      return AppStrings.of(context, 'ftRankOlder');
    } else if (rank == 'younger') {
      return AppStrings.of(context, 'ftRankYounger');
    }
    return '';
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFDFBF7),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final computedTitle = computeKinship(relativeRankVal);
        final ageNote = getAgeComparisonNote(relativeRankVal);
        final strAdminApprovalNeeded = AppStrings.of(ctx, 'ftAdminApprovalNeeded');
        final strSharedAncestorSync = AppStrings.of(ctx, 'ftSharedAncestorSync');
        final strDeceased = AppStrings.of(ctx, 'ftDeceased');

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isCustodian ? Icons.admin_panel_settings_outlined : Icons.edit_note,
                      color: isCustodian ? const Color(0xFF455A64) : const Color(0xFF8C6D32),
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isCustodian
                                ? 'പരേതരുടെ വിവരങ്ങൾ (കസ്റ്റോഡിയൻ തിരുത്തൽ)'
                                : 'വിവരങ്ങൾ തിരുത്തുക',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F1E36),
                            ),
                          ),
                          if (isCustodian)
                            Text(
                              '$roleLabel: നേരിട്ടുള്ള സന്തതികൾക്ക് പൂർവ്വികരുടെ വിവരങ്ങൾ ക്രമീകരിക്കാം',
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF546E7A)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // 🌿 മിനിമൽ ഇൻപുട്ട് വിശദീകരണം (രേഖകളോ കൃത്യമായ തീയതിയോ ആവശ്യമില്ല)
                if (isCustodian) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECEFF1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFCFD8DC)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Color(0xFF37474F), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isParent
                                ? 'പരേതരായ മാതാപിതാക്കൾക്ക് കൃത്യമായ ജനനത്തീയതിയോ രേഖകളോ നിർബന്ധമില്ല. ഉദ്ദേശ ജനന വർഷവും തറവാടും നൽകിയാൽ മതിയാകും.'
                                : 'പരേതരായ പൂർവ്വികർക്ക് കൃത്യമായ ജനനത്തീയതിയോ രേഖകളോ നിർബന്ധമില്ല. ഉദ്ദേശ ജനന വർഷവും തറവാടും സഹോദര ക്രമവും നൽകിയാൽ മതിയാകും.',
                            style: const TextStyle(fontSize: 10.5, color: Color(0xFF263238), height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 📷 പ്രൊഫൈൽ ഫോട്ടോ (Self Profile Avatar with Camera Overlay)
                if (!isCustodian) ...[
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        showPhotoOptionsSheet(
                          context,
                          customUserId: userId.isNotEmpty ? userId : 'preview_user',
                          onPhotoUploaded: (url) {
                            setSheetState(() {
                              currentPhotoUrl = url;
                            });
                          },
                          onPhotoDeleted: () {
                            setSheetState(() {
                              currentPhotoUrl = null;
                            });
                          },
                        );
                      },
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            width: 82,
                            height: 82,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFD4AF37), width: 2.2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty && currentPhotoUrl!.startsWith('http')
                                  ? Image.network(
                                      currentPhotoUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => FamilyTreeNodeCard.buildAvatarFallback(nameCtrl.text),
                                    )
                                  : FamilyTreeNodeCard.buildAvatarFallback(nameCtrl.text),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1E36),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFF7D070), width: 1.5),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              size: 15,
                              color: Color(0xFFF7D070),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        showPhotoOptionsSheet(
                          context,
                          customUserId: userId.isNotEmpty ? userId : 'preview_user',
                          onPhotoUploaded: (url) {
                            setSheetState(() {
                              currentPhotoUrl = url;
                            });
                          },
                          onPhotoDeleted: () {
                            setSheetState(() {
                              currentPhotoUrl = null;
                            });
                          },
                        );
                      },
                      icon: const Icon(Icons.photo_camera, size: 14, color: Color(0xFF8C6D32)),
                      label: Text(
                        AppStrings.of(ctx, 'ftChangePhoto'),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF8C6D32)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                Text('${AppStrings.of(ctx, 'ftFullName')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: 'പേര് നൽകുക',
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),

                // 🔒 തറവാട് ലോക്ക് ചെയ്യുകയും അഡ്മിൻ അപ്രൂവൽ ആവശ്യമാണെന്ന് കാണിക്കുകയും ചെയ്യുന്ന കോഡ്
                if (!isCustodian) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.account_balance_rounded,
                              color: Color(0xFF0F1E36),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppStrings.of(ctx, 'ftTharavaduClan'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tharavaduCtrl.text.trim().isNotEmpty
                                        ? tharavaduCtrl.text.trim()
                                        : AppStrings.of(ctx, 'ftNotAssigned'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F1E36),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.lock_rounded,
                              size: 18,
                              color: Color(0xFFD4AF37), // ലോക്ക് ഐക്കൺ
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        // ⚠️ അഡ്മിൻ അപ്രൂവൽ സംബന്ധിച്ച നോട്ടിസും അപേക്ഷിക്കാനുള്ള ബട്ടണും
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline_rounded, size: 14, color: Colors.orange),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    strAdminApprovalNeeded,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black54,
                                      fontStyle: FontStyle.italic,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: InkWell(
                                onTap: () {
                                  showDialog(
                                    context: ctx,
                                    builder: (dlgCtx) => TharavaduApprovalRequestDialog(
                                      currentTharavadu: tharavaduCtrl.text.trim(),
                                      userId: userId,
                                      memberName: nameCtrl.text.trim(),
                                    ),
                                  );
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                                  child: Text(
                                    'അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F1E36),
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const Text('തറവാട് (പൂർവ്വിക കുലം):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  CustodianTharavaduSelector(controller: tharavaduCtrl),
                  const SizedBox(height: 12),
                ],

                // 🔒 ജെൻഡർ ലോക്ക് ചെയ്യുകയും അഡ്മിൻ അപ്രൂവൽ ആവശ്യമാണെന്ന് കാണിക്കുകയും ചെയ്യുന്ന കോഡ്
                if (!isCustodian) ...[
                  Builder(
                    builder: (genderCardCtx) {
                      void triggerGenderChangeDialog() {
                        final proposed = isMale ? AppStrings.of(ctx, 'genderFemale') : AppStrings.of(ctx, 'genderMale');
                        final current = isMale ? AppStrings.of(ctx, 'genderMale') : AppStrings.of(ctx, 'genderFemale');
                        final targetContext = context.mounted ? context : genderCardCtx;
                        showDialog(
                          context: targetContext,
                          builder: (dlgCtx) => AlertDialog(
                            title: const Row(
                              children: [
                                Icon(Icons.lock_reset, color: Color(0xFF0F1E36), size: 20),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'ലിംഗത്തിൽ മാറ്റം വരുത്തുക',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            content: Text(AppStrings.of(dlgCtx, 'ftGenderChangeMsg', args: {'cur': current, 'next': proposed})),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dlgCtx),
                                child: Text(AppStrings.of(dlgCtx, 'cancel')),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(dlgCtx);
                                  requestAdminApprovalForField(
                                    context: targetContext,
                                    fieldName: AppStrings.of(targetContext, 'ftGender'),
                                    newValue: proposed,
                                    oldValue: isMale ? 'Male' : 'Female',
                                    memberId: userId,
                                    memberName: nameCtrl.text.trim(),
                                    userId: userId,
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F1E36),
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('അപേക്ഷിക്കുക'),
                              ),
                            ],
                          ),
                        );
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: triggerGenderChangeDialog,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isMale ? Icons.man : Icons.woman,
                                      color: const Color(0xFF0F1E36),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppStrings.of(ctx, 'ftGender'),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isMale ? AppStrings.of(ctx, 'genderMale') : AppStrings.of(ctx, 'genderFemale'),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0F1E36),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.lock_rounded,
                                      size: 18,
                                      color: Color(0xFFD4AF37), // ലോക്ക് ഐക്കൺ
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                const Divider(height: 1),
                                const SizedBox(height: 8),
                                // ⚠️ അഡ്മിൻ അപ്രൂവൽ സംബന്ധിച്ച നോട്ടിസും അപേക്ഷിക്കാനുള്ള ബട്ടണും
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.info_outline_rounded, size: 14, color: Colors.orange),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            AppStrings.of(ctx, 'ftAdminApprovalNeeded'),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.black54,
                                              fontStyle: FontStyle.italic,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          backgroundColor: const Color(0xFF0F1E36).withValues(alpha: 0.06),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                        ),
                                        onPressed: triggerGenderChangeDialog,
                                        child: const Text(
                                          'അപേക്ഷിക്കുക',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F1E36),
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],

                // 🌿 ഉദ്ദേശ ജനന വർഷം (Approximate Birth Year)
                if (isCustodian) ...[
                  Text('${AppStrings.of(ctx, 'ftApproxBirthYear')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: birthYearCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'ഉദാ: 1955 (കൃത്യമായ തീയതി നിർബന്ധമില്ല)',
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.cake_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (isParent) ...[
                    // 🌿 മാതാപിതാക്കൾക്ക് (Father / Mother) പൂർവ്വിക സഹോദര പദവികൾ ആവശ്യമില്ല
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECEFF1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFCFD8DC)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isMale ? Icons.family_restroom : Icons.face_3,
                            size: 20,
                            color: const Color(0xFF37474F),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isMale ? AppStrings.of(ctx, 'ftDeceasedFather') : AppStrings.of(ctx, 'ftDeceasedMother'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF263238),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'മാതാപിതാക്കൾക്ക് സഹോദര ക്രമമോ പൂർവ്വിക പദവികളോ ബാധകമല്ല.',
                                  style: TextStyle(fontSize: 10.5, color: Color(0xFF546E7A)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // 🏛️ പൂർവ്വിക ബന്ധുത്വ പദവി ഡ്രോപ്പ്ഡൗൺ (Ancestral Kinship Title Dropdown Options)
                    Text(
                      '${AppStrings.of(ctx, 'ftAncestralTitleLabel')}:',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: ancestralOptions.contains(selectedAncestralTitle)
                              ? selectedAncestralTitle
                              : ancestralOptions.first,
                          isExpanded: true,
                          icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF0F1E36)),
                          items: ancestralOptions.map((opt) {
                            String desc = '';
                            if (opt == 'അച്ചാച്ചൻ') desc = AppStrings.of(ctx, 'ftGrandfatherDesc');
                            if (opt == 'തടിയച്ചൻ') desc = AppStrings.of(ctx, 'ftGreatUncleDesc');
                            if (opt == 'പൂപ്പൻ') desc = AppStrings.of(ctx, 'ftEldestPatriarchDesc');
                            if (opt == 'അച്ചമ്മ') desc = AppStrings.of(ctx, 'ftGrandmotherDesc');
                            if (opt == 'തടിയമ്മ') desc = AppStrings.of(ctx, 'ftGreatAuntDesc');
                            if (opt == 'ചാച്ചി') desc = AppStrings.of(ctx, 'ftEldestMatriarchDesc');

                            return DropdownMenuItem<String>(
                              value: opt,
                              child: Row(
                                children: [
                                  Text(
                                    opt,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
                                  ),
                                  if (desc.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '($desc)',
                                        style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (newVal) {
                            if (newVal != null) {
                              setSheetState(() {
                                selectedAncestralTitle = newVal;
                                if (newVal == 'തടിയച്ചൻ' || newVal == 'തടിയമ്മ') {
                                  relativeRankVal = 'elder';
                                } else if (newVal == 'അച്ചാച്ചൻ' || newVal == 'അച്ചമ്മ') {
                                  relativeRankVal = 'younger';
                                } else if (newVal == 'പൂപ്പൻ' || newVal == 'ചാച്ചി') {
                                  relativeRankVal = 'elder';
                                }
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 🌿 മൂത്തയാൾ / ഇളയയാൾ ക്രമം (Older / Younger Relative Selector)
                    Text('${AppStrings.of(ctx, 'ftRankSelectorLabel')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftElder'), style: const TextStyle(fontSize: 11)),
                          selected: relativeRankVal == 'elder' && selectedAncestralTitle != 'പൂപ്പൻ' && selectedAncestralTitle != 'ചാച്ചി',
                          selectedColor: const Color(0xFFF7D070),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() {
                                relativeRankVal = 'elder';
                                selectedAncestralTitle = isMale ? 'തടിയച്ചൻ' : 'തടിയമ്മ';
                              });
                            }
                          },
                        ),
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftYounger'), style: const TextStyle(fontSize: 11)),
                          selected: relativeRankVal == 'younger',
                          selectedColor: const Color(0xFFF7D070),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() {
                                relativeRankVal = 'younger';
                                selectedAncestralTitle = isMale ? 'അച്ചാച്ചൻ' : 'അച്ചമ്മ';
                              });
                            }
                          },
                        ),
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftEldest'), style: const TextStyle(fontSize: 11)),
                          selected: selectedAncestralTitle == 'പൂപ്പൻ' || selectedAncestralTitle == 'ചാച്ചി',
                          selectedColor: const Color(0xFFF7D070),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() {
                                selectedAncestralTitle = isMale ? 'പൂപ്പൻ' : 'ചാച്ചി';
                              });
                            }
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFFE082)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome, size: 14, color: Color(0xFFE65100)),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'തിരഞ്ഞെടുത്ത പൂർവ്വിക പദവി: $selectedAncestralTitle',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFBF360C),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                  ],

                  // 🌿 സഹോദരങ്ങളിലേക്ക് സിങ്ക് ചെയ്യുക (Shared Ancestor Sync)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sync, color: Color(0xFF1B5E20), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strSharedAncestorSync,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                              ),
                              const Text(
                                'മറ്റ് മക്കൾ വീണ്ടും രേഖപ്പെടുത്താതെ തന്നെ അവരുടെ മരത്തിലും ലഭ്യമാകും',
                                style: TextStyle(fontSize: 9.5, color: Color(0xFF2E7D32)),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: syncAcrossSiblingsVal,
                          activeThumbColor: const Color(0xFF1B5E20),
                          onChanged: (val) {
                            setSheetState(() => syncAcrossSiblingsVal = val);
                          },
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // 🌿 ജനനത്തീയതി (Date of Birth / DOB)
                  Text('${AppStrings.of(ctx, 'ftDobLabel')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: dobCtrl,
                    decoration: InputDecoration(
                      hintText: AppStrings.of(ctx, 'ftDobHint'),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.cake_outlined, size: 18),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.calendar_month, color: Color(0xFF0F1E36), size: 20),
                        tooltip: 'കലണ്ടർ തുറക്കുക',
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime(1995, 1, 1),
                            firstDate: DateTime(1920),
                            lastDate: now,
                          );
                          if (picked != null) {
                            setSheetState(() {
                              dobCtrl.text = "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
                              birthYearCtrl.text = picked.year.toString();
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 🌿 പ്രായ പരിശോധനയും കുറിച്ച്യർ അഭിസംബോധന പദവിയും (Age Verification & Kinship Title)
                  // മാതാപിതാക്കൾക്ക് (Father / Mother) സഹോദര ക്രമം (മൂത്തയാൾ / ഇളയയാൾ) കാണിക്കേണ്ടതില്ല.
                  if (!isSelf && !isParent) ...[
                    Text(
                      '${AppStrings.of(ctx, 'ftRankSelectorLabel')}:',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftElder'), style: const TextStyle(fontSize: 11)),
                          selected: relativeRankVal == 'elder',
                          selectedColor: const Color(0xFFF7D070),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() => relativeRankVal = 'elder');
                            }
                          },
                        ),
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftYounger'), style: const TextStyle(fontSize: 11)),
                          selected: relativeRankVal == 'younger',
                          selectedColor: const Color(0xFFF7D070),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() => relativeRankVal = 'younger');
                            }
                          },
                        ),
                        ChoiceChip(
                          label: Text(AppStrings.of(ctx, 'ftAutoByAge'), style: const TextStyle(fontSize: 11)),
                          selected: relativeRankVal != 'elder' && relativeRankVal != 'younger',
                          selectedColor: const Color(0xFFE0E0E0),
                          onSelected: (val) {
                            if (val) {
                              setSheetState(() => relativeRankVal = 'none');
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFFE082)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome, size: 16, color: Color(0xFFE65100)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ബന്ധുത്വ പദവി / മുറവിളി: $computedTitle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFBF360C),
                                  ),
                                ),
                                if (ageNote.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    ageNote,
                                    style: const TextStyle(fontSize: 10, color: Color(0xFF5D4037)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else if (isParent) ...[
                    // 🌿 മാതാപിതാക്കളുടെ വ്യക്തമായ പദവി കാർഡ് (സഹോദര ക്രമം ഒഴിവാക്കി നേരിട്ടുള്ള ബന്ധുത്വം കാണിക്കുന്നു)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA5D6A7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.family_restroom, size: 20, color: Color(0xFF2E7D32)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ബന്ധുത്വ പദവി: $computedTitle',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'മാതാപിതാക്കൾക്ക് സഹോദര ക്രമം (മൂത്തയാൾ / ഇളയയാൾ) ബാധകമല്ല.',
                                  style: TextStyle(fontSize: 10.5, color: Color(0xFF388E3C)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 🌿 വൈവാഹിക പദവി (Marital Status)
                  Text('${AppStrings.of(ctx, 'ftMaritalStatusLabel')}:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: maritalStatusOptions.contains(selectedMaritalStatus)
                            ? selectedMaritalStatus
                            : maritalStatusOptions[1],
                        isExpanded: true,
                        icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF0F1E36)),
                        items: maritalStatusOptions.map((status) {
                          return DropdownMenuItem<String>(
                            value: status,
                            child: Text(
                              status,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Color(0xFF0F1E36)),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedMaritalStatus = val);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // പരേതർ ടോഗിൾ (സ്വന്തം പ്രൊഫൈലിന് കാണിക്കില്ല, മറ്റ് കുടുംബാംഗങ്ങൾക്ക് മാത്രം)
                  if (!isSelf) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          const Text('🕊️ ', style: TextStyle(fontSize: 16)),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(strDeceased, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                const Text('തറവാട് മാറ്റമില്ലാതെ വംശാവലിയിൽ സൂക്ഷിക്കപ്പെടും', style: TextStyle(fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Switch(
                            value: isDeceasedVal,
                            activeThumbColor: const Color(0xFF455A64),
                            onChanged: (val) {
                              setSheetState(() => isDeceasedVal = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('റദ്ദാക്കുക'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isCustodian ? const Color(0xFF37474F) : const Color(0xFF0F1E36),
                          foregroundColor: isCustodian ? Colors.white : const Color(0xFFF7D070),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          final newName = nameCtrl.text.trim();
                          final newTharavadu = tharavaduCtrl.text.trim();
                          final newDob = dobCtrl.text.trim();
                          String approxYear = birthYearCtrl.text.trim();
                          if (approxYear.isEmpty && newDob.isNotEmpty) {
                            final yearMatch = RegExp(r'\b(19\d\d|20\d\d)\b').firstMatch(newDob);
                            if (yearMatch != null) {
                              approxYear = yearMatch.group(0)!;
                            }
                          }

                          final finalTitle = isCustodian
                              ? (isParent ? computedTitle : selectedAncestralTitle)
                              : computedTitle;

                          final finalRelativeRank = isParent ? 'none' : relativeRankVal;

                          final updatedData = {
                            ...targetData,
                            if (newName.isNotEmpty) 'name': newName,
                            if (newName.isNotEmpty) 'full_name': newName,
                            if (newTharavadu.isNotEmpty) 'tharavadu': newTharavadu,
                            'is_deceased': isSelf ? false : isDeceasedVal,
                            'isDeceased': isSelf ? false : isDeceasedVal,
                            if (newDob.isNotEmpty) 'dob': newDob,
                            if (newDob.isNotEmpty) 'birth_date': newDob,
                            if (approxYear.isNotEmpty) 'birth_year': approxYear,
                            if (approxYear.isNotEmpty) 'approx_birth_year': approxYear,
                            if (!isCustodian) 'marital_status': selectedMaritalStatus,
                            if (!isCustodian) 'status': selectedMaritalStatus,
                            if (currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty) ...{
                              'image_url': currentPhotoUrl,
                              'photo_url': currentPhotoUrl,
                              'photoUrl': currentPhotoUrl,
                              'profile_photo': currentPhotoUrl,
                            },
                            'relative_rank': finalRelativeRank,
                            if (isCustodian && !isParent) 'ancestral_title': selectedAncestralTitle,
                            if (finalTitle.isNotEmpty) 'kinship_title': finalTitle,
                          };

                          onSaved(updatedData, roleKey, isCustodian, isWifePerspective);

                          if (userId.isNotEmpty) {
                            try {
                              final docKey = (isCustodian || isParent || (roleKey != 'self' && roleKey != 'me'))
                                  ? roleKey
                                  : (isWifePerspective ? 'spouse' : 'self');
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(userId)
                                  .collection('family_tree')
                                  .doc('tree_data')
                                  .set({
                                docKey: updatedData,
                                if (!isCustodian && !isParent && roleKey == 'self') 'self': updatedData,
                              }, SetOptions(merge: true));

                              if (isCustodian || isParent) {
                                // മാതാപിതാക്കളുടെ വിവരങ്ങൾ റൂട്ട് യൂസർ ഡോക്യുമെന്റിലും രേഖപ്പെടുത്തുന്നു
                                if (roleKey == 'father' || roleKey == 'wife_father') {
                                  await FirebaseFirestore.instance.collection('users').doc(userId).set({
                                    if (newName.isNotEmpty) 'father_name': newName,
                                    if (newName.isNotEmpty) 'fatherName': newName,
                                    if (newName.isNotEmpty) 'father_full_name': newName,
                                    if (newTharavadu.isNotEmpty) 'father_tharavadu': newTharavadu,
                                    if (approxYear.isNotEmpty) 'father_birth_year': approxYear,
                                    'father_relative_rank': 'none',
                                    if (!isParent) 'father_ancestral_title': selectedAncestralTitle,
                                    if (finalTitle.isNotEmpty) 'father_kinship_title': finalTitle,
                                    'father_is_deceased': isDeceasedVal,
                                  }, SetOptions(merge: true));
                                } else if (roleKey == 'mother' || roleKey == 'wife_mother') {
                                  await FirebaseFirestore.instance.collection('users').doc(userId).set({
                                    if (newName.isNotEmpty) 'mother_name': newName,
                                    if (newName.isNotEmpty) 'motherName': newName,
                                    if (newName.isNotEmpty) 'mother_full_name': newName,
                                    if (newTharavadu.isNotEmpty) 'mother_tharavadu': newTharavadu,
                                    if (approxYear.isNotEmpty) 'mother_birth_year': approxYear,
                                    'mother_relative_rank': 'none',
                                    if (!isParent) 'mother_ancestral_title': selectedAncestralTitle,
                                    if (finalTitle.isNotEmpty) 'mother_kinship_title': finalTitle,
                                    'mother_is_deceased': isDeceasedVal,
                                  }, SetOptions(merge: true));
                                }

                                // Shared Ancestors ശേഖരത്തിൽ സൂക്ഷിക്കുന്നു (Central Clan Sync)
                                if (newTharavadu.isNotEmpty) {
                                  final sharedDocId = '${newTharavadu.replaceAll(' ', '_')}_$roleKey';
                                  await FirebaseFirestore.instance.collection('shared_ancestors').doc(sharedDocId).set({
                                    'role': roleKey,
                                    'role_label': roleLabel,
                                    'name': newName,
                                    'tharavadu': newTharavadu,
                                    'birth_year': approxYear,
                                    'relative_rank': finalRelativeRank,
                                    if (!isParent) 'ancestral_title': selectedAncestralTitle,
                                    'kinship_title': finalTitle,
                                    'is_deceased': isDeceasedVal,
                                    'updated_by_uid': userId,
                                    'updated_at': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));
                                }

                                // 🌿 കണക്റ്റഡ് സഹോദര വൃക്ഷങ്ങളിലേക്ക് പ്രൊപ്പഗേറ്റ് ചെയ്യുന്നു (Shared Ancestor Sync)
                                if (syncAcrossSiblingsVal && connectedSiblings.isNotEmpty) {
                                  for (final sib in connectedSiblings) {
                                    final sibUid = FamilyTreeController.findFirstValidString([
                                      sib['uid'],
                                      sib['id'],
                                      sib['linked_uid'],
                                      sib['sibling_uid'],
                                    ]);
                                    if (sibUid.isNotEmpty && sibUid != userId && !sibUid.startsWith('preview') && !sibUid.startsWith('sib_')) {
                                      try {
                                        await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(sibUid)
                                            .collection('family_tree')
                                            .doc('tree_data')
                                            .set({
                                          roleKey: updatedData,
                                          'last_synced_ancestor': {
                                            'synced_by': userId,
                                            'role': roleKey,
                                            'at': FieldValue.serverTimestamp(),
                                          },
                                        }, SetOptions(merge: true));

                                        if (roleKey == 'father') {
                                          await FirebaseFirestore.instance.collection('users').doc(sibUid).set({
                                            if (newName.isNotEmpty) 'father_name': newName,
                                    if (newName.isNotEmpty) 'fatherName': newName,
                                    if (newName.isNotEmpty) 'father_full_name': newName,
                                            if (newTharavadu.isNotEmpty) 'father_tharavadu': newTharavadu,
                                            if (approxYear.isNotEmpty) 'father_birth_year': approxYear,
                                            'father_relative_rank': 'none',
                                            if (!isParent) 'father_ancestral_title': selectedAncestralTitle,
                                            if (finalTitle.isNotEmpty) 'father_kinship_title': finalTitle,
                                            'father_is_deceased': isDeceasedVal,
                                          }, SetOptions(merge: true));
                                        } else if (roleKey == 'mother') {
                                          await FirebaseFirestore.instance.collection('users').doc(sibUid).set({
                                            if (newName.isNotEmpty) 'mother_name': newName,
                                    if (newName.isNotEmpty) 'motherName': newName,
                                    if (newName.isNotEmpty) 'mother_full_name': newName,
                                            if (newTharavadu.isNotEmpty) 'mother_tharavadu': newTharavadu,
                                            if (approxYear.isNotEmpty) 'mother_birth_year': approxYear,
                                            'mother_relative_rank': 'none',
                                            if (!isParent) 'mother_ancestral_title': selectedAncestralTitle,
                                            if (finalTitle.isNotEmpty) 'mother_kinship_title': finalTitle,
                                            'mother_is_deceased': isDeceasedVal,
                                          }, SetOptions(merge: true));
                                        }
                                      } catch (e) {
                                        debugPrint('Error syncing ancestor with sibling $sibUid: $e');
                                      }
                                    }
                                  }
                                }
                              } else {
                                // ഉപയോക്തൃ പ്രൊഫൈലിലും സിങ്ക് ചെയ്യുന്നു (User Document & ft_members Sync)
                                await FirebaseFirestore.instance.collection('users').doc(userId).set({
                                  if (newName.isNotEmpty) 'name': newName,
                                  if (newName.isNotEmpty) 'full_name': newName,
                                  if (newName.isNotEmpty) 'fullName': newName,
                                  if (newTharavadu.isNotEmpty) 'tharavadu': newTharavadu,
                                  if (newDob.isNotEmpty) 'dob': newDob,
                                  if (newDob.isNotEmpty) 'birth_date': newDob,
                                  if (approxYear.isNotEmpty) 'birth_year': approxYear,
                                  'marital_status': selectedMaritalStatus,
                                  'status': selectedMaritalStatus,
                                  if (currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty) ...{
                                    'photo_url': currentPhotoUrl,
                                    'photoUrl': currentPhotoUrl,
                                    'profile_photo': currentPhotoUrl,
                                    'image_url': currentPhotoUrl,
                                  },
                                  'is_deceased': isSelf ? false : isDeceasedVal,
                                  'isDeceased': isSelf ? false : isDeceasedVal,
                                }, SetOptions(merge: true));

                                await FirebaseFirestore.instance.collection('ft_members').doc(userId).set({
                                  if (newName.isNotEmpty) 'name': newName,
                                  if (newName.isNotEmpty) 'full_name': newName,
                                  if (newName.isNotEmpty) 'fullName': newName,
                                  if (newTharavadu.isNotEmpty) 'tharavadu': newTharavadu,
                                  if (newDob.isNotEmpty) 'dob': newDob,
                                  'marital_status': selectedMaritalStatus,
                                  'status': selectedMaritalStatus,
                                  if (currentPhotoUrl != null && currentPhotoUrl!.isNotEmpty) ...{
                                    'photo_url': currentPhotoUrl,
                                    'image_url': currentPhotoUrl,
                                  },
                                  'is_deceased': isSelf ? false : isDeceasedVal,
                                  'isDeceased': isSelf ? false : isDeceasedVal,
                                }, SetOptions(merge: true));
                              }
                            } catch (e) {
                              debugPrint('Profile/Ancestor update error: $e');
                            }
                          }

                          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isCustodian
                                    ? 'പരേതരുടെ വിവരങ്ങൾ സംരക്ഷിക്കുകയും സഹോദരങ്ങളിലേക്ക് സിങ്ക് ചെയ്യുകയും ചെയ്തു.'
                                    : 'വിവരങ്ങൾ തത്സമയം അപ്‌ഡേറ്റ് ചെയ്തു.'),
                                backgroundColor: isCustodian ? const Color(0xFF37474F) : const Color(0xFF0F1E36),
                              ),
                            );
                          }
                        },
                        child: const Text('സേവ് ചെയ്യുക'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
