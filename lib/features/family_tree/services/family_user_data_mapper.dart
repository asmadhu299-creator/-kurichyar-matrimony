import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:kurichiyar_matrimony/core/utils/email_helper.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/core/utils/photo_helper.dart';
import '../family_tree_constants.dart';
import 'family_matrimony_prefill_service.dart';

export 'family_matrimony_prefill_service.dart' show FamilyPrefillCallbacks;

/// Maps raw data dictionaries to TextEditingControllers and invokes state callbacks
class FamilyUserDataMapper {
  /// Initial local fast prefill from widget params, auth credentials, and active mock user
  static void prefillInitialParams({
    String? initialName,
    String? initialEmail,
    String? initialPhotoUrl,
    required TextEditingController nameController,
    required TextEditingController emailController,
    required TextEditingController phoneController,
    required TextEditingController houseController,
    required TextEditingController fatherNameController,
    required TextEditingController motherNameController,
    required ValueChanged<String> onPhotoUrl,
    required ValueChanged<DateTime> onDob,
    required ValueChanged<bool> onFatherDeceased,
    required ValueChanged<bool> onMotherDeceased,
  }) {
    if (initialName != null && initialName.isNotEmpty) {
      nameController.text = initialName;
    }
    final safeEmail = getSafeEmail(initialEmail);
    if (safeEmail.isNotEmpty) {
      emailController.text = safeEmail;
    }
    if (initialPhotoUrl != null && initialPhotoUrl.isNotEmpty) {
      onPhotoUrl(initialPhotoUrl);
    }

    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser != null) {
      if (nameController.text.trim().isEmpty &&
          fbUser.displayName != null &&
          fbUser.displayName!.trim().isNotEmpty) {
        nameController.text = fbUser.displayName!.trim();
      }
      final safeFbEmail = getSafeEmail(fbUser.email);
      if (emailController.text.trim().isEmpty && safeFbEmail.isNotEmpty) {
        emailController.text = safeFbEmail;
      }
      if (phoneController.text.trim().isEmpty &&
          fbUser.phoneNumber != null &&
          fbUser.phoneNumber!.trim().isNotEmpty) {
        phoneController.text = fbUser.phoneNumber!.trim();
      }
      if (fbUser.photoURL != null && fbUser.photoURL!.isNotEmpty) {
        onPhotoUrl(fbUser.photoURL!);
      }
    }

    final me = MockData().currentUser;
    if (me != null) {
      if (nameController.text.trim().isEmpty && me.name.isNotEmpty) {
        nameController.text = me.name;
      }
      final phone = getEffectiveUserPhone();
      if (phone != null &&
          phone.isNotEmpty &&
          phoneController.text.trim().isEmpty) {
        phoneController.text = phone;
      }
      if (me.familyDetails.houseName != null &&
          me.familyDetails.houseName!.isNotEmpty &&
          houseController.text.trim().isEmpty) {
        houseController.text = me.familyDetails.houseName!;
      }
      if (me.familyDetails.fatherName != null &&
          me.familyDetails.fatherName!.isNotEmpty &&
          fatherNameController.text.trim().isEmpty) {
        fatherNameController.text = me.familyDetails.fatherName!;
      }
      if (me.familyDetails.motherName != null &&
          me.familyDetails.motherName!.isNotEmpty &&
          motherNameController.text.trim().isEmpty) {
        motherNameController.text = me.familyDetails.motherName!;
      }
      if (me.dob != null) {
        onDob(me.dob!);
      }
      if (me.familyDetails.isFatherDeceased) {
        onFatherDeceased(true);
      }
      if (me.familyDetails.isMotherDeceased) {
        onMotherDeceased(true);
      }
    }
  }

  /// Maps fetched user profile data to text controllers and invokes state callbacks
  static void applyUserDataToControllers({
    required Map<String, dynamic> data,
    required TextEditingController nameController,
    required TextEditingController nicknameController,
    required TextEditingController emailController,
    required TextEditingController phoneController,
    required TextEditingController houseController,
    required TextEditingController fatherNameController,
    required TextEditingController motherNameController,
    required TextEditingController wifeNameController,
    required TextEditingController wifePhoneController,
    required FamilyPrefillCallbacks callbacks,
  }) {
    // 1. Name
    final nameVal = data['full_name'] ??
        data['fullName'] ??
        data['name'] ??
        data['userName'] ??
        data['displayName'] ??
        data['user_name'];
    if (nameVal != null && nameVal.toString().trim().isNotEmpty) {
      nameController.text = nameVal.toString().trim();
    }

    // 2. Nickname
    final nickVal = data['nickname'] ?? data['nick_name'] ?? data['pet_name'];
    if (nickVal != null && nickVal.toString().trim().isNotEmpty) {
      nicknameController.text = nickVal.toString().trim();
    }

    // 3. Email
    final emailVal = data['email'] ??
        data['contact_email'] ??
        data['mail'] ??
        data['user_email'];
    if (emailVal != null && emailVal.toString().trim().isNotEmpty) {
      final safe = getSafeEmail(emailVal.toString().trim());
      if (safe.isNotEmpty) emailController.text = safe;
    }

    // 4. Phone
    final phoneVal = data['phone'] ??
        data['phone_number'] ??
        data['phoneNumber'] ??
        data['mobile'] ??
        data['contact_number'] ??
        data['mobile_number'];
    if (phoneVal != null && phoneVal.toString().trim().isNotEmpty) {
      phoneController.text = phoneVal.toString().trim();
    }

    // 5. House Name
    final houseVal = data['house_name'] ??
        data['houseName'] ??
        data['house'] ??
        data['address'] ??
        data['family_name'] ??
        data['residential_address'] ??
        data['home_name'];
    if (houseVal != null && houseVal.toString().trim().isNotEmpty) {
      houseController.text = houseVal.toString().trim();
    }

    // 6. Gender
    final genderVal = data['gender'] ?? data['sex'];
    if (genderVal != null) {
      final g = genderVal.toString().trim().toLowerCase();
      if (g.contains('fem') ||
          g.contains('സ്ത്രീ') ||
          g.contains('bride') ||
          g == 'f') {
        callbacks.onGenderChanged?.call('Female');
      } else if (g.contains('male') ||
          g.contains('പുരുഷൻ') ||
          g.contains('groom') ||
          g == 'm') {
        callbacks.onGenderChanged?.call('Male');
      }
    }

    // 7. DOB & Time
    final dobVal = data['dob'] ?? data['date_of_birth'] ?? data['birth_date'];
    final parsed = FamilyDateTimeParser.parseDateTime(dobVal);
    if (parsed != null) callbacks.onDobChanged?.call(parsed);

    final btVal =
        data['birth_time'] ?? data['birthTime'] ?? data['time_of_birth'];
    final parsedTime = FamilyDateTimeParser.parseTimeOfDay(btVal);
    if (parsedTime != null) callbacks.onBirthTimeChanged?.call(parsedTime);

    // 8. Photo
    final safePhoto = getSafePhotoUrl(data);
    if (safePhoto.isNotEmpty) {
      callbacks.onPhotoUrlChanged?.call(safePhoto);
    } else {
      final photo = data['profile_photo'] ??
          data['profilePhoto'] ??
          data['profile_photo_url'] ??
          data['profilePhotoUrl'] ??
          data['photo_url'] ??
          data['photoUrl'] ??
          data['image_url'] ??
          data['imageUrl'] ??
          data['post_image_url'] ??
          data['postImageUrl'] ??
          data['media_url'] ??
          data['mediaUrl'] ??
          data['profile_image'] ??
          data['profileImage'] ??
          data['avatar'] ??
          data['avatar_url'] ??
          data['avatarUrl'] ??
          data['picture'] ??
          data['image'];
      if (photo != null && photo.toString().trim().isNotEmpty) {
        callbacks.onPhotoUrlChanged?.call(photo.toString().trim());
      }
    }

    // 9. Parents
    String? resolvedFatherName;
    if (data['father_name'] != null && data['father_name'].toString().trim().isNotEmpty) {
      resolvedFatherName = data['father_name'].toString().trim();
    } else if (data['fatherName'] != null && data['fatherName'].toString().trim().isNotEmpty) {
      resolvedFatherName = data['fatherName'].toString().trim();
    } else if (data['father_full_name'] != null && data['father_full_name'].toString().trim().isNotEmpty) {
      resolvedFatherName = data['father_full_name'].toString().trim();
    } else if (data['father'] is Map) {
      final fMap = data['father'] as Map;
      resolvedFatherName = (fMap['name'] ?? fMap['full_name'] ?? fMap['father_name'])?.toString().trim();
    } else if (data['father'] != null && data['father'].toString().trim().isNotEmpty) {
      resolvedFatherName = data['father'].toString().trim();
    }
    if (resolvedFatherName != null && resolvedFatherName.isNotEmpty) {
      fatherNameController.text = resolvedFatherName;
    }
    final bool isFatherDeceased = data['father_is_deceased'] == true ||
        data['is_father_deceased'] == true ||
        data['father_is_deceased'] == 'true' ||
        (data['father'] is Map && (data['father']['is_deceased'] == true || data['father']['isDeceased'] == true));
    if (isFatherDeceased) {
      callbacks.onFatherDeceasedChanged?.call(true);
    }

    String? resolvedMotherName;
    if (data['mother_name'] != null && data['mother_name'].toString().trim().isNotEmpty) {
      resolvedMotherName = data['mother_name'].toString().trim();
    } else if (data['motherName'] != null && data['motherName'].toString().trim().isNotEmpty) {
      resolvedMotherName = data['motherName'].toString().trim();
    } else if (data['mother_full_name'] != null && data['mother_full_name'].toString().trim().isNotEmpty) {
      resolvedMotherName = data['mother_full_name'].toString().trim();
    } else if (data['mother'] is Map) {
      final mMap = data['mother'] as Map;
      resolvedMotherName = (mMap['name'] ?? mMap['full_name'] ?? mMap['mother_name'])?.toString().trim();
    } else if (data['mother'] != null && data['mother'].toString().trim().isNotEmpty) {
      resolvedMotherName = data['mother'].toString().trim();
    }
    if (resolvedMotherName != null && resolvedMotherName.isNotEmpty) {
      motherNameController.text = resolvedMotherName;
    }
    final bool isMotherDeceased = data['mother_is_deceased'] == true ||
        data['is_mother_deceased'] == true ||
        data['mother_is_deceased'] == 'true' ||
        (data['mother'] is Map && (data['mother']['is_deceased'] == true || data['mother']['isDeceased'] == true));
    if (isMotherDeceased) {
      callbacks.onMotherDeceasedChanged?.call(true);
    }

    // 10. Tharavadus
    final fatherTharVal = (data['father_tharavadu_id'] ??
            data['father_clan_id'] ??
            data['father_tharavadu'] ??
            data['fatherTharavadu'] ??
            data['father_tharavadu_name'] ??
            data['father_clan'] ??
            data['panthi_tharavadu'])
        ?.toString();
    if (fatherTharVal != null && fatherTharVal.isNotEmpty) {
      callbacks.onRawFatherTharavadu?.call(fatherTharVal);
    }

    final motherTharVal = (data['mother_tharavadu_id'] ??
            data['mother_clan_id'] ??
            data['mother_tharavadu'] ??
            data['motherTharavadu'] ??
            data['mother_tharavadu_name'] ??
            data['mother_clan'] ??
            data['bandhu_tharavadu'] ??
            data['primary_tharavadu'] ??
            data['tharavadu'])
        ?.toString();
    if (motherTharVal != null && motherTharVal.isNotEmpty) {
      callbacks.onRawMotherTharavadu?.call(motherTharVal);
    }

    // 11. Marital status & Spouse
    bool isUserMarried = false;
    if (data['is_married'] == true ||
        data['isMarried'] == true ||
        data['is_married'] == 'true') {
      isUserMarried = true;
    } else if (data['marital_status'] != null ||
        data['maritalStatus'] != null) {
      final ms = (data['marital_status'] ?? data['maritalStatus'])
          .toString()
          .trim()
          .toLowerCase();
      if (ms.isNotEmpty &&
          ms != 'single' &&
          ms != 'unmarried' &&
          ms != 'never_married' &&
          !ms.contains('അവിവാഹിതൻ') &&
          !ms.contains('അവിവാഹിത')) {
        isUserMarried = true;
      }
    }
    if (isUserMarried) callbacks.onMarriedChanged?.call(true);

    if (isUserMarried) {
      final spName =
          data['spouse_name'] ?? data['wife_name'] ?? data['husband_name'];
      if (spName != null && spName.toString().trim().isNotEmpty) {
        wifeNameController.text = spName.toString().trim();
      }

      final spPhone =
          data['spouse_phone'] ?? data['wife_phone'] ?? data['husband_phone'];
      if (spPhone != null && spPhone.toString().trim().isNotEmpty) {
        wifePhoneController.text = spPhone.toString().trim();
      }

      if (data['spouse_is_deceased'] == true ||
          data['is_spouse_deceased'] == true ||
          data['wife_is_deceased'] == true ||
          data['husband_is_deceased'] == true) {
        callbacks.onSpouseDeceasedChanged?.call(true);
      }

      final spTharVal = (data['spouse_tharavadu_id'] ??
              data['wife_tharavadu_id'] ??
              data['husband_tharavadu_id'] ??
              data['spouse_tharavadu_name'] ??
              data['wife_tharavadu_name'] ??
              data['husband_tharavadu_name'])
          ?.toString();
      if (spTharVal != null && spTharVal.isNotEmpty) {
        callbacks.onRawSpouseTharavadu?.call(spTharVal);
      }
    }
  }
}

