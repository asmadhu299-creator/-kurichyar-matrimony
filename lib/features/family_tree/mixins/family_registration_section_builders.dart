import 'package:flutter/material.dart';
import '../family_registration_screen.dart';
import '../widgets/registration/family_personal_details_section.dart';
import '../widgets/registration/family_parents_lineage_section.dart';
import '../widgets/registration/family_birth_sibling_section.dart';
import '../widgets/registration/family_marriage_children_section.dart';
import '../widgets/registration/family_child_item_card.dart';
import '../widgets/registration/family_category_helper.dart';
import '../widgets/registration/family_submit_button.dart';
import 'family_registration_state_mixin.dart';

/// Mixin building the individual form sections for FamilyRegistrationScreen
mixin FamilyRegistrationSectionBuilders
    on State<FamilyRegistrationScreen>, FamilyRegistrationStateMixin {
  Widget buildPersonalSection() {
    return FamilyPersonalDetailsSection(
      onPickImage: showImagePickerModal,
      imageBytes: imageBytes,
      networkPhotoUrl: networkPhotoUrl,
      nameController: nameController,
      nicknameController: nicknameController,
      selectedGender: selectedGender,
      onGenderChanged: (val) {
        setState(() {
          selectedGender = val;
          syncChildrenTharavadu();
        });
      },
      phoneController: phoneController,
      emailController: emailController,
      houseController: houseController,
      passwordController: passwordController,
      confirmPasswordController: confirmPasswordController,
      obscurePassword: obscurePassword,
      onToggleObscurePassword: () =>
          setState(() => obscurePassword = !obscurePassword),
      obscureConfirmPassword: obscureConfirmPassword,
      onToggleObscureConfirmPassword: () =>
          setState(() => obscureConfirmPassword = !obscureConfirmPassword),
    );
  }

  Widget buildLineageSection() {
    return FamilyParentsLineageSection(
      selectedFatherTharavaduId: selectedFatherTharavaduId,
      selectedMotherTharavaduId: selectedMotherTharavaduId,
      tharavaduList: tharavaduList,
      fatherNameController: fatherNameController,
      motherNameController: motherNameController,
      fatherIsDeceased: fatherIsDeceased,
      motherIsDeceased: motherIsDeceased,
      onFatherTharavaduChanged: (val) {
        setState(() {
          selectedFatherTharavaduId = val;
        });
        validateMoietySelection();
      },
      onMotherTharavaduChanged: (val) {
        setState(() {
          selectedMotherTharavaduId = val;
          if (isFemale) syncChildrenTharavadu();
        });
        validateMoietySelection();
      },
      onFatherDeceasedChanged: (val) =>
          setState(() => fatherIsDeceased = val),
      onMotherDeceasedChanged: (val) =>
          setState(() => motherIsDeceased = val),
    );
  }

  Widget buildBirthSiblingSection() {
    return FamilyBirthSiblingSection(
      dob: dob,
      birthTime: birthTime,
      onDobChanged: (d) => setState(() => dob = d),
      onBirthTimeChanged: (t) => setState(() => birthTime = t),
      siblingPhoneController: siblingPhoneController,
    );
  }

  Widget buildMarriageChildrenSection() {
    return FamilyMarriageChildrenSection(
      isMarried: isMarried,
      onIsMarriedChanged: (val) {
        setState(() {
          isMarried = val;
          if (val && childrenList.isEmpty) {
            addChild();
          }
        });
      },
      isFemale: isFemale,
      spouseLabel: spouseLabel,
      linkedHusbandUid: linkedHusbandUid,
      matchedHusbandData: matchedHusbandData,
      onUnlinkHusband: () {
        setState(() {
          linkedHusbandUid = null;
          matchedHusbandData = null;
        });
      },
      wifeNameController: wifeNameController,
      spouseNameFocusNode: spouseNameFocusNode,
      onSpouseEditingComplete: () {
        if (isFemale &&
            !isCheckingHusbandMatch &&
            linkedHusbandUid == null &&
            wifeNameController.text.trim().length >= 2) {
          checkHusbandAutoMatch(manualTrigger: false);
        }
      },
      tharavaduList: tharavaduList,
      selectedWifeTharavaduId: selectedWifeTharavaduId,
      onWifeTharavaduChanged: onWifeTharavaduChanged,
      isCheckingHusbandMatch: isCheckingHusbandMatch,
      onCheckHusbandMatch: () =>
          checkHusbandAutoMatch(manualTrigger: true),
      wifePhoneController: wifePhoneController,
      spouseIsDeceased: spouseIsDeceased,
      onSpouseDeceasedChanged: (val) =>
          setState(() => spouseIsDeceased = val),
      childrenList: childrenList,
      onAddChild: addChild,
      buildChildItem: (context, idx, child) {
        final childThData = effectiveChildrenTharavadu;
        final childThDisplay = childThData != null
            ? FamilyCategoryHelper.formatTharavaduName(childThData)
            : (isFemale
                ? 'നിങ്ങളുടെ തറവാട് തിരഞ്ഞെടുക്കുക'
                : 'ഭാര്യയുടെ തറവാട് തിരഞ്ഞെടുക്കുക');

        return FamilyChildItemCard(
          index: idx,
          child: child,
          isMarried: isMarried,
          motherTharavaduDisplay: childThDisplay,
          onRemove: () => removeChild(idx),
          onGenderChanged: (g) => setState(() => child['gender'] = g),
          onDobChanged: (d) => setState(() => child['dob'] = d),
          onTimeChanged: (t) => setState(() => child['time'] = t),
          onDeceasedChanged: (val) =>
              setState(() => child['is_deceased'] = val),
        );
      },
    );
  }

  Widget buildSubmitButton() {
    return FamilySubmitButton(
      isLoading: isLoading,
      onSubmit: submitForm,
    );
  }
}
