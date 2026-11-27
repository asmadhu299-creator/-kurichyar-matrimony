import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';
import '../family_registration_screen.dart';
import '../services/family_matrimony_prefill_service.dart';
import '../services/family_user_data_mapper.dart';
import '../services/family_husband_link_coordinator.dart';
import '../services/family_registration_submit_service.dart';
import '../services/family_image_picker_helper.dart';
import '../widgets/registration/family_category_helper.dart';
import '../widgets/registration/family_registration_dialogs.dart';

/// Mixin encapsulating state, controllers, tharavadu streams, and linking logic
/// for FamilyRegistrationScreen
mixin FamilyRegistrationStateMixin on State<FamilyRegistrationScreen> {
  final formKey = GlobalKey<FormState>();

  // 1. Personal & Contact Controllers
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final nicknameController = TextEditingController();
  final phoneController = TextEditingController();
  final houseController = TextEditingController();
  final fatherNameController = TextEditingController();
  final motherNameController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final siblingPhoneController = TextEditingController();

  String selectedGender = 'Male';
  bool get isFemale => selectedGender == 'Female';
  String get spouseLabel => isFemale ? 'ഭർത്താവിന്റെ' : 'ഭാര്യയുടെ';

  // 2. Marriage & Spouse
  bool isMarried = false;
  final wifeNameController = TextEditingController();
  final wifePhoneController = TextEditingController();
  final spouseNameFocusNode = FocusNode();
  String? selectedWifeTharavaduId;

  // Deceased Flags
  bool fatherIsDeceased = false;
  bool motherIsDeceased = false;
  bool spouseIsDeceased = false;

  // Smart Family Linking State
  bool isCheckingHusbandMatch = false;
  String? linkedHusbandUid;
  Map<String, dynamic>? matchedHusbandData;
  final Set<String> skippedHusbandDocIds = {};

  Map<String, dynamic>? get selectedWifeTharavadu =>
      tharavaduList.firstWhere(
        (t) => t['id']?.toString() == selectedWifeTharavaduId,
        orElse: () => {},
      ).isEmpty
          ? null
          : tharavaduList.firstWhere(
              (t) => t['id']?.toString() == selectedWifeTharavaduId);

  Map<String, dynamic>? get effectiveChildrenTharavadu =>
      isFemale ? selectedMotherTharavadu : selectedWifeTharavadu;

  // 3. Children Management
  List<Map<String, dynamic>> childrenList = [];

  void addChild([Map<String, dynamic>? effectiveTharavadu]) {
    final tData = effectiveTharavadu ?? effectiveChildrenTharavadu;
    setState(() {
      childrenList.add({
        'name_controller': TextEditingController(),
        'phone_controller': TextEditingController(),
        'gender': 'Male',
        'dob': null,
        'time': null,
        'is_deceased': false,
        'tharavadu': tData != null
            ? FamilyCategoryHelper.formatTharavaduName(tData)
            : '',
        'tharavadu_id': tData?['id']?.toString() ?? '',
        'tharavadu_sub_name': tData?['sub_name']?.toString() ?? '',
      });
    });
  }

  void removeChild(int index) {
    if (index >= 0 && index < childrenList.length) {
      setState(() {
        (childrenList[index]['name_controller'] as TextEditingController).dispose();
        (childrenList[index]['phone_controller'] as TextEditingController?)?.dispose();
        childrenList.removeAt(index);
      });
    }
  }

  void syncChildrenTharavadu([Map<String, dynamic>? effectiveTharavadu]) {
    final tData = effectiveTharavadu ?? effectiveChildrenTharavadu;
    final tName =
        tData != null ? FamilyCategoryHelper.formatTharavaduName(tData) : '';
    final tId = tData?['id']?.toString() ?? '';
    final tSub = tData?['sub_name']?.toString() ?? '';

    for (var c in childrenList) {
      c['tharavadu'] = tName;
      c['tharavadu_id'] = tId;
      c['tharavadu_sub_name'] = tSub;
    }
  }

  void onWifeTharavaduChanged(String? val) {
    setState(() {
      selectedWifeTharavaduId = val;
      if (!isFemale) syncChildrenTharavadu();
    });
    if (isFemale &&
        !isCheckingHusbandMatch &&
        linkedHusbandUid == null &&
        val != null &&
        val.isNotEmpty &&
        wifeNameController.text.trim().length >= 2) {
      checkHusbandAutoMatch(manualTrigger: false);
    }
  }

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  // 4. Tharavadu / Clan Lineage
  List<Map<String, dynamic>> tharavaduList = [];
  bool isLoadingTharavadu = true;
  StreamSubscription? tharavaduSub;

  String? selectedFatherTharavaduId;
  String? selectedMotherTharavaduId;

  Map<String, dynamic>? get selectedFatherTharavadu {
    if (selectedFatherTharavaduId == null) return null;
    try {
      final res = tharavaduList.firstWhere(
        (t) => t['id']?.toString() == selectedFatherTharavaduId,
      );
      return res.isNotEmpty ? res : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? get selectedMotherTharavadu {
    if (selectedMotherTharavaduId == null) return null;
    try {
      final res = tharavaduList.firstWhere(
        (t) => t['id']?.toString() == selectedMotherTharavaduId,
      );
      return res.isNotEmpty ? res : null;
    } catch (_) {
      return null;
    }
  }

  void validateMoietySelection([BuildContext? ctx]) {
    final targetContext = ctx ?? context;
    if (selectedFatherTharavadu == null || selectedMotherTharavadu == null) {
      return;
    }
    final String fatherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedFatherTharavadu ?? {});
    final String motherTharavaduName =
        FamilyCategoryHelper.formatTharavaduName(selectedMotherTharavadu ?? {});

    if (fatherTharavaduName.isNotEmpty &&
        motherTharavaduName.isNotEmpty &&
        fatherTharavaduName == motherTharavaduName &&
        !motherTharavaduName.contains('മറ്റ്')) {
      ScaffoldMessenger.of(targetContext).showSnackBar(
        const SnackBar(
          content: Text('അമ്മയുടെയും അച്ഛന്റെയും തറവാട് ഒന്നാവാൻ പാടില്ല'),
        ),
      );
      return;
    }

    final String fatherCat =
        FamilyCategoryHelper.getCategory(selectedFatherTharavadu);
    final String motherCat =
        FamilyCategoryHelper.getCategory(selectedMotherTharavadu);

    if (fatherCat.isNotEmpty && motherCat.isNotEmpty) {
      final validation =
          FamilyCategoryHelper.validateParentsCategory(fatherCat, motherCat);
      if (validation['isValid'] != true) {
        FamilyRegistrationDialogs.showCategoryMismatchDialog(
            targetContext, validation['message']?.toString() ?? '');
      }
    }
  }

  void onSpouseNameFocusChange() {
    if (!spouseNameFocusNode.hasFocus &&
        isFemale &&
        isMarried &&
        linkedHusbandUid == null &&
        wifeNameController.text.trim().length >= 2) {
      checkHusbandAutoMatch(manualTrigger: false);
    }
  }

  // 5. Profile Photo & Dates
  Uint8List? imageBytes;
  String? networkPhotoUrl;
  DateTime? dob;
  TimeOfDay? birthTime;

  bool isLoading = false;
  bool isFetchingExistingData = true;

  String? rawFatherTharavaduVal;
  String? rawMotherTharavaduVal;
  String? rawSpouseTharavaduVal;

  @override
  void initState() {
    super.initState();
    spouseNameFocusNode.addListener(onSpouseNameFocusChange);
    fetchTharavaduList();
    fetchExistingMatrimonyData();
  }

  void fetchTharavaduList() {
    try {
      applyRawTharavaduList(TharavaduService.tharavadList);
      tharavaduSub =
          TharavaduService.instance.liveRawListStream.listen((list) {
        if (mounted) {
          applyRawTharavaduList(list);
        }
      }, onError: (e) {
        debugPrint('[fetchTharavaduList] Stream error: $e');
      });
    } catch (e) {
      debugPrint('[fetchTharavaduList] error: $e');
    }
  }

  void applyRawTharavaduList(List<Map<String, dynamic>> raw) {
    final uniqueList = FamilyCategoryHelper.parseRawTharavaduList(raw);
    if (mounted) {
      setState(() {
        tharavaduList = uniqueList;
        isLoadingTharavadu = false;
        matchUserTharavaduSelections();
      });
    }
  }

  void matchUserTharavaduSelections() {
    FamilyMatrimonyPrefillService.matchUserSelections(
      tharavaduList: tharavaduList,
      rawFatherVal: rawFatherTharavaduVal,
      rawMotherVal: rawMotherTharavaduVal,
      rawSpouseVal: rawSpouseTharavaduVal,
      currentFatherId: selectedFatherTharavaduId,
      currentMotherId: selectedMotherTharavaduId,
      currentSpouseId: selectedWifeTharavaduId,
      onFatherMatched: (id) => selectedFatherTharavaduId = id,
      onMotherMatched: (id) => selectedMotherTharavaduId = id,
      onSpouseMatched: (id) => selectedWifeTharavaduId = id,
    );
  }

  Future<void> fetchExistingMatrimonyData() async {
    try {
      FamilyUserDataMapper.prefillInitialParams(
        initialName: widget.initialName,
        initialEmail: widget.initialEmail,
        initialPhotoUrl: widget.initialPhotoUrl,
        nameController: nameController,
        emailController: emailController,
        phoneController: phoneController,
        houseController: houseController,
        fatherNameController: fatherNameController,
        motherNameController: motherNameController,
        onPhotoUrl: (url) => networkPhotoUrl = url,
        onDob: (d) => dob ??= d,
        onFatherDeceased: (v) => fatherIsDeceased = v,
        onMotherDeceased: (v) => motherIsDeceased = v,
      );

      final userData =
          await FamilyMatrimonyPrefillService.fetchExistingMatrimonyData(
        fallbackPhone: phoneController.text.trim(),
        fallbackEmail: emailController.text.trim(),
      );

      if (userData != null && mounted) {
        setState(() {
          FamilyUserDataMapper.applyUserDataToControllers(
            data: userData,
            nameController: nameController,
            nicknameController: nicknameController,
            emailController: emailController,
            phoneController: phoneController,
            houseController: houseController,
            fatherNameController: fatherNameController,
            motherNameController: motherNameController,
            wifeNameController: wifeNameController,
            wifePhoneController: wifePhoneController,
            callbacks: FamilyPrefillCallbacks(
              onGenderChanged: (g) {
                selectedGender = g;
                syncChildrenTharavadu();
              },
              onDobChanged: (d) => dob = d,
              onBirthTimeChanged: (t) => birthTime = t,
              onPhotoUrlChanged: (p) => networkPhotoUrl = p,
              onFatherDeceasedChanged: (v) => fatherIsDeceased = v,
              onMotherDeceasedChanged: (v) => motherIsDeceased = v,
              onSpouseDeceasedChanged: (v) => spouseIsDeceased = v,
              onMarriedChanged: (v) => isMarried = v,
              onRawFatherTharavadu: (v) => rawFatherTharavaduVal = v,
              onRawMotherTharavadu: (v) => rawMotherTharavaduVal = v,
              onRawSpouseTharavadu: (v) => rawSpouseTharavaduVal = v,
            ),
          );
          matchUserTharavaduSelections();
        });
      }
    } catch (e) {
      debugPrint('Error fetching existing user data: $e');
    } finally {
      if (mounted) {
        setState(() {
          isFetchingExistingData = false;
        });
      }
    }
  }

  @override
  void dispose() {
    tharavaduSub?.cancel();
    tharavaduSub = null;
    spouseNameFocusNode.removeListener(onSpouseNameFocusChange);
    spouseNameFocusNode.dispose();
    nameController.dispose();
    emailController.dispose();
    nicknameController.dispose();
    phoneController.dispose();
    houseController.dispose();
    fatherNameController.dispose();
    motherNameController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    siblingPhoneController.dispose();
    wifeNameController.dispose();
    wifePhoneController.dispose();
    for (var c in childrenList) {
      (c['name_controller'] as TextEditingController).dispose();
      (c['phone_controller'] as TextEditingController?)?.dispose();
    }
    super.dispose();
  }

  void showImagePickerModal() {
    FamilyRegistrationDialogs.showImagePickerModal(
      context,
      onPickGallery: () => pickImage(ImageSource.gallery),
      onPickCamera: () => pickImage(ImageSource.camera),
      onSelectSource: pickImage,
    );
  }

  Future<void> pickImage([ImageSource source = ImageSource.gallery]) async {
    final bytes = await FamilyImagePickerHelper.pickAndCompressImage(source);
    if (bytes != null && mounted) {
      setState(() {
        imageBytes = bytes;
        networkPhotoUrl = null;
      });
    }
  }

  Future<void> checkHusbandAutoMatch({bool manualTrigger = false}) async {
    await FamilyHusbandLinkCoordinator.checkAutoMatch(
      context: context,
      isFemale: isFemale,
      isMarried: isMarried,
      linkedHusbandUid: linkedHusbandUid,
      wifeName: wifeNameController.text.trim(),
      selectedWifeTharavaduId: selectedWifeTharavaduId,
      selectedMotherTharavaduId: selectedMotherTharavaduId,
      selectedWifeTharavadu: selectedWifeTharavadu,
      selectedMotherTharavadu: selectedMotherTharavadu,
      herName: nameController.text.trim(),
      phone: phoneController.text.trim(),
      childrenList: childrenList,
      skippedDocIds: skippedHusbandDocIds,
      manualTrigger: manualTrigger,
      onCheckingChanged: (val) {
        if (mounted) setState(() => isCheckingHusbandMatch = val);
      },
      onConfirmLink: (husbandDocId, husbandData, wifePhone, extractedChildren) {
        if (mounted) {
          setState(() {
            linkedHusbandUid = husbandDocId;
            matchedHusbandData = husbandData;
            if (phoneController.text.trim().isEmpty) {
              phoneController.text = wifePhone;
            }
            if (childrenList.isEmpty && extractedChildren.isNotEmpty) {
              childrenList = extractedChildren;
            }
          });
        }
      },
    );
  }

  Future<void> submitForm() async {
    final bool hasPhoto = (imageBytes != null && imageBytes!.isNotEmpty) ||
        (networkPhotoUrl != null && networkPhotoUrl!.trim().isNotEmpty);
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

    await FamilyRegistrationSubmitService.submitFormFlow(
      context: context,
      formKey: formKey,
      dob: dob,
      birthTime: birthTime,
      name: nameController.text.trim(),
      nickname: nicknameController.text.trim(),
      gender: selectedGender,
      email: emailController.text.trim(),
      phoneRaw: phoneController.text.trim(),
      houseName: houseController.text.trim(),
      fatherName: fatherNameController.text.trim(),
      fatherIsDeceased: fatherIsDeceased,
      motherName: motherNameController.text.trim(),
      motherIsDeceased: motherIsDeceased,
      password: passwordController.text.trim(),
      selectedFatherTharavadu: selectedFatherTharavadu,
      selectedMotherTharavadu: selectedMotherTharavadu,
      isMarried: isMarried,
      spouseIsDeceased: spouseIsDeceased,
      isFemale: isFemale,
      spouseLabel: spouseLabel,
      wifeName: wifeNameController.text.trim(),
      wifePhoneRaw: isMarried ? wifePhoneController.text.trim() : '',
      selectedWifeTharavadu: selectedWifeTharavadu,
      selectedWifeTharavaduId: selectedWifeTharavaduId,
      effectiveChildrenTharavadu: effectiveChildrenTharavadu,
      linkedHusbandUid: linkedHusbandUid,
      childrenList: childrenList,
      imageBytes: imageBytes,
      networkPhotoUrl: networkPhotoUrl,
      siblingPhone: siblingPhoneController.text.trim(),
      onRegistrationSuccess: widget.onRegistrationSuccess,
      hideAppBar: widget.hideAppBar,
      onLoadingChanged: (val) {
        if (mounted) setState(() => isLoading = val);
      },
    );
  }
}
