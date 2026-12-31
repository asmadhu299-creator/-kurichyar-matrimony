import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import '../../core/services/photo_quality_validator_service.dart';
import '../../core/services/app_image_picker.dart';
import '../../core/widgets/portrait_image_cropper_dialog.dart';
import '../clan_feed/tharavadu_list.dart';
import 'wedding_success_page.dart';
import 'edit_profile_sheet.dart';
import '../../core/utils/age_preference_helper.dart';
import '../../core/utils/email_helper.dart';
import 'services/drawer_profile_cache.dart';

mixin EditProfileStateMixin<T extends StatefulWidget>
    on State<EditProfileSheet> {
  bool isLoading = true;
  bool isSaving = false;
  bool isUploadingPhoto = false;
  bool isUploadingFullLengthPhoto = false;
  bool allowPhotoInAds = false;
  MaritalStatus? selectedMaritalStatus;
  bool isMarriedSelected = false;

  String currentPhotoUrl = '';
  final photoUrlController = TextEditingController();

  String currentFullLengthPhotoUrl = '';
  final fullLengthPhotoUrlController = TextEditingController();

  String currentAdditionalPhotoUrl = '';
  final additionalPhotoUrlController = TextEditingController();
  bool isUploadingAdditionalPhoto = false;

  Set<String> _photoSyncDocIds() {
    final rawEmail = emailController.text.trim().isNotEmpty
        ? emailController.text.trim()
        : (widget.user.email.trim().isNotEmpty
            ? widget.user.email.trim()
            : (FirebaseAuth.instance.currentUser?.email ?? '').trim());
    final cleanEmail = getSafeEmail(rawEmail).trim().toLowerCase();
    final cleanUid = widget.user.id.trim();
    return <String>{
      if (cleanUid.isNotEmpty) cleanUid,
      if (cleanEmail.contains('@')) cleanEmail,
    };
  }

  Map<String, dynamic> _pendingPhotoModerationFields() => {
        'photo_review_status': 'pending_review',
        'photo_moderation_status': 'pending_review',
        'photo_status': 'pending_review',
        'is_registration_photo_pending': true,
        'photo_uploaded_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

  final formKey = GlobalKey<FormState>();

  // Form Controllers
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final dobController = TextEditingController();
  DateTime? selectedDob;
  Gender? selectedGender;

  int? selectedFatherClanId;
  int? selectedMotherClanId;

  bool hasFamilyRestriction = false;
  final mothersTarawadController = TextEditingController();
  List<Clan> selectedRestrictedFamilies = [];

  // Editable controllers
  final ageController = TextEditingController();
  final locationController = TextEditingController();
  final educationController = TextEditingController();
  final occupationController = TextEditingController();
  final phoneController = TextEditingController();
  final publicDisplayNumberController = TextEditingController();

  final fatherNameController = TextEditingController();
  final motherNameController = TextEditingController();
  final houseNameController = TextEditingController();
  final heightController = TextEditingController();
  final weightController = TextEditingController();
  final bloodGroupController = TextEditingController();
  final physicalStatusController = TextEditingController();
  final bioController = TextEditingController();

  // Partner Preferences
  final prefAgeMinController = TextEditingController();
  final prefAgeMaxController = TextEditingController();
  final prefEducationController = TextEditingController();
  final prefLocationController = TextEditingController();
  final prefOccupationController = TextEditingController();

  bool isFatherDeceased = false;
  bool isMotherDeceased = false;

  List<Map<String, dynamic>> pendingRequests = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? editRequestsSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? firestoreUserDocSub;

  @override
  void initState() {
    super.initState();
    currentPhotoUrl = widget.user.photoUrl;
    photoUrlController.text = currentPhotoUrl;
    currentFullLengthPhotoUrl = widget.user.fullLengthPhotoUrl ?? '';
    fullLengthPhotoUrlController.text = currentFullLengthPhotoUrl;
    if (widget.user.additionalPhotos.isNotEmpty) {
      currentAdditionalPhotoUrl = widget.user.additionalPhotos.first;
      additionalPhotoUrlController.text = currentAdditionalPhotoUrl;
    }
    populateControllers(widget.user);
    fetchLatestData();
    fetchPendingRequests();
    subscribeToRealtimeSync();
  }

  Future<void> subscribeToRealtimeSync() async {
    // 1. Cached one-time fetch using Source.serverAndCache
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.id)
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists && doc.data() != null && mounted && !isSaving) {
        final data = Map<String, dynamic>.from(doc.data()!);
        data['id'] = widget.user.id;
        final updated = UserProfile.fromMap(data);
        if (updated.photoUrl.isNotEmpty && updated.photoUrl != currentPhotoUrl) {
          setState(() {
            currentPhotoUrl = updated.photoUrl;
            photoUrlController.text = updated.photoUrl;
          });
        }
        final updatedFullLength = updated.fullLengthPhotoUrl ?? '';
        if (updatedFullLength.isNotEmpty && updatedFullLength != currentFullLengthPhotoUrl) {
          setState(() {
            currentFullLengthPhotoUrl = updatedFullLength;
            fullLengthPhotoUrlController.text = updatedFullLength;
          });
        }
        final updatedAdditional = updated.additionalPhotos.isNotEmpty
            ? updated.additionalPhotos.first
            : '';
        if (updatedAdditional.isNotEmpty &&
            updatedAdditional != currentAdditionalPhotoUrl) {
          setState(() {
            currentAdditionalPhotoUrl = updatedAdditional;
            additionalPhotoUrlController.text = updatedAdditional;
          });
        }
      }
    } catch (e) {
      debugPrint('Firestore edit profile fetch note: $e');
    }

    // 2. Firestore edit requests listener
    try {
      editRequestsSub?.cancel();
      editRequestsSub = FirebaseFirestore.instance
          .collection('profile_edit_requests')
          .where('user_id', isEqualTo: widget.user.id)
          .snapshots()
          .listen((snap) {
            fetchPendingRequests();
            fetchLatestData();
          });
    } catch (e) {
      debugPrint('Realtime profile edit sync error: $e');
    }
  }

  Future<void> fetchPendingRequests() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('profile_edit_requests')
          .where('user_id', isEqualTo: widget.user.id)
          .where('status', isEqualTo: 'pending')
          .get()
          .timeout(const Duration(seconds: 4));

      if (mounted) {
        setState(() {
          pendingRequests = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching pending edit requests: $e');
    }
  }

  void populateControllers(
    UserProfile profile, [
    Map<String, dynamic>? rawResponse,
  ]) {
    nameController.text =
        (rawResponse?['full_name'] ??
                rawResponse?['name'] ??
                profile.name ??
                '')
            .toString();

    final authUser = FirebaseAuth.instance.currentUser;
    final rawDbEmail = (rawResponse?['email'] ?? profile.email ?? '').toString();
    final safeDbEmail = getSafeEmail(rawDbEmail);
    final safeAuthEmail = getSafeEmail(authUser?.email);
    emailController.text = safeDbEmail.isNotEmpty
        ? safeDbEmail
        : safeAuthEmail;

    final rawDobVal = rawResponse?['date_of_birth'] ?? rawResponse?['dob'];
    if (rawDobVal != null) {
      if (rawDobVal is Timestamp) {
        selectedDob = rawDobVal.toDate();
      } else if (rawDobVal is DateTime) {
        selectedDob = rawDobVal;
      } else {
        final str = rawDobVal.toString().trim();
        final dateOnly = str.contains('T')
            ? str.split('T')[0]
            : (str.contains(' ') ? str.split(' ')[0] : str);
        selectedDob = DateTime.tryParse(dateOnly) ?? DateTime.tryParse(str);
      }
    } else {
      selectedDob = profile.dob;
    }
    if (selectedDob != null) {
      dobController.text =
          '${selectedDob!.day.toString().padLeft(2, '0')}/${selectedDob!.month.toString().padLeft(2, '0')}/${selectedDob!.year}';
    } else {
      dobController.text = '';
    }

    ageController.text = profile.age > 0
        ? profile.age.toString()
        : (rawResponse?['age']?.toString() ?? '');

    selectedGender = profile.gender;
    final rawGenderStr = rawResponse?['gender']?.toString().toLowerCase();
    if (rawGenderStr == 'male') selectedGender = Gender.male;
    if (rawGenderStr == 'female') selectedGender = Gender.female;

    currentPhotoUrl =
        (rawResponse?['photo_url'] ??
                rawResponse?['profile_photo'] ??
                rawResponse?['avatar_url'] ??
                profile.photoUrl ??
                '')
            .toString();
    photoUrlController.text = currentPhotoUrl;

    currentFullLengthPhotoUrl =
        (rawResponse?['full_length_photo_url'] ??
                rawResponse?['fullLengthPhotoUrl'] ??
                rawResponse?['full_size_photo_url'] ??
                profile.fullLengthPhotoUrl ??
                '')
            .toString();
    fullLengthPhotoUrlController.text = currentFullLengthPhotoUrl;

    final addList = rawResponse?['additional_photos'] ?? profile.additionalPhotos;
    if (addList is List && addList.isNotEmpty) {
      currentAdditionalPhotoUrl = addList.first.toString();
      additionalPhotoUrlController.text = currentAdditionalPhotoUrl;
    } else {
      currentAdditionalPhotoUrl = '';
      additionalPhotoUrlController.clear();
    }

    bioController.text =
        (rawResponse?['bio'] ??
                rawResponse?['about'] ??
                rawResponse?['about_me'] ??
                profile.bio ??
                '')
            .toString();

    final fName =
        rawResponse?['father_tharavadu'] ??
        rawResponse?['father_clan'] ??
        rawResponse?['father_tharavad'] ??
        rawResponse?['fathers_tarawad'] ??
        profile.fatherTharavadu;
    final fMatch = _findMatchingClan(fName?.toString());
    if (fMatch != null) {
      selectedFatherClanId = fMatch.id;
    } else if (profile.fatherClanId != 0) {
      selectedFatherClanId = profile.fatherClanId;
    } else if (rawResponse?['father_clan_id'] != null) {
      selectedFatherClanId = int.tryParse(rawResponse!['father_clan_id'].toString());
    }

    final mName =
        rawResponse?['mother_tharavadu'] ??
        rawResponse?['mothers_tarawad'] ??
        rawResponse?['mother_clan'] ??
        rawResponse?['mother_tharavad'] ??
        profile.motherTharavadu ??
        profile.mothersTarawad;
    final mMatch = _findMatchingClan(mName?.toString());
    if (mMatch != null) {
      selectedMotherClanId = mMatch.id;
    } else if (profile.motherClanId != 0) {
      selectedMotherClanId = profile.motherClanId;
    } else if (rawResponse?['mother_clan_id'] != null) {
      selectedMotherClanId = int.tryParse(rawResponse!['mother_clan_id'].toString());
    }

    locationController.text =
        (rawResponse?['region'] ??
                rawResponse?['location'] ??
                profile.region ??
                '')
            .toString();
    educationController.text =
        (rawResponse?['education_level'] ?? profile.educationLevel ?? '')
            .toString();
    occupationController.text = (rawResponse?['job'] ?? profile.job ?? '')
        .toString();
    phoneController.text =
        (rawResponse?['guardian_phone'] ?? profile.guardianPhone ?? '')
            .toString();
    publicDisplayNumberController.text =
        (rawResponse?['public_display_number'] ??
                profile.publicDisplayNumber ??
                '')
            .toString();

    fatherNameController.text =
        (rawResponse?['father_name'] ?? profile.fatherName ?? '').toString();
    if (fatherNameController.text.endsWith('(Late)')) {
      isFatherDeceased = true;
      fatherNameController.text = fatherNameController.text
          .replaceAll('(Late)', '')
          .trim();
    } else {
      isFatherDeceased = false;
    }

    motherNameController.text =
        (rawResponse?['mother_name'] ?? profile.motherName ?? '').toString();
    if (motherNameController.text.endsWith('(Late)')) {
      isMotherDeceased = true;
      motherNameController.text = motherNameController.text
          .replaceAll('(Late)', '')
          .trim();
    } else {
      isMotherDeceased = false;
    }

    houseNameController.text =
        (rawResponse?['house_name'] ?? profile.houseName ?? '').toString();
    heightController.text = (rawResponse?['height'] ?? profile.height ?? '')
        .toString();
    weightController.text = (rawResponse?['weight'] ?? profile.weight ?? '')
        .toString();
    bloodGroupController.text =
        (rawResponse?['blood_group'] ?? profile.bloodGroup ?? '').toString();
    physicalStatusController.text =
        (rawResponse?['physical_status'] ??
                profile.physicalStatus ??
                'Normal / Fit')
            .toString();

    int minAge = profile.prefAgeMin;
    int maxAge = profile.prefAgeMax;
    if ((minAge <= 0 || (minAge == 20 && maxAge == 50)) && profile.age >= 18) {
      final defaultRange = calculateAgePreference(profile.age, profile.gender.name);
      minAge = defaultRange.start.toInt();
      maxAge = defaultRange.end.toInt();
    }
    prefAgeMinController.text = minAge.toString();
    prefAgeMaxController.text = maxAge.toString();
    prefEducationController.text = profile.prefEducation ?? '';
    prefLocationController.text = profile.prefLocation ?? '';
    prefOccupationController.text = profile.prefOccupation ?? '';

    if (rawResponse != null) {
      allowPhotoInAds = rawResponse['allow_photo_in_ads'] ?? false;
      final dbMaritalStatus = rawResponse['marital_status'] as String?;
      if (dbMaritalStatus == 'married') {
        isMarriedSelected = true;
      } else {
        isMarriedSelected = false;
        selectedMaritalStatus = profile.maritalStatus;
      }
    } else {
      allowPhotoInAds = false;
      isMarriedSelected = profile.maritalStatus != MaritalStatus.first;
      selectedMaritalStatus = profile.maritalStatus;
    }

    hasFamilyRestriction = profile.hasFamilyRestriction;
    mothersTarawadController.text =
        (rawResponse?['mothers_tarawad'] ?? profile.mothersTarawad ?? '')
            .toString();
    if (mothersTarawadController.text.isEmpty && selectedMotherClanId != null) {
      final mClan = getClanById(selectedMotherClanId!);
      if (mClan != null) mothersTarawadController.text = mClan.name;
    }
    selectedRestrictedFamilies = allClans
        .where(
          (c) =>
              profile.restrictedFamilies.contains(c.name) ||
              profile.restrictedTharavads.contains(c.id),
        )
        .toList();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    dobController.dispose();
    photoUrlController.dispose();
    fullLengthPhotoUrlController.dispose();
    additionalPhotoUrlController.dispose();
    ageController.dispose();
    locationController.dispose();
    educationController.dispose();
    occupationController.dispose();
    phoneController.dispose();
    publicDisplayNumberController.dispose();
    fatherNameController.dispose();
    motherNameController.dispose();
    houseNameController.dispose();
    heightController.dispose();
    weightController.dispose();
    bloodGroupController.dispose();
    physicalStatusController.dispose();
    bioController.dispose();
    prefAgeMinController.dispose();
    prefAgeMaxController.dispose();
    prefEducationController.dispose();
    prefLocationController.dispose();
    prefOccupationController.dispose();
    mothersTarawadController.dispose();
    firestoreUserDocSub?.cancel();
    super.dispose();
  }

  Clan? _findMatchingClan(String? rawName) {
    if (rawName == null || rawName.trim().isEmpty) return null;

    // 0. Use TharavaduService fuzzy matcher with orthographic alias normalization
    final svcMatch = TharavaduService.getClanByName(rawName);
    if (svcMatch != null) return svcMatch;

    final t = rawName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    // 1. Try exact normalized match
    for (final c in allClans) {
      final cName = c.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final cNameMl = c.nameMl.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final cSub = c.subName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final cLabel = c.displayName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

      if (cName == t || cNameMl == t || (cSub.isNotEmpty && cSub == t) || cLabel == t) {
        return c;
      }
    }

    return null;
  }

  Future<void> fetchLatestData() async {
    try {
      // 1. Cloud Firestore users collection as primary source
      final firestoreDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.id)
          .get(const GetOptions(source: Source.serverAndCache));

      if (firestoreDoc.exists && firestoreDoc.data() != null && mounted) {
        final data = Map<String, dynamic>.from(firestoreDoc.data()!);
        data['id'] = widget.user.id;
        final profile = UserProfile.fromMap(data);
        populateControllers(profile, data);
        final kpDoc = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(widget.user.id)
            .get();

        if (kpDoc.exists && kpDoc.data() != null && mounted) {
          final data = kpDoc.data()!;
          data['id'] = kpDoc.id;
          final profile = UserProfile.fromMap(data);
          populateControllers(profile, data);
        }
      }
    } catch (e) {
      debugPrint('Error fetching profile from Firestore: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void showPhotoValidationError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        backgroundColor: Colors.red.shade800,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showPhotoValidationError(String message) => showPhotoValidationError(message);

  Future<void> pickAndUploadPhoto() async {
    final image = await AppImagePicker.pickFromGallery(context: context);
    if (image == null) return;

    // Strict Quality & Safety Validation before upload:
    final file = File(image.path);
    final validation = await PhotoQualityValidatorService.instance
        .validateProfilePhoto(file, isFullLength: false);
    if (!validation.isValid) {
      _showPhotoValidationError(
        validation.errorMessageMl ??
            PhotoQualityValidatorService.kFaceNotClearMsg,
      );
      return;
    }

    setState(() => isUploadingPhoto = true);
    try {
      final fileName =
          'profile_photos/${widget.user.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(file);
      final publicUrl = await ref.getDownloadURL();

      // Bind photo directly to Firestore users/{uid} and kurichiyar_profiles/{uid|email} documents
      try {
        final photoMap = {
          'photo_url': publicUrl,
          'photoUrl': publicUrl,
          'profile_photo_url': publicUrl,
          'profilePhotoUrl': publicUrl,
          'profile_photo': publicUrl,
          'profilePhoto': publicUrl,
          'avatar_url': publicUrl,
          'image_url': publicUrl,
          'imageUrl': publicUrl,
          'profile_image': publicUrl,
          'profileImage': publicUrl,
          ..._pendingPhotoModerationFields(),
        };
        for (final docId in _photoSyncDocIds()) {
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .set(photoMap, SetOptions(merge: true));
        }
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.user.id)
            .set(photoMap, SetOptions(merge: true));
      } catch (fErr) {
        debugPrint('Firestore photo sync note: $fErr');
      }

      setState(() {
        currentPhotoUrl = publicUrl;
        photoUrlController.text = publicUrl;
      });
      unawaited(
        DrawerProfileCache.instance.updateImmediate(
          canonicalEmailUid: DrawerProfileSnapshot.resolveOwnerUid(widget.user),
          photoUrl: publicUrl,
          context: mounted ? context : null,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error uploading photo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload photo: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isUploadingPhoto = false);
    }
  }

  Future<void> pickAndUploadFullLengthPhoto() async {
    final image = await AppImagePicker.pickFromGallery(context: context);
    if (image == null) return;

    final initialFile = File(image.path);

    // 1. Portrait Cropper restricted strictly to vertical portrait (3:4 or 9:16)
    if (!mounted) return;
    final croppedFile = await PortraitImageCropperDialog.show(
      context,
      imageFile: initialFile,
    );
    if (croppedFile == null) {
      // User cancelled cropper
      return;
    }

    // 2. Strict Quality & Safety Validation before upload:
    // Aspect Ratio check + Google ML Kit Pose Detection (shoulders, hips, lower body)
    // + Text/Contacts Blocker + Face Clarity
    final validation = await PhotoQualityValidatorService.instance
        .validateProfilePhoto(croppedFile, isFullLength: true);
    if (!validation.isValid) {
      _showPhotoValidationError(
        validation.errorMessageMl ??
            PhotoQualityValidatorService.kFullLengthPoseErrorMsg,
      );
      return;
    }

    setState(() => isUploadingFullLengthPhoto = true);
    try {
      final fileName =
          'profile_photos/full_${widget.user.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(croppedFile);
      final publicUrl = await ref.getDownloadURL();

      try {
        final fullPhotoMap = {
          'full_length_photo_url': publicUrl,
          'fullLengthPhotoUrl': publicUrl,
          'full_size_photo_url': publicUrl,
          'fullSizePhotoUrl': publicUrl,
          ..._pendingPhotoModerationFields(),
        };
        for (final docId in _photoSyncDocIds()) {
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .set(fullPhotoMap, SetOptions(merge: true));
        }
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.user.id)
            .set(fullPhotoMap, SetOptions(merge: true));
      } catch (fErr) {
        debugPrint('Firestore full length photo sync note: $fErr');
      }

      setState(() {
        currentFullLengthPhotoUrl = publicUrl;
        fullLengthPhotoUrlController.text = publicUrl;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('പൂർണ്ണകായ ചിത്രം വിജയകരമായി അപ്‌ലോഡ് ചെയ്തു!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error uploading full-length photo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload full-length photo: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isUploadingFullLengthPhoto = false);
    }
  }

  void deleteFullLengthPhoto() {
    setState(() {
      currentFullLengthPhotoUrl = '';
      fullLengthPhotoUrlController.clear();
    });

    try {
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.id)
          .set({
            'full_length_photo_url': '',
            'full_size_photo_url': '',
          }, SetOptions(merge: true));
    } catch (_) {}

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          PhotoQualityValidatorService.kFullLengthMissingMsg,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 4),
      ),
    );
  }

  void deleteAdditionalPhoto() {
    setState(() {
      currentAdditionalPhotoUrl = '';
      additionalPhotoUrlController.clear();
    });
    try {
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.id)
          .set({
            'additional_photos': [],
          }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> pickAndUploadAdditionalPhoto() async {
    final image = await AppImagePicker.pickFromGallery(context: context);
    if (image == null) return;

    final file = File(image.path);
    final validation = await PhotoQualityValidatorService.instance
        .validateProfilePhoto(file, isFullLength: false);
    if (!validation.isValid) {
      _showPhotoValidationError(
        validation.errorMessageMl ??
            PhotoQualityValidatorService.kFaceNotClearMsg,
      );
      return;
    }

    setState(() => isUploadingAdditionalPhoto = true);
    try {
      final fileName =
          'profile_photos/extra_${widget.user.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(file);
      final publicUrl = await ref.getDownloadURL();

      try {
        final additionalPhotoMap = {
          'additional_photos': FieldValue.arrayUnion([publicUrl]),
          ..._pendingPhotoModerationFields(),
        };
        for (final docId in _photoSyncDocIds()) {
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .set(additionalPhotoMap, SetOptions(merge: true));
        }
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.user.id)
            .set(additionalPhotoMap, SetOptions(merge: true));
      } catch (fErr) {
        debugPrint('Firestore additional photo sync note: $fErr');
      }

      setState(() {
        currentAdditionalPhotoUrl = publicUrl;
        additionalPhotoUrlController.text = publicUrl;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Additional photo uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error uploading additional photo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload additional photo: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isUploadingAdditionalPhoto = false);
    }
  }

  Future<void> saveChanges() async {
    if (!formKey.currentState!.validate()) return;

    // Strict Full-Length Photo Guard:
    final fullLengthToSave =
        fullLengthPhotoUrlController.text.trim().isNotEmpty
            ? fullLengthPhotoUrlController.text.trim()
            : currentFullLengthPhotoUrl.trim();

    if (fullLengthToSave.isEmpty) {
      _showPhotoValidationError(
        PhotoQualityValidatorService.kFullLengthMissingMsg,
      );
      return;
    }

    setState(() => isSaving = true);

    try {
      final fClan = selectedFatherClanId != null
          ? getClanById(selectedFatherClanId!)
          : null;
      final mClan = selectedMotherClanId != null
          ? getClanById(selectedMotherClanId!)
          : null;

      final photoUrlToSave = photoUrlController.text.trim().isNotEmpty
          ? photoUrlController.text.trim()
          : currentPhotoUrl.trim();

      String cleanClanName(String? raw) {
        if (raw == null || raw.trim().isEmpty) return '';
        String s = raw.trim();
        // Remove prefixes like "BANDHU (" or "PANTHI (" or "BANDHU - "
        s = s.replaceAll(
          RegExp(
            r'^(BANDHU|PANTHI|NATTOOR|OTHERS)\s*[(-:]\s*',
            caseSensitive: false,
          ),
          '',
        );
        s = s.replaceAll(RegExp(r'\)\s*$'), '');
        return s.trim();
      }

      String resolvePersistedClanName(Clan? clan, String? original) {
        if (original != null && original.trim().isNotEmpty) {
          final matched = TharavaduService.getClanByName(original);
          if (matched != null && clan != null && matched.id == clan.id) {
            return cleanClanName(original);
          }
        }
        return cleanClanName(clan?.displayName ?? clan?.name ?? original ?? '');
      }

      final fatherClanName = resolvePersistedClanName(
        fClan,
        widget.user.fatherTharavadu,
      );
      final motherClanName = resolvePersistedClanName(
        mClan,
        widget.user.motherTharavadu,
      );

      final cleanEmail = getSafeEmail(emailController.text.trim());
      final updates = {
        'name': nameController.text.trim(),
        'full_name': nameController.text.trim(),
        'email': cleanEmail,
        'bio': bioController.text.trim(),
        'photo_url': photoUrlToSave,
        'photoUrl': photoUrlToSave,
        'profile_photo': photoUrlToSave,
        'profilePhoto': photoUrlToSave,
        'profile_photo_url': photoUrlToSave,
        'profilePhotoUrl': photoUrlToSave,
        'image_url': photoUrlToSave,
        'imageUrl': photoUrlToSave,
        'profile_image': photoUrlToSave,
        'profileImage': photoUrlToSave,
        'profile_picture': photoUrlToSave,
        'profilePicture': photoUrlToSave,
        'avatar': photoUrlToSave,
        'avatar_url': photoUrlToSave,
        'avatarUrl': photoUrlToSave,
        'full_length_photo_url': fullLengthToSave,
        'fullLengthPhotoUrl': fullLengthToSave,
        'full_size_photo_url': fullLengthToSave,
        'fullSizePhotoUrl': fullLengthToSave,
        'additional_photos': currentAdditionalPhotoUrl.isNotEmpty
            ? [currentAdditionalPhotoUrl]
            : [],
        'additionalPhotos': currentAdditionalPhotoUrl.isNotEmpty
            ? [currentAdditionalPhotoUrl]
            : [],
        'photos': currentAdditionalPhotoUrl.isNotEmpty
            ? [currentAdditionalPhotoUrl]
            : [],
        'photo_urls': currentAdditionalPhotoUrl.isNotEmpty
            ? [currentAdditionalPhotoUrl]
            : [],
        'father_clan_id': selectedFatherClanId,
        'father_tharavadu': fatherClanName,
        'father_tharavad': fatherClanName,
        'father_clan': fatherClanName,
        'fathers_tarawad': fatherClanName,
        'mother_clan_id': selectedMotherClanId,
        'mother_tharavadu': motherClanName,
        'mother_tharavad': motherClanName,
        'mother_clan': motherClanName,
        'mothers_tarawad': motherClanName,
        'bandhu_group': (mClan?.isBandhu ?? true) ? 'BANDHU' : 'PANTHI',
        'age': int.tryParse(ageController.text.trim()) ?? widget.user.age,
        'gender': selectedGender == Gender.male ? 'male' : 'female',
        'date_of_birth': selectedDob != null
            ? '${selectedDob!.year}-${selectedDob!.month.toString().padLeft(2, '0')}-${selectedDob!.day.toString().padLeft(2, '0')}'
            : null,
        'dob': selectedDob != null
            ? '${selectedDob!.year}-${selectedDob!.month.toString().padLeft(2, '0')}-${selectedDob!.day.toString().padLeft(2, '0')}'
            : null,
        'location': locationController.text.trim(),
        'region': locationController.text.trim(),
        'education_level': educationController.text.trim(),
        'job': occupationController.text.trim(),
        'guardian_phone': phoneController.text.trim(),
        'public_display_number': publicDisplayNumberController.text.trim(),
        'father_name':
            isFatherDeceased &&
                !fatherNameController.text.trim().endsWith('(Late)')
            ? '${fatherNameController.text.trim()} (Late)'
            : fatherNameController.text.trim(),
        'mother_name':
            isMotherDeceased &&
                !motherNameController.text.trim().endsWith('(Late)')
            ? '${motherNameController.text.trim()} (Late)'
            : motherNameController.text.trim(),
        'house_name': houseNameController.text.trim(),
        'height': heightController.text.trim(),
        'weight': weightController.text.trim(),
        'blood_group': bloodGroupController.text.trim(),
        'physical_status': physicalStatusController.text.trim(),
        'pref_age_min': int.tryParse(prefAgeMinController.text.trim()),
        'pref_age_max': int.tryParse(prefAgeMaxController.text.trim()),
        'pref_education': prefEducationController.text.trim(),
        'pref_location': prefLocationController.text.trim(),
        'pref_occupation': prefOccupationController.text.trim(),
        'allow_photo_in_ads': allowPhotoInAds,
        'marital_status': isMarriedSelected
            ? 'married'
            : selectedMaritalStatus?.name,
        'has_family_restriction': hasFamilyRestriction,
        'restricted_families': selectedRestrictedFamilies
            .map((c) => c.name)
            .toList(),
        'restricted_tharavads': selectedRestrictedFamilies
            .map((c) => c.id)
            .toList(),
        if (isMarriedSelected) 'is_profile_hidden': true,
      };

      // Bind and write profile fields directly to Firestore document users/{uid}
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.user.id)
            .set(updates, SetOptions(merge: true));
      } catch (fErr) {
        debugPrint('Firestore profile save note: $fErr');
      }

      if (widget.user.isAgent || widget.user.role == 'agent') {
        final payload = {
          'agent_approval_status': 'PENDING',
          'pending_profile_edits': updates,
        };
        await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(widget.user.id)
            .set(payload, SetOptions(merge: true));

        if (mounted) {
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile update submitted for admin approval!',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(widget.user.id)
          .set(updates, SetOptions(merge: true));

      final updatedDoc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(widget.user.id)
          .get();

      if (cleanEmail.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null) {
        try {
          await FirebaseAuth.instance.currentUser
              ?.verifyBeforeUpdateEmail(cleanEmail);
        } catch (e) {
          debugPrint('Auth email sync note: $e');
        }
      }

      if (updatedDoc.data() != null) {
        final mergedDoc = <String, dynamic>{
          ...updatedDoc.data()!,
          'id': updatedDoc.data()!['id'] ?? widget.user.id,
          'email': updatedDoc.data()!['email'] ?? widget.user.email,
        };
        final updatedProfile = UserProfile.fromMap(mergedDoc);
        MockData().updateCurrentUser(updatedProfile);
        unawaited(
          DrawerProfileCache.instance.updateFromProfile(
            updatedProfile,
            context: mounted ? context : null,
          ),
        );
      } else {
        unawaited(
          DrawerProfileCache.instance.updateImmediate(
            canonicalEmailUid: DrawerProfileSnapshot.resolveOwnerUid(widget.user),
            displayName: nameController.text.trim(),
            photoUrl: photoUrlToSave,
            context: mounted ? context : null,
          ),
        );
      }

      if (mounted) {
        if (isMarriedSelected) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const WeddingSuccessPage()),
            (route) => false,
          );
        } else {
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile updated successfully!',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error updating profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to update profile: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }
}
