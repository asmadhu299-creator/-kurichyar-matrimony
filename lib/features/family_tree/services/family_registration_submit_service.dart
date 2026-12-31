import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/registration_route_helper.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import '../family_tree_constants.dart';
import '../widgets/registration/family_category_helper.dart';
import '../widgets/registration/family_registration_dialogs.dart';
import 'family_link_service.dart';
import '../family_tree_home_screen.dart';

/// Service responsible for submitting and saving family tree registration data
class FamilyRegistrationSubmitService {
  /// Validates basic form inputs before submission
  static String? validateSubmissionInputs({
    required DateTime? dob,
    required Map<String, dynamic>? selectedFatherTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required bool isMarried,
    required String spouseLabel,
    required String spouseName,
    required String? selectedWifeTharavaduId,
    required List<Map<String, dynamic>> childrenList,
    Uint8List? imageBytes,
    String? networkPhotoUrl,
  }) {
    final bool hasPhoto = (imageBytes != null && imageBytes.isNotEmpty) ||
        (networkPhotoUrl != null && networkPhotoUrl.trim().isNotEmpty);
    if (!hasPhoto) {
      return 'പ്രൊഫൈൽ ഫോട്ടോ നിർബന്ധമാണ്. ദയവായി നിങ്ങളുടെ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക (Profile photo is mandatory).';
    }
    if (dob == null) {
      return 'ജനനത്തീയതി തിരഞ്ഞെടുക്കുക';
    }
    if (selectedFatherTharavadu == null || selectedMotherTharavadu == null) {
      return 'ദയവായി രണ്ട് തറവാടുകളും തിരഞ്ഞെടുക്കുക';
    }
    final fatherName =
        FamilyCategoryHelper.formatTharavaduName(selectedFatherTharavadu);
    final motherName =
        FamilyCategoryHelper.formatTharavaduName(selectedMotherTharavadu);
    if (fatherName.isNotEmpty &&
        motherName.isNotEmpty &&
        fatherName == motherName &&
        !motherName.contains('മറ്റ്')) {
      return 'അമ്മയുടെയും അച്ഛന്റെയും തറവാട് ഒന്നാവാൻ പാടില്ല';
    }
    if (isMarried) {
      if (spouseName.trim().isEmpty) {
        return 'ദയവായി $spouseLabel പേര് നൽകുക';
      }
      if (selectedWifeTharavaduId == null || selectedWifeTharavaduId.isEmpty) {
        return 'ദയവായി $spouseLabel തറവാട് തിരഞ്ഞെടുക്കുക';
      }
      for (int i = 0; i < childrenList.length; i++) {
        final cName = (childrenList[i]['name_controller']
                as TextEditingController?)
            ?.text
            .trim() ??
            '';
        if (cName.isEmpty) {
          return 'കുട്ടി ${i + 1}-ന്റെ പേര് നൽകുക';
        }
      }
    }
    return null;
  }

  /// Serializes children controller entries into clean Firestore map payloads
  static List<Map<String, dynamic>> serializeChildren({
    required bool isMarried,
    required List<Map<String, dynamic>> childrenList,
    required Map<String, dynamic>? childTharavaduData,
    required BuildContext context,
  }) {
    if (!isMarried) return [];
    final childTharavaduName = childTharavaduData != null
        ? FamilyCategoryHelper.formatTharavaduName(childTharavaduData)
        : '';
    final childTharavaduId = childTharavaduData != null
        ? (childTharavaduData['id']?.toString() ?? '')
        : '';
    final childTharavaduSubName = childTharavaduData != null
        ? (childTharavaduData['sub_name']?.toString() ?? '')
        : '';

    final List<Map<String, dynamic>> serializedChildren = [];
    for (int i = 0; i < childrenList.length; i++) {
      final c = childrenList[i];
      final cController = c['name_controller'] as TextEditingController?;
      final cName = cController?.text.trim() ?? '';
      final cDob = c['dob'] as DateTime?;
      final cTime = c['time'] as TimeOfDay?;
      final cTimeString = cTime?.format(context);

      serializedChildren.add({
        'name': cName,
        'gender': c['gender'] ?? 'Male',
        'is_deceased': c['is_deceased'] == true,
        'isDeceased': c['is_deceased'] == true,
        'dob': cDob != null
            ? '${cDob.year}-${cDob.month.toString().padLeft(2, '0')}-${cDob.day.toString().padLeft(2, '0')}'
            : null,
        'date_of_birth': cDob != null
            ? '${cDob.year}-${cDob.month.toString().padLeft(2, '0')}-${cDob.day.toString().padLeft(2, '0')}'
            : null,
        'birth_time': cTimeString,
        'tharavadu': childTharavaduName,
        'tharavadu_id': childTharavaduId,
        'tharavadu_sub_name': childTharavaduSubName,
      });
    }
    return serializedChildren;
  }

  /// Checks free tier eligibility (first 50 users or 5 per month)
  static Future<bool> checkFreeTierEligible() async {
    try {
      final totalFreeQuery = await FirebaseFirestore.instance
          .collection('ft_members')
          .where('is_free_tier', isEqualTo: true)
          .count()
          .get();

      final totalCount = totalFreeQuery.count ?? 0;
      if (totalCount < 50) return true;

      final now = DateTime.now();
      final firstDayOfMonth = DateTime(now.year, now.month, 1);

      try {
        final monthFreeQuery = await FirebaseFirestore.instance
            .collection('ft_members')
            .where('is_free_tier', isEqualTo: true)
            .where(
              'created_at',
              isGreaterThanOrEqualTo: Timestamp.fromDate(firstDayOfMonth),
            )
            .count()
            .get();

        final monthCount = monthFreeQuery.count ?? 0;
        return monthCount < 5;
      } catch (indexErr) {
        debugPrint('Composite query fallback on ft_members: $indexErr');
        final snap = await FirebaseFirestore.instance
            .collection('ft_members')
            .where('is_free_tier', isEqualTo: true)
            .limit(60)
            .get();

        final monthCount = snap.docs.where((d) {
          final ts = d.data()['created_at'];
          if (ts is Timestamp) {
            return ts.toDate().isAfter(firstDayOfMonth);
          }
          return false;
        }).length;
        return monthCount < 5;
      }
    } catch (e) {
      debugPrint('Free tier count check fallback: $e');
      return true;
    }
  }

  /// High-level orchestrator handling validations, payments, and member storage
  static Future<Map<String, dynamic>?> processFullRegistration({
    required BuildContext context,
    required DateTime? dob,
    required String? birthTimeString,
    required String name,
    required String nickname,
    required String gender,
    required String email,
    required String phoneRaw,
    required String houseName,
    required String fatherName,
    required bool fatherIsDeceased,
    required String motherName,
    required bool motherIsDeceased,
    required String password,
    required Map<String, dynamic>? selectedFatherTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required bool isMarried,
    required bool spouseIsDeceased,
    required bool isFemale,
    required String spouseLabel,
    required String wifeName,
    required String wifePhoneRaw,
    required Map<String, dynamic>? selectedWifeTharavadu,
    required String? selectedWifeTharavaduId,
    required Map<String, dynamic>? effectiveChildrenTharavadu,
    required String? linkedHusbandUid,
    required List<Map<String, dynamic>> childrenList,
    required Uint8List? imageBytes,
    required String? networkPhotoUrl,
    required String siblingPhone,
    required ValueChanged<String> onShowCategoryMismatch,
  }) async {
    final validationErr = validateSubmissionInputs(
      dob: dob,
      selectedFatherTharavadu: selectedFatherTharavadu,
      selectedMotherTharavadu: selectedMotherTharavadu,
      isMarried: isMarried,
      spouseLabel: spouseLabel,
      spouseName: wifeName,
      selectedWifeTharavaduId: selectedWifeTharavaduId,
      childrenList: childrenList,
      imageBytes: imageBytes,
      networkPhotoUrl: networkPhotoUrl,
    );
    if (validationErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validationErr)),
      );
      return null;
    }

    final String fatherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedFatherTharavadu ?? {});
    final String motherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedMotherTharavadu ?? {});

    final bool motherIsBandhu =
        FamilyCategoryHelper.isBandhu(selectedMotherTharavadu);
    final bool fatherIsBandhu =
        FamilyCategoryHelper.isBandhu(selectedFatherTharavadu);
    final String fatherCat =
        FamilyCategoryHelper.getCategory(selectedFatherTharavadu);
    final String motherCat =
        FamilyCategoryHelper.getCategory(selectedMotherTharavadu);

    if (fatherCat.isNotEmpty && motherCat.isNotEmpty) {
      final validation =
          FamilyCategoryHelper.validateParentsCategory(fatherCat, motherCat);
      if (validation['isValid'] != true) {
        onShowCategoryMismatch(validation['message']);
        return null;
      }
    }

    final String wifeTharavaduName = selectedWifeTharavadu != null
        ? FamilyCategoryHelper.formatTharavaduName(selectedWifeTharavadu)
        : '';

    final serializedChildren = serializeChildren(
      isMarried: isMarried,
      childrenList: childrenList,
      childTharavaduData: effectiveChildrenTharavadu,
      context: context,
    );

    final isFree = await checkFreeTierEligible();
    if (!context.mounted) return null;

    if (!isFree) {
      final paid = await FamilyRegistrationDialogs.showDummyPaymentDialog(context);
      if (!context.mounted) return null;
      if (!paid) return null;
    }

    return await submitMemberRegistration(
      name: name,
      nickname: nickname,
      gender: gender,
      email: email,
      phoneRaw: phoneRaw,
      houseName: houseName,
      fatherName: fatherName,
      fatherIsDeceased: fatherIsDeceased,
      motherName: motherName,
      motherIsDeceased: motherIsDeceased,
      password: password,
      dob: dob!,
      birthTimeString: birthTimeString,
      fatherCat: fatherCat,
      motherCat: motherCat,
      fatherIsBandhu: fatherIsBandhu,
      motherIsBandhu: motherIsBandhu,
      selectedFatherTharavadu: selectedFatherTharavadu,
      selectedMotherTharavadu: selectedMotherTharavadu,
      fatherTharavaduName: fatherTharavaduName,
      motherTharavaduName: motherTharavaduName,
      isMarried: isMarried,
      spouseIsDeceased: spouseIsDeceased,
      isFemale: isFemale,
      wifeName: wifeName,
      wifePhoneRaw: wifePhoneRaw,
      selectedWifeTharavadu: selectedWifeTharavadu,
      wifeTharavaduName: wifeTharavaduName,
      linkedHusbandUid: linkedHusbandUid,
      serializedChildren: serializedChildren,
      imageBytes: imageBytes,
      networkPhotoUrl: networkPhotoUrl,
      isFree: isFree,
      siblingPhone: siblingPhone,
    );
  }

  /// Executes member registration submission and returns the saved member map
  static Future<Map<String, dynamic>> submitMemberRegistration({
    required String name,
    required String nickname,
    required String gender,
    required String email,
    required String phoneRaw,
    required String houseName,
    required String fatherName,
    required bool fatherIsDeceased,
    required String motherName,
    required bool motherIsDeceased,
    required String password,
    required DateTime dob,
    required String? birthTimeString,
    required String fatherCat,
    required String motherCat,
    required bool fatherIsBandhu,
    required bool motherIsBandhu,
    required Map<String, dynamic>? selectedFatherTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required String fatherTharavaduName,
    required String motherTharavaduName,
    required bool isMarried,
    required bool spouseIsDeceased,
    required bool isFemale,
    required String wifeName,
    required String wifePhoneRaw,
    required Map<String, dynamic>? selectedWifeTharavadu,
    required String wifeTharavaduName,
    required String? linkedHusbandUid,
    required List<Map<String, dynamic>> serializedChildren,
    required Uint8List? imageBytes,
    required String? networkPhotoUrl,
    required bool isFree,
    required String siblingPhone,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    var uid = FirebaseAuth.instance.currentUser?.uid ?? getEffectiveUserId();
    if (uid == null || uid.isEmpty) {
      uid = prefs.getString('ft_member_uid') ??
          prefs.getString('auth_user_id') ??
          prefs.getString('pending_user_id') ??
          prefs.getString('user_id');
      if (uid == null || uid.isEmpty) {
        uid =
            'ft_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecondsSinceEpoch % 9000))}';
      }
    }
    setCachedEffectiveUserId(uid);

    String? photoUrl = networkPhotoUrl;
    if (imageBytes != null) {
      try {
        final ref =
            FirebaseStorage.instance.ref().child('ft_profiles/$uid.jpg');
        await ref.putData(
          imageBytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        photoUrl = await ref.getDownloadURL();
      } catch (e) {
        debugPrint('Profile photo upload notice: $e');
      }
    }

    final phoneClean = cleanPhoneNumber(phoneRaw);
    final wifePhoneClean =
        wifePhoneRaw.isNotEmpty ? cleanPhoneNumber(wifePhoneRaw) : null;

    // Check / resolve parent IDs
    String? resolvedFatherId;
    String? resolvedMotherId;

    final memberMap = <String, dynamic>{
      'uid': uid,
      'is_registered': true,
      'is_deceased': false,
      'isDeceased': false,
      'full_name': name,
      'fullName': name,
      'name': name,
      'nickname': nickname,
      'gender': gender,
      'father_id': resolvedFatherId,
      'fatherId': resolvedFatherId,
      'father_uid': resolvedFatherId,
      'father_name': fatherName,
      'fatherName': fatherName,
      'father_full_name': fatherName,
      'father_is_deceased': fatherIsDeceased,
      'is_father_deceased': fatherIsDeceased,
      'father': {
        'id': resolvedFatherId,
        'uid': resolvedFatherId,
        'name': fatherName,
        'full_name': fatherName,
        'father_name': fatherName,
        'tharavadu': fatherTharavaduName,
        'tharavadu_id': selectedFatherTharavadu?['id']?.toString() ?? '',
        'tharavadu_name': fatherTharavaduName,
        'sub_name': selectedFatherTharavadu?['sub_name'] ?? '',
        'category': fatherCat,
        'moiety': fatherCat == 'Bandhu'
            ? 'ബന്ധു'
            : (fatherCat == 'Panthi'
                ? 'പന്തി'
                : (fatherIsBandhu ? 'ബന്ധു' : 'പന്തി')),
        'is_deceased': fatherIsDeceased,
        'isDeceased': fatherIsDeceased,
      },
      'mother_id': resolvedMotherId,
      'motherId': resolvedMotherId,
      'mother_uid': resolvedMotherId,
      'mother_name': motherName,
      'motherName': motherName,
      'mother_full_name': motherName,
      'mother_is_deceased': motherIsDeceased,
      'is_mother_deceased': motherIsDeceased,
      'mother': {
        'id': resolvedMotherId,
        'uid': resolvedMotherId,
        'name': motherName,
        'full_name': motherName,
        'mother_name': motherName,
        'tharavadu': motherTharavaduName,
        'tharavadu_id': selectedMotherTharavadu?['id']?.toString() ?? '',
        'tharavadu_name': motherTharavaduName,
        'sub_name': selectedMotherTharavadu?['sub_name'] ?? '',
        'category': motherCat,
        'moiety': motherCat == 'Bandhu'
            ? 'ബന്ധു'
            : (motherCat == 'Panthi'
                ? 'പന്തി'
                : (motherIsBandhu ? 'ബന്ധു' : 'പന്തി')),
        'is_deceased': motherIsDeceased,
        'isDeceased': motherIsDeceased,
      },
      'panthi_tharavadu': fatherCat == 'Panthi'
          ? fatherTharavaduName
          : (motherCat == 'Panthi'
              ? motherTharavaduName
              : (motherIsBandhu
                  ? fatherTharavaduName
                  : motherTharavaduName)),
      'bandhu_tharavadu': fatherCat == 'Bandhu'
          ? fatherTharavaduName
          : (motherCat == 'Bandhu'
              ? motherTharavaduName
              : (motherIsBandhu
                  ? motherTharavaduName
                  : fatherTharavaduName)),
      'father_tharavadu_id': selectedFatherTharavadu?['id'],
      'father_tharavadu_name': fatherTharavaduName,
      'father_sub_name': selectedFatherTharavadu?['sub_name'] ?? '',
      'father_moiety': fatherCat == 'Bandhu'
          ? 'ബന്ധു'
          : (fatherCat == 'Panthi'
              ? 'പന്തി'
              : (fatherIsBandhu ? 'ബന്ധു' : 'പന്തി')),
      'father_category': fatherCat.isNotEmpty
          ? fatherCat
          : (fatherIsBandhu ? 'Bandhu' : 'Panthi'),
      'mother_tharavadu_id': selectedMotherTharavadu?['id'],
      'mother_tharavadu_name': motherTharavaduName,
      'mother_sub_name': selectedMotherTharavadu?['sub_name'] ?? '',
      'mother_moiety': motherCat == 'Bandhu'
          ? 'ബന്ധു'
          : (motherCat == 'Panthi'
              ? 'പന്തി'
              : (motherIsBandhu ? 'ബന്ധു' : 'പന്തി')),
      'mother_category': motherCat.isNotEmpty
          ? motherCat
          : (motherIsBandhu ? 'Bandhu' : 'Panthi'),
      'dob':
          '${dob.year}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
      'date_of_birth':
          '${dob.year}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
      'birth_time': birthTimeString,
      'is_married': isMarried,
      'spouse_is_deceased': isMarried && spouseIsDeceased,
      'is_spouse_deceased': isMarried && spouseIsDeceased,
      'husband_is_deceased': (isMarried && isFemale) && spouseIsDeceased,
      'wife_is_deceased': (isMarried && !isFemale) && spouseIsDeceased,
      'spouse_name': isMarried ? wifeName : null,
      'spouse_tharavadu_id': (isMarried && selectedWifeTharavadu != null)
          ? selectedWifeTharavadu['id']?.toString()
          : null,
      'spouse_tharavadu_name': isMarried ? wifeTharavaduName : null,
      'is_spouse_linked': linkedHusbandUid != null,
      'linked_spouse_uid': linkedHusbandUid,
      'husband_uid': isFemale ? linkedHusbandUid : null,
      'wife_uid': !isFemale ? linkedHusbandUid : null,
      'wife_name': (isMarried && !isFemale) ? wifeName : null,
      'wife_tharavadu_id': (isMarried &&
              !isFemale &&
              selectedWifeTharavadu != null)
          ? selectedWifeTharavadu['id']?.toString()
          : null,
      'wife_tharavadu_name': (isMarried && !isFemale) ? wifeTharavaduName : null,
      'wife_sub_name': (isMarried &&
              !isFemale &&
              selectedWifeTharavadu != null)
          ? selectedWifeTharavadu['sub_name']?.toString()
          : null,
      'husband_name': (isMarried && isFemale) ? wifeName : null,
      'husband_tharavadu_id': (isMarried &&
              isFemale &&
              selectedWifeTharavadu != null)
          ? selectedWifeTharavadu['id']?.toString()
          : null,
      'husband_tharavadu_name':
          (isMarried && isFemale) ? wifeTharavaduName : null,
      'husband_sub_name': (isMarried &&
              isFemale &&
              selectedWifeTharavadu != null)
          ? selectedWifeTharavadu['sub_name']?.toString()
          : null,
      'children': serializedChildren,
      'children_count': serializedChildren.length,
      'profile_photo': photoUrl,
      'profilePhoto': photoUrl,
      'photo_url': photoUrl,
      'photoUrl': photoUrl,
      'profile_photo_url': photoUrl,
      'profilePhotoUrl': photoUrl,
      'image_url': photoUrl,
      'imageUrl': photoUrl,
      'profile_image': photoUrl,
      'profileImage': photoUrl,
      'is_free_tier': isFree,
      'approval_status': 'approved',
      'rejection_reason': null,
      'created_at': FieldValue.serverTimestamp(),
    };

    final batch = FirebaseFirestore.instance.batch();
    final selfRef =
        FirebaseFirestore.instance.collection('ft_members').doc(uid);
    batch.set(selfRef, memberMap, SetOptions(merge: true));

    // Store private contact details ONLY in owner/admin-restricted collection.
    final privateContactsRef =
        FirebaseFirestore.instance.collection('ft_private_contacts').doc(uid);
    batch.set(
      privateContactsRef,
      {
        'uid': uid,
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (phoneRaw.trim().isNotEmpty) 'phone': phoneRaw.trim(),
        if (phoneClean.trim().isNotEmpty) 'phone_clean': phoneClean.trim(),
        if (houseName.trim().isNotEmpty) 'house_name': houseName.trim(),
        if (isMarried && !isFemale && wifePhoneRaw.trim().isNotEmpty)
          'wife_phone': wifePhoneRaw.trim(),
        if (isMarried && !isFemale && wifePhoneClean != null && wifePhoneClean.isNotEmpty)
          'wife_phone_clean': wifePhoneClean,
        'updated_at': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    // Also sync to users collection (owner/admin readable only; never store plaintext password)
    final userRef =
        FirebaseFirestore.instance.collection('users').doc(uid);
    batch.set(userRef, {
      ...memberMap,
      if (email.trim().isNotEmpty) 'email': email.trim(),
      if (phoneRaw.trim().isNotEmpty) 'phone': phoneRaw.trim(),
      if (phoneClean.trim().isNotEmpty) 'phone_clean': phoneClean.trim(),
      if (houseName.trim().isNotEmpty) 'house_name': houseName.trim(),
      'father_name': fatherName,
      'fatherName': fatherName,
      'father_full_name': fatherName,
      'mother_name': motherName,
      'motherName': motherName,
      'mother_full_name': motherName,
      'category': 'familyTree',
      'role': 'family_tree',
      'registration_type': 'family_tree',
      'is_kinship_only': true,
      'status': 'approved',
      'approval_status': 'approved',
      'isApproved': true,
      'is_approved': true,
    }, SetOptions(merge: true));

    // Also initialize / update tree_data with captured parents' names so they display immediately
    final treeDataRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('family_tree')
        .doc('tree_data');
    batch.set(treeDataRef, {
      'self': {
        'name': name,
        'fullName': name,
        'full_name': name,
        'role': 'ഞാൻ',
        'tharavadu': motherTharavaduName,
        'gender': gender,
        'image_url': photoUrl,
        'photo_url': photoUrl,
      },
      'father': {
        'name': fatherName,
        'role': 'അച്ഛൻ',
        'tharavadu': fatherTharavaduName,
        'gender': 'male',
        'is_deceased': fatherIsDeceased,
        'isDeceased': fatherIsDeceased,
      },
      'mother': {
        'name': motherName,
        'role': 'അമ്മ',
        'tharavadu': motherTharavaduName,
        'gender': 'female',
        'is_deceased': motherIsDeceased,
        'isDeceased': motherIsDeceased,
      },
      'is_initialized': true,
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (linkedHusbandUid != null && linkedHusbandUid.isNotEmpty) {
      final husbandRef = FirebaseFirestore.instance
          .collection('ft_members')
          .doc(linkedHusbandUid);
      batch.set(
          husbandRef,
          {
            'wife_uid': uid,
            'linked_spouse_uid': uid,
            'is_spouse_linked': true,
            'spouse_linked_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true));
    }

    await batch.commit();

    // 👨‍👩‍👧‍👦 Two-way automatic parent-child reciprocal linking
    FamilyLinkService().performTwoWayParentChildLinking(
      memberUid: uid,
      memberName: name,
      memberGender: gender,
      memberPhone: phoneRaw,
      memberTharavadu: motherIsBandhu ? fatherTharavaduName : motherTharavaduName,
      memberTharavaduId: selectedMotherTharavadu?['id']?.toString(),
      memberDob: '${dob.year}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
      fatherName: fatherName,
      fatherTharavaduId: selectedFatherTharavadu?['id']?.toString(),
      fatherTharavaduName: fatherTharavaduName,
      motherName: motherName,
      motherTharavaduId: selectedMotherTharavadu?['id']?.toString(),
      motherTharavaduName: motherTharavaduName,
      childrenList: serializedChildren,
    );

    // 💍 Automatic mutual spouse linking & nuclear family children sync
    if (isMarried) {
      FamilyLinkService().performAutomaticSpouseLinking(
        userUid: uid,
        userName: name,
        userGender: gender,
        isMarried: isMarried,
        userPhone: phoneRaw,
        userTharavadu: motherIsBandhu ? fatherTharavaduName : motherTharavaduName,
        userTharavaduId: selectedMotherTharavadu?['id']?.toString(),
        spouseName: wifeName,
        spousePhone: wifePhoneRaw,
        spouseTharavaduId: selectedWifeTharavadu?['id']?.toString(),
        spouseTharavaduName: wifeTharavaduName,
        explicitSpouseUid: linkedHusbandUid,
        childrenList: serializedChildren,
      );
    }

    // Trigger sibling link request
    FamilyLinkService().checkAndCreateSiblingRequestsOnRegistration(
      newMemberUid: uid,
      newMemberName: name,
      newMemberGender: gender,
      newMemberPhone: phoneRaw,
      newMemberTharavadu:
          motherIsBandhu ? fatherTharavaduName : motherTharavaduName,
      newMemberTharavaduId: selectedMotherTharavadu?['id']?.toString(),
      fatherTharavaduId: selectedFatherTharavadu?['id']?.toString(),
      fatherTharavaduName: fatherTharavaduName,
      motherTharavaduId: selectedMotherTharavadu?['id']?.toString(),
      motherTharavaduName: motherTharavaduName,
      fatherName: fatherName,
      motherName: motherName,
      siblingPhone: siblingPhone,
    );

    // Update active mock data if present
    try {
      final currentMock = MockData().currentUser;
      if (currentMock != null) {
        final updatedFamily = currentMock.familyDetails.copyWith(
          fatherName: fatherName,
          motherName: motherName,
          isFatherDeceased: fatherIsDeceased,
          isMotherDeceased: motherIsDeceased,
        );
        MockData().updateCurrentUser(currentMock.copyWith(familyDetails: updatedFamily));
      }
    } catch (_) {}

    final safeMap = sanitizeForJson(memberMap);
    await prefs.setBool('ft_is_registered', true);
    await prefs.setString('ft_member_uid', uid);
    await prefs.setString('ft_member_data', jsonEncode(safeMap));
    await prefs.setString('father_name', fatherName);
    await prefs.setString('mother_name', motherName);
    await prefs.setString('fatherName', fatherName);
    await prefs.setString('motherName', motherName);
    await RegistrationRouteHelper.persistWebSession(
      uid: uid,
      email: email,
      status: 'approved',
      isSubmitted: true,
      category: RegisteredCategory.familyTree,
    );

    return safeMap;
  }

  /// High-level form submission flow handling validations, alerts, and navigation
  static Future<void> submitFormFlow({
    required BuildContext context,
    required GlobalKey<FormState> formKey,
    required DateTime? dob,
    required TimeOfDay? birthTime,
    required String name,
    required String nickname,
    required String gender,
    required String email,
    required String phoneRaw,
    required String houseName,
    required String fatherName,
    required bool fatherIsDeceased,
    required String motherName,
    required bool motherIsDeceased,
    required String password,
    required Map<String, dynamic>? selectedFatherTharavadu,
    required Map<String, dynamic>? selectedMotherTharavadu,
    required bool isMarried,
    required bool spouseIsDeceased,
    required bool isFemale,
    required String spouseLabel,
    required String wifeName,
    required String wifePhoneRaw,
    required Map<String, dynamic>? selectedWifeTharavadu,
    required String? selectedWifeTharavaduId,
    required Map<String, dynamic>? effectiveChildrenTharavadu,
    required String? linkedHusbandUid,
    required List<Map<String, dynamic>> childrenList,
    required Uint8List? imageBytes,
    required String? networkPhotoUrl,
    required String siblingPhone,
    required void Function(Map<String, dynamic> memberData)? onRegistrationSuccess,
    required bool hideAppBar,
    required ValueChanged<bool> onLoadingChanged,
  }) async {
    if (!formKey.currentState!.validate()) return;

    final bool hasPhoto = (imageBytes != null && imageBytes.isNotEmpty) ||
        (networkPhotoUrl != null && networkPhotoUrl.trim().isNotEmpty);
    if (!hasPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'പ്രൊഫൈൽ ഫോട്ടോ നിർബന്ധമാണ്. ദയവായി നിങ്ങളുടെ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക (Profile photo is mandatory).',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final String? birthTimeString = birthTime?.format(context);
    onLoadingChanged(true);

    try {
      final safeMap = await processFullRegistration(
        context: context,
        dob: dob,
        birthTimeString: birthTimeString,
        name: name,
        nickname: nickname,
        gender: gender,
        email: email,
        phoneRaw: phoneRaw,
        houseName: houseName,
        fatherName: fatherName,
        fatherIsDeceased: fatherIsDeceased,
        motherName: motherName,
        motherIsDeceased: motherIsDeceased,
        password: password,
        selectedFatherTharavadu: selectedFatherTharavadu,
        selectedMotherTharavadu: selectedMotherTharavadu,
        isMarried: isMarried,
        spouseIsDeceased: spouseIsDeceased,
        isFemale: isFemale,
        spouseLabel: spouseLabel,
        wifeName: wifeName,
        wifePhoneRaw: wifePhoneRaw,
        selectedWifeTharavadu: selectedWifeTharavadu,
        selectedWifeTharavaduId: selectedWifeTharavaduId,
        effectiveChildrenTharavadu: effectiveChildrenTharavadu,
        linkedHusbandUid: linkedHusbandUid,
        childrenList: childrenList,
        imageBytes: imageBytes,
        networkPhotoUrl: networkPhotoUrl,
        siblingPhone: siblingPhone,
        onShowCategoryMismatch: (msg) {
          FamilyRegistrationDialogs.showCategoryMismatchDialog(context, msg);
        },
      );

      if (safeMap == null || !context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            safeMap['is_free_tier'] == true
                ? 'സൗജന്യ രജിസ്ട്രേഷൻ വിജയകരമായി പൂർത്തിയായി!'
                : 'രജിസ്ട്രേഷൻ വിജയകരമായി സമർപ്പിച്ചു!',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      if (onRegistrationSuccess != null) {
        onRegistrationSuccess(safeMap);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => FamilyTreeHomeScreen(
              memberData: safeMap,
              hideAppBar: hideAppBar,
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      onLoadingChanged(false);
    }
  }
}
