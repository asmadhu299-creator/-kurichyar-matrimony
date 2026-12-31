part of 'registration_wizard.dart';

mixin RegistrationStateMixin<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 9;
  final ImagePicker _picker = ImagePicker();
  // ignore: unused_field
  bool _isUploadingProfile = false,
      _isUploadingID = false,
      _isAiProcessingId = false,
      _isPickerOrCameraActive = false,
      _loadingClans = true,
      _isPhoneVerified = false,
      _isSendingOtp = false;
  Timer? _aiProcessingSafetyTimer;
  String _simCarrier = '';
  String? _profilePhotoLocalPath;
  String? _idDocumentLocalPath;
  Timer? _debounceTimer;
  List<Clan> _clans = [];
  String? incompleteRegistrationId;
  String? _submitError;

  // Step 2 Form Field Keys for Auto-Scroll
  final Map<String, GlobalKey<FormFieldState>> step2Keys = {
    'primaryTharavadu': GlobalKey<FormFieldState>(),
    'house': GlobalKey<FormFieldState>(),
    'father': GlobalKey<FormFieldState>(),
    'mother': GlobalKey<FormFieldState>(),
    'forbidden': GlobalKey<FormFieldState>(),
    'height': GlobalKey<FormFieldState>(),
    'weight': GlobalKey<FormFieldState>(),
    'blood': GlobalKey<FormFieldState>(),
    'physical': GlobalKey<FormFieldState>(),
    'education': GlobalKey<FormFieldState>(),
    'eduOther': GlobalKey<FormFieldState>(),
  };

  Map<String, dynamic> registrationFieldConfig = {
    'show_height': true,
    'show_weight': true,
    'show_complexion': true,
    'show_blood_group': true,
    'show_tharavad': true,
    'show_education': true,
    'show_occupation': true,
    'show_income': true,
    'show_hobbies': true,
    'show_diet': true,
  };

  void updateState(VoidCallback fn) => setState(fn);

  void _showSupportMenu() {
    showSupportDialog(context);
  }

  void _showError(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                m,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ),
    );
    GlobalErrorHandler.logError(m);
  }

  Future<void> _retrieveLostData() async {
    if (kIsWeb) return;
    try {
      final LostDataResponse response = await _picker.retrieveLostData();
      if (response.isEmpty) return;
      final file = response.file;
      if (file != null) {
        final prefs = await SharedPreferences.getInstance();
        final target = prefs.getString('picker_pending_target') ?? 'id';
        final isProfile = (target == 'profile');
        await _processPickedImage(file, isProfile);
        await prefs.remove('picker_pending_target');
      } else if (response.exception != null) {
        debugPrint('ImagePicker lost data error: ${response.exception}');
      }
    } catch (e) {
      debugPrint('Error retrieving lost image data: $e');
    }
  }

  Future<void> _pickAndUploadImage(bool isProfile, ImageSource source) async {
    _isPickerOrCameraActive = true;
    RegistrationSessionGuard.isCameraOrPickerActive = true;
    AppOpenAdManager.suppressAdOnResume = true;
    try {
      // 1. Proactively save draft so current step and data are safe before camera/gallery opens
      await _saveDraft();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('picker_pending_target', isProfile ? 'profile' : 'id');

      if (!mounted) return;
      XFile? img;
      if (!isProfile && !kIsWeb && source == ImageSource.camera) {
        final dynamic camResult = await Navigator.of(context).push<dynamic>(
          MaterialPageRoute(builder: (_) => const Step7IdCameraScreen()),
        );
        if (!mounted) return;
        if (camResult is XFile) {
          img = camResult;
        } else if (camResult == false) {
          img = await AppImagePicker.pickImage(
            context: context,
            source: ImageSource.camera,
            bypassGuestRestriction: true,
          );
        }
      } else if (isProfile) {
        // Keep original bytes & metadata intact (no resize/re-encode) for strict AI detection.
        img = await _picker.pickImage(source: source);
      } else {
        img = await AppImagePicker.pickImage(
          context: context,
          source: source,
          bypassGuestRestriction: true,
        );
        if (img != null && !kIsWeb && img.path.isNotEmpty) {
          final alignedPath = await IdCameraCropHelper.cropToCardFrame(
            img.path,
            allowCenterFallback: false,
          );
          img = XFile(alignedPath, name: img.name);
        }
      }
      if (img == null) {
        await prefs.remove('picker_pending_target');
        return;
      }

      if (!isProfile && !kIsWeb && img.path.isNotEmpty) {
        if (mounted) {
          setState(() {
            _idDocumentLocalPath = img!.path;
          });
        }
        await _saveDraft();
      }

      if (isProfile) {
        await _handlePickedStep8ProfilePhoto(img);
        await prefs.remove('picker_pending_target');
        return;
      }

      await _processPickedImage(img, isProfile);
      await prefs.remove('picker_pending_target');
    } catch (e) {
      _showError('Error: $e');
    } finally {
      _isPickerOrCameraActive = false;
      RegistrationSessionGuard.isCameraOrPickerActive = false;
      AppOpenAdManager.suppressAdOnResume = false;
    }
  }

  Future<void> _processPickedImage(XFile img, bool isProfile) async {
    try {
      if (isProfile) {
        await _handlePickedStep8ProfilePhoto(img);
        return;
      }
      _startAiProcessingIndicator();
      final compressedFile = await ImageCompressionService.compressImageFile(File(img.path));
      final bytes = await compressedFile.readAsBytes();
      const mimeType = 'image/jpeg';
      final baseName = img.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_$baseName.jpg';

      final clarity = await IdImageQualityAnalyzer.analyzeBytes(bytes);
      if (!clarity.isClear) {
        _clearAiProcessingIndicator();
        if (mounted) {
          await Step7IdProcessingHelper.showClarityWarningDialog(
            context,
            messageMl: clarity.messageMl,
            onRetryCamera: () =>
                _pickAndUploadImage(false, ImageSource.camera),
            onPickGallery: () =>
                _pickAndUploadImage(false, ImageSource.gallery),
          );
        }
        return;
      }
      setState(() {
        _lastIdClarity = clarity;
        _idDocumentBytes = bytes;
        _idDocumentLocalPath = compressedFile.path;
        _isUploadingID = true;
      });
      _saveDraft();

      // Step 7 ID document OCR processing (Step 8 returns early above).
      try {
          if (!kIsWeb) {
            TextRecognizer? textRecognizer;
            try {
              final ocrPath = img.path.isNotEmpty ? img.path : compressedFile.path;
              final inputImage = InputImage.fromFilePath(ocrPath);
              textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
              final recognizedText = await textRecognizer.processImage(inputImage);
              _applyOcrTextToIdField(recognizedText.text, isNewPhoto: true);
            } catch (e) {
              debugPrint('ID document OCR notice: $e');
              _recomputeIdVerification();
            } finally {
              await textRecognizer?.close();
            }
          } else {
            _recomputeIdVerification();
          }
        } finally {
          _clearAiProcessingIndicator();
        }

      // Universal Firebase Storage upload using putData (works on Web & Mobile)
      try {
        final fbUid = isProfile
            ? (await _ensureStep8FirebaseAuth()).uid.trim()
            : (FirebaseAuth.instance.currentUser?.uid.trim() ?? '');
        if (!isProfile && fbUid.isEmpty) {
          // User hasn't signed in yet (account created in Step 9): keep ID bytes locally for submit upload.
          _saveDraft();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('തിരിച്ചറിയൽ രേഖ തിരഞ്ഞെടുത്തു ✓ (സബ്മിറ്റ് ചെയ്യുമ്പോൾ അപ്‌ലോഡ് ആകും)'),
                backgroundColor: Colors.green,
              ),
            );
          }
          return;
        }
        final storagePath = isProfile
            ? 'profiles/profile_photos/$fileName'
            : RegistrationIdStorageHelper.buildStoragePath(
                ownerUid: fbUid,
                fileName: fileName,
              );
        final ref = FirebaseStorage.instance.ref().child(storagePath);
        final metadata = SettableMetadata(contentType: mimeType);
        await ref.putData(bytes, metadata).timeout(const Duration(seconds: 120));
        final url = await ref.getDownloadURL();

        if (mounted) {
          setState(() {
            if (isProfile) {
              _profilePhotoUrl = url;
              _photoRejectionReason = null;
              _profilePhotoError = null;
            } else {
              _idDocumentUrl = url;
            }
          });
        }

        // Persist profile photo URL + moderation fields + live listeners via shared Step 8 sync helper
        if (isProfile && url.isNotEmpty) {
          await _syncStep8PhotoToFirestore(url);
        } else {
          _saveDraft();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('തിരിച്ചറിയൽ രേഖ വിജയകരമായി അപ്‌ലോഡ് ചെയ്തു ✓'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      } catch (e) {
        final isTimeout =
            e is TimeoutException || e.toString().contains('TimeoutException');
        debugPrint('Firebase storage notice: $e');
        // Do not discard the selected local document if remote upload times out or has network issues.
        // The document is safely preserved in local path and bytes for submit retry!
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isTimeout
                    ? 'രേഖ ഫോണിൽ സൂക്ഷിച്ചു. സബ്മിറ്റ് ചെയ്യുമ്പോൾ വീണ്ടും ശ്രമിക്കും.'
                    : 'രേഖ തിരഞ്ഞെടുത്തു. സബ്മിറ്റ് ചെയ്യുമ്പോൾ അപ്‌ലോഡ് ആകുന്നതാണ്.',
              ),
              backgroundColor: Colors.blueGrey,
            ),
          );
        }
      }
    } catch (e) {
      _showError('Error processing image: $e');
    } finally {
      if (!isProfile) {
        _clearAiProcessingIndicator();
      }
      if (mounted) {
        setState(() {
          if (isProfile) {
            _isUploadingProfile = false;
          } else {
            _isUploadingID = false;
          }
        });
      }
    }
  }

  Future<void> _showImageSourceActionSheet(bool isProfile) async {
    final chosenSource = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(
                isProfile
                    ? 'Take Photo (Camera)'
                    : 'ക്യാമറ (കാർഡ് കാണിച്ചാൽ സ്വയം എടുക്കും)',
              ),
              subtitle: isProfile
                  ? null
                  : const Text(
                      'ക്യാമറയ്ക്ക് മുന്നിൽ കാർഡ് വ്യക്തമായി പിടിച്ചാൽ മതി',
                      style: TextStyle(fontSize: 12),
                    ),
              onTap: () {
                if (ctx.mounted && (ModalRoute.of(ctx)?.isCurrent ?? false)) {
                  Navigator.of(ctx).pop(ImageSource.camera);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                if (ctx.mounted && (ModalRoute.of(ctx)?.isCurrent ?? false)) {
                  Navigator.of(ctx).pop(ImageSource.gallery);
                }
              },
            ),
          ],
        ),
      ),
    );
    if (chosenSource != null && mounted) {
      await _pickAndUploadImage(isProfile, chosenSource);
    }
  }

  Future<void> _initDraftAndRecoverLostData() async {
    await _loadDraft();
    await _retrieveLostData();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPhotoReviewListeners();
    _emailController.addListener(_refreshPhotoReviewListeners);

    // Load saved draft sequentially BEFORE recovering any killed camera result
    unawaited(_initDraftAndRecoverLostData());

    TharavaduService.instance.addListener(_onClansUpdated);
    TharavaduService.instance.syncClans(); // Fetch latest from DB
    _loadClans();
    _loadSystemSettings();
    for (var c in [
      _nameController,
      _emailController,
      _phoneController,
      _primaryTharavaduController,
      _fatherNameController,
      _motherNameController,
      _houseNameController,
      _fatherClanController,
      _motherClanController,
      _educationOtherController,
      _careerDetailController,
      _aboutMeController,
      _agentCodeController,
      _idNumberController,
      _pincodeController,
      _digipinController,
      _districtController,
      _talukController,
      _panchayathController,
      _postOfficeController,
    ]) {
      c.addListener(_saveDraft);
    }
    _pincodeController.addListener(() {
      final pin = _pincodeController.text.trim();
      if (pin.isNotEmpty) {
        _pincode = pin;
      }
    });
    _districtController.addListener(() {
      final val = _districtController.text.trim();
      if (val.isNotEmpty) {
        _district = val;
      }
    });
    _talukController.addListener(() {
      final val = _talukController.text.trim();
      if (val.isNotEmpty) {
        _taluk = val;
      }
    });
    _panchayathController.addListener(() {
      final val = _panchayathController.text.trim();
      if (val.isNotEmpty) {
        _panchayath = val;
      }
    });
    _postOfficeController.addListener(() {
      final val = _postOfficeController.text.trim();
      if (val.isNotEmpty) {
        _postOffice = val;
      }
    });
    _digipinController.addListener(() {
      final val = _digipinController.text.trim().toUpperCase();
      if (val.isNotEmpty) {
        _digipin = val;
      }
    });
    for (var c in [
      ageController,
      _dobDayController,
      _dobMonthController,
      _dobYearController,
      _emailController,
      _passwordController,
      _confirmPasswordController,
      _idNumberController,
    ]) {
      c.addListener(_updateDobFromFields);
    }
    _dobYearController.addListener(_calculateAge);
    _boysCountController.addListener(_updateChildrenDetails);
    _girlsCountController.addListener(_updateChildrenDetails);
  }

  void _updateDobFromFields() {
    final dayStr = _dobDayController.text.trim();
    final monthStr = _dobMonthController.text.trim();
    final yearStr = _dobYearController.text.trim();
    if (dayStr.length == 2 && monthStr.length == 2 && yearStr.length == 4) {
      final day = int.tryParse(dayStr);
      final month = int.tryParse(monthStr);
      final year = int.tryParse(yearStr);
      if (day != null && month != null && year != null) {
        try {
          final parsedDate = DateTime(year, month, day);
          if (parsedDate.day == day &&
              parsedDate.month == month &&
              parsedDate.year == year) {
            setState(() {
              _dob = parsedDate;
              _exactAge = DateTime.now().year - parsedDate.year;
              _updateAutoAgePreference();
            });
            _saveDraft();
          }
        } catch (_) {}
      }
    }
  }

  void updateRestrictedFamilies() {
    String? applicantMoiety;
    if (_motherClan != null) {
      applicantMoiety = _motherClan!.type;
    } else if (_fatherClan != null) {
      if (_fatherClan!.type == 'BANDHU') {
        applicantMoiety = 'PANDI';
      } else if (_fatherClan!.type == 'PANDI') {
        applicantMoiety = 'BANDHU';
      }
    }

    if (applicantMoiety != null &&
        (applicantMoiety == 'BANDHU' || applicantMoiety == 'PANDI')) {
      setState(() {
        _hasFamilyRestriction = true;
        _selectedRestrictedFamilies.clear();
      });
    } else {
      setState(() {
        _hasFamilyRestriction = false;
        _selectedRestrictedFamilies.clear();
      });
    }
  }

  void _calculateAge() {
    final yStr = _dobYearController.text.trim();
    if (yStr.length == 4) {
      final y = int.tryParse(yStr);
      if (y != null) {
        setState(() {
          _exactAge = DateTime.now().year - y;
          ageController.text = _exactAge.toString();
          _updateAutoAgePreference();
        });
      } else {
        setState(() => _exactAge = null);
      }
    } else {
      setState(() => _exactAge = null);
    }
  }

  void _updateAutoAgePreference() {
    if (_hasCustomizedAgePref) return;
    final age = _exactAge ?? (_dob != null ? (DateTime.now().year - _dob!.year) : null);
    if (age != null && age >= 18) {
      calculateAgeRange(age, _gender == Gender.male ? 'Male' : 'Female');
    }
  }

  void calculateAgeRange(int userAge, String userGender) {
    final range = calculateAgePreference(userAge, userGender);
    setState(() {
      _prefAgeMin = range.start;
      _prefAgeMax = range.end;
    });
  }

  Future<void> _loadSystemSettings() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('system_settings')
          .get();
      for (var doc in snap.docs) {
        final item = doc.data();
        final key = item['config_key'] ?? item['key'] ?? doc.id;
        if (key == 'PROFILE_PRIVACY_FEE') {
          _privacyFee =
              double.tryParse(
                (item['config_value'] ?? item['value']).toString(),
              ) ??
              100;
        } else if (key == 'PROFILE_PRIVACY_DURATION_MONTHS') {
          _privacyDuration =
              int.tryParse(
                (item['config_value'] ?? item['value']).toString(),
              ) ??
              6;
        } else if (key == 'registration_field_config') {
          final val = item['value'] ?? item['config_value'];
          if (val != null) {
            if (val is Map<String, dynamic>) {
              registrationFieldConfig = Map<String, dynamic>.from(val);
            } else {
              try {
                registrationFieldConfig = Map<String, dynamic>.from(
                  jsonDecode(val.toString()),
                );
              } catch (_) {}
            }
          }
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Error loading system settings: $e');
    }
  }

  void _onClansUpdated() {
    if (mounted) {
      setState(() {
        _clans = allClans;
        _loadingClans = false;
      });
    }
  }

  Future<void> _loadClans() async {
    TharavaduService.instance.addListener(_onClansUpdated);
    _onClansUpdated(); // Initial load
    await TharavaduService.instance.syncClans();
  }

  Future<void> _refreshClans() async {
    await TharavaduService.instance.syncClans(forceRefresh: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('തറവാട് വിവരങ്ങൾ അപ്ഡേറ്റ് ചെയ്തു')),
      );
    }
  }

  Future<void> _saveDraft() async {
    final d = {
      'currentStep': _currentStep,
      'email': _emailController.text.trim(),
      'name': _nameController.text,
      'legalCheck1': _legalCheck1,
      'legalCheck2': _legalCheck2,
      'legalCheck3': _legalCheck3,
      'legalCheck4': _legalCheck4,
      'phone': _phoneController.text,
      'publicDisplayNumber': _publicDisplayNumberController.text,
      'dob': _dob?.toIso8601String(),
      'gender': _gender.name,
      'fatherName': _fatherNameController.text,
      'motherName': _motherNameController.text,
      'isFatherDeceased': _isFatherDeceased,
      'isMotherDeceased': _isMotherDeceased,
      'primaryTharavadu': _primaryTharavaduController.text,
      'houseName': _houseNameController.text,
      'fatherTharavadu': _fatherClanController.text,
      'motherTharavadu': _motherClanController.text,
      'primaryClanId': _primaryTharavaduClan?.id,
      'fatherClanId': _fatherClan?.id,
      'motherClanId': _motherClan?.id,
      'height': _height,
      'weight': _weight,
      'bloodGroup': _bloodGroup,
      'physicalStatus': _physicalStatus,
      'educationLevel': _educationLevel,
      'educationSubClass': _educationSubClass,
      'educationOther': _educationOtherController.text,
      'careerSector': _careerSector,
      'careerDetail': _careerDetailController.text,
      'smokingHabit': _smokingHabit,
      'drinkingHabit': _drinkingHabit,
      'selectedHobbies': _selectedHobbies,
      'customHobby': _customHobbyController.text,
      'maritalStatus': _maritalStatus.name,
      'hasChildren': _hasChildren,
      'readyToAcceptChildren': _readyToAcceptChildren,
      'childrenCount': _childrenCount,
      'boysCount': _boysCount,
      'girlsCount': _girlsCount,
      'childrenGenders': _childrenGenders,
      'prefAgeMin': _prefAgeMin,
      'prefAgeMax': _prefAgeMax,
      'hasCustomizedAgePref': _hasCustomizedAgePref,
      'prefEducation': _prefEducation,
      'prefCareer': _prefCareer,
      'prefDistrict': _prefDistrict,
      'prefHabits': _prefHabits,
      'prefRelocateToBrideHome': _prefRelocateToBrideHome,
      'prefIncome': _prefIncome,
      'idType': _idType,
      'detectedIdType': _detectedIdType,
      'idNumber': _idNumberController.text.trim(),
      'idDocumentUrl': _idDocumentUrl,
      'idDocumentLocalPath': _idDocumentLocalPath,
      'profilePhotoLocalPath': _profilePhotoLocalPath,
      'aboutMe': _aboutMeController.text,
      'profilePhotoUrl': _profilePhotoUrl,
      'photoReviewStatus': _photoReviewStatus,
      'photoRejectionReason': _photoRejectionReason,
      'photoRejectionCount': _photoRejectionCount,
      'photoAdminCustomNote': _photoAdminCustomNote,
      'agentCode': _agentCodeController.text,
      'acceptChildrenStatus': _acceptChildrenStatus,
      'adoptionPreference': _adoptionPreference,
      'groomStayWifeHouse': _groomStayWifeHouse,
      'brideHusbandStayHome': _brideHusbandStayHome,
      'willingMarryRemarriage': _willingMarryRemarriage,
      'firstMarriageAdoptChildren': _firstMarriageAdoptChildren,
      'firstMarriageMaxChildren': _firstMarriageMaxChildren,
      'isProfileHiddenPaid': _isProfileHiddenPaid,
      'isAutoRenewalEnabled': _isAutoRenewalEnabled,
      'hideContactInfo': _hideContactInfo,
      'isPromotionalOptIn': _isPromotionalOptIn,
      'pincode': _pincodeController.text.trim().isNotEmpty
          ? _pincodeController.text.trim()
          : (_pincode ?? ''),
      'district': _districtController.text.trim().isNotEmpty
          ? _districtController.text.trim()
          : (_district ?? ''),
      'taluk': _talukController.text.trim().isNotEmpty
          ? _talukController.text.trim()
          : (_taluk ?? ''),
      'panchayath': _panchayathController.text.trim().isNotEmpty
          ? _panchayathController.text.trim()
          : (_panchayath ?? ''),
      'postOffice': _postOfficeController.text.trim().isNotEmpty
          ? _postOfficeController.text.trim()
          : (_postOffice ?? ''),
      'digipin': _digipinController.text.trim().isNotEmpty
          ? _digipinController.text.trim().toUpperCase()
          : (_digipin ?? ''),
      'postOffices': _postOffices,
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      String tid =
          prefs.getString('registration_temp_id') ??
          'u_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('registration_temp_id', tid);
      d['tempId'] = tid;
      await prefs.setString('registration_wizard_draft', jsonEncode(d));
      _debouncedUpsert(tid);
    } catch (e) {
      debugPrint('Error saving registration wizard draft: $e');
    }
  }

  void _debouncedUpsert(String tid) {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.length < 2) {
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () async {
      try {
        final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
          _emailController.text,
        );
        await FirebaseFirestore.instance
            .collection('draft_registrations')
            .doc(tid)
            .set({
              'id': tid,
              'is_draft': true,
              'is_submitted': false,
              'status': 'DRAFT',
              'registration_status': 'draft',
              'full_name': trimmedName,
              'name': trimmedName,
              if (cleanEmail.isNotEmpty) 'email': cleanEmail,
              'phone': _phoneController.text.trim(),
              'updated_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Error saving draft registration to Firestore: $e');
      }
    });
  }

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ds = prefs.getString('registration_wizard_draft');
      if (ds == null) {
        if ((widget as RegistrationWizard).initialStep != null && mounted) {
          setState(
            () =>
                _currentStep = (widget as RegistrationWizard).initialStep! - 1,
          );
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _pageController.hasClients
                ? _pageController.jumpToPage(_currentStep)
                : null,
          );
        }
        return;
      }
      final d = jsonDecode(ds) as Map<String, dynamic>;
      setState(() {
        if ((d['email'] ?? '').toString().trim().isNotEmpty &&
            _emailController.text.trim().isEmpty) {
          _emailController.text = d['email'].toString().trim();
        }
        _legalCheck1 = d['legalCheck1'] == true;
        _legalCheck2 = d['legalCheck2'] == true;
        _legalCheck3 = d['legalCheck3'] == true;
        _legalCheck4 = d['legalCheck4'] == true;
        _nameController.text = d['name'] ?? '';
        _phoneController.text = d['phone'] ?? '';
        _publicDisplayNumberController.text = d['publicDisplayNumber'] ?? '';
        _dob = d['dob'] != null ? DateTime.tryParse(d['dob']) : _dob;
        if (_dob != null) {
          _dobDayController.text = _dob!.day.toString().padLeft(2, '0');
          _dobMonthController.text = _dob!.month.toString().padLeft(2, '0');
          _dobYearController.text = _dob!.year.toString();
        }
        if (d['gender'] != null) {
          _gender = Gender.values.firstWhere(
            (e) => e.name == d['gender'],
            orElse: () => Gender.male,
          );
        }
        _fatherNameController.text = d['fatherName'] ?? '';
        _motherNameController.text = d['motherName'] ?? '';
        _primaryTharavaduController.text = d['primaryTharavadu'] ?? '';
        _houseNameController.text = d['houseName'] ?? '';
        _isFatherDeceased = d['isFatherDeceased'] ?? false;
        _isMotherDeceased = d['isMotherDeceased'] ?? false;
        if (d['primaryClanId'] != null) {
          _primaryTharavaduClan = _clans.firstWhere(
            (c) => c.id == d['primaryClanId'],
            orElse: () => _clans.first,
          );
          if (_primaryTharavaduController.text.isEmpty) {
            _primaryTharavaduController.text = _primaryTharavaduClan!.name;
          }
        }
        if (d['fatherClanId'] != null) {
          _fatherClan = _clans.firstWhere(
            (c) => c.id == d['fatherClanId'],
            orElse: () => _clans.first,
          );
          _fatherClanController.text = _fatherClan!.name;
        }
        if (d['motherClanId'] != null) {
          _motherClan = _clans.firstWhere(
            (c) => c.id == d['motherClanId'],
            orElse: () => _clans.first,
          );
          _motherClanController.text = _motherClan!.displayLabel;
          _primaryTharavaduClan = _motherClan;
          _primaryTharavaduController.text = _motherClan!.displayLabel;
        }
        _height = d['height'];
        _weight = d['weight'];
        _bloodGroup = d['bloodGroup'];
        _physicalStatus = d['physicalStatus'];
        _educationLevel = d['educationLevel'];
        _educationSubClass = d['educationSubClass'];
        _educationOtherController.text = d['educationOther'] ?? '';
        _careerSector = d['careerSector'];
        _careerDetailController.text = d['careerDetail'] ?? '';
        _smokingHabit = d['smokingHabit'];
        _drinkingHabit = d['drinkingHabit'];
        if (d['selectedHobbies'] != null)
  { _selectedHobbies = List<String>.from(d['selectedHobbies']); }
        _customHobbyController.text = d['customHobby'] ?? '';
        if (d['maritalStatus'] != null) {
          _maritalStatus = MaritalStatus.values.firstWhere(
            (e) => e.name == d['maritalStatus'],
            orElse: () => MaritalStatus.first,
          );
        }
        _hasChildren = d['hasChildren'] ?? false;
        _readyToAcceptChildren = d['readyToAcceptChildren'] ?? false;
        _childrenCount = d['childrenCount'] ?? 0;
        _boysCount = d['boysCount'] ?? 0;
        _girlsCount = d['girlsCount'] ?? 0;
        if (_boysCount > 0) _boysCountController.text = _boysCount.toString();
        if (_girlsCount > 0)
  { _girlsCountController.text = _girlsCount.toString(); }
        if (d['childrenGenders'] != null)
  { _childrenGenders = List<String>.from(d['childrenGenders']); }
        _prefAgeMin = (d['prefAgeMin'] ?? 20).toDouble();
        _prefAgeMax = (d['prefAgeMax'] ?? 50).toDouble();
        _hasCustomizedAgePref = d['hasCustomizedAgePref'] ?? (d['prefAgeMin'] != null);
        if (!_hasCustomizedAgePref) {
          _updateAutoAgePreference();
        }
        _prefEducation = d['prefEducation'];
        _prefCareer = d['prefCareer'];
        _prefDistrict = d['prefDistrict'];
        _prefHabits = d['prefHabits'] ?? 'Open';
        _prefRelocateToBrideHome = d['prefRelocateToBrideHome'];
        _prefIncome = d['prefIncome'];
        _idType = d['idType'] ?? _idType;
        _detectedIdType = d['detectedIdType'];
        if (d['idNumber'] != null && d['idNumber'].toString().isNotEmpty) {
          _idNumberController.text = d['idNumber'].toString();
        }
        _idDocumentUrl = d['idDocumentUrl'];
        _idDocumentLocalPath = d['idDocumentLocalPath'];
        _profilePhotoLocalPath = d['profilePhotoLocalPath'];

        // Restore ID document bytes from local file if exists
        if (_idDocumentLocalPath != null && _idDocumentBytes == null && !kIsWeb) {
          try {
            final f = File(_idDocumentLocalPath!);
            if (f.existsSync()) {
              _idDocumentBytes = f.readAsBytesSync();
            }
          } catch (e) {
            debugPrint('Error restoring ID doc bytes from local path: $e');
          }
        }

        // Restore profile photo bytes from local file if exists
        if (_profilePhotoLocalPath != null && _profilePhotoBytes == null && !kIsWeb) {
          try {
            final f = File(_profilePhotoLocalPath!);
            if (f.existsSync()) {
              _profilePhotoBytes = f.readAsBytesSync();
            }
          } catch (e) {
            debugPrint('Error restoring profile photo bytes from local path: $e');
          }
        }

        _aboutMeController.text = d['aboutMe'] ?? '';
        _profilePhotoUrl = d['profilePhotoUrl'];
        _photoReviewStatus = d['photoReviewStatus'] ??
            ((_profilePhotoUrl != null && _profilePhotoUrl!.isNotEmpty) ||
                    _profilePhotoBytes != null
                ? 'pending_review'
                : null);
        _photoRejectionReason = d['photoRejectionReason']?.toString();
        final draftCount = d['photoRejectionCount'];
        _photoRejectionCount = draftCount is int
            ? draftCount
            : int.tryParse(draftCount?.toString() ?? '') ?? 0;
        final draftNote = d['photoAdminCustomNote']?.toString().trim();
        _photoAdminCustomNote = (draftNote == null || draftNote.isEmpty) ? null : draftNote;
        _refreshPhotoReviewListeners();
        _agentCodeController.text = d['agentCode'] ?? '';

        _acceptChildrenStatus = d['acceptChildrenStatus'];
        _adoptionPreference = d['adoptionPreference'];
        _groomStayWifeHouse = d['groomStayWifeHouse'];
        _brideHusbandStayHome = d['brideHusbandStayHome'];
        _willingMarryRemarriage = d['willingMarryRemarriage'];
        _pincode = d['pincode'];
        if (_pincode != null && _pincode!.isNotEmpty) {
          _pincodeController.text = _pincode!;
        }
        _district = d['district'];
        if (_district != null && _district!.isNotEmpty) {
          _districtController.text = _district!;
        }
        _taluk = d['taluk'];
        if (_taluk != null && _taluk!.isNotEmpty) {
          _talukController.text = _taluk!;
        }
        _panchayath = d['panchayath'];
        if (_panchayath != null && _panchayath!.isNotEmpty) {
          _panchayathController.text = _panchayath!;
        }
        _postOffice = d['postOffice'];
        if (_postOffice != null && _postOffice!.isNotEmpty) {
          _postOfficeController.text = _postOffice!;
        }
        _digipin = d['digipin'];
        if (_digipin != null && _digipin!.isNotEmpty) {
          _digipinController.text = _digipin!;
        }
        if (d['postOffices'] != null) {
          _postOffices = List<String>.from(d['postOffices']);
        }
        _firstMarriageAdoptChildren = d['firstMarriageAdoptChildren'];
        _firstMarriageMaxChildren = d['firstMarriageMaxChildren'];
        _isProfileHiddenPaid = d['isProfileHiddenPaid'] ?? false;
        _isAutoRenewalEnabled = d['isAutoRenewalEnabled'] ?? false;
        _hideContactInfo = d['hideContactInfo'] ?? false;
        _isPromotionalOptIn = d['isPromotionalOptIn'] ?? true;
        final int targetStep = (widget as RegistrationWizard).initialStep != null
            ? ((widget as RegistrationWizard).initialStep! - 1)
            : (d['currentStep'] as int? ?? 0);
        _currentStep = targetStep.clamp(0, _totalSteps - 1);
      });
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _pageController.hasClients
            ? _pageController.jumpToPage(_currentStep)
            : null,
      );
    } catch (e) {
      debugPrint('Error loading registration wizard draft: $e');
    }
  }

  Future<void> _clearDraft({String? uid, String? email}) async {
    _debounceTimer?.cancel();
    try {
      await RegistrationDraftCleanupHelper.clearAllDraftAndLeadRecords(
        uid: uid,
        email: email,
        incompleteId: incompleteRegistrationId,
      );
      incompleteRegistrationId = null;
    } catch (e) {
      debugPrint('Error clearing registration draft: $e');
    }
  }

  @override
  void dispose() {
    _cancelPhotoReviewListeners();
    _emailController.removeListener(_refreshPhotoReviewListeners);
    TharavaduService.instance.removeListener(_onClansUpdated);
    WidgetsBinding.instance.removeObserver(this);
    _debounceTimer?.cancel();
    _aiProcessingSafetyTimer?.cancel();
    for (var c in [
      _pageController,
      _nameController,
      _phoneController,
      _primaryTharavaduController,
      _publicDisplayNumberController,
      _otpController,
      _fatherNameController,
      _motherNameController,
      _houseNameController,
      _fatherClanController,
      _motherClanController,
      _mothersTarawadController,
      _educationOtherController,
      _careerDetailController,
      _customHobbyController,
      _aboutMeController,
      _agentCodeController,
      _dobDayController,
      _dobMonthController,
      _dobYearController,
      _emailController,
      _passwordController,
      _confirmPasswordController,
      _idNumberController,
      _boysCountController,
      _girlsCountController,
      _pincodeController,
      _digipinController,
      _districtController,
      _talukController,
      _panchayathController,
      _postOfficeController,
    ]) {
      c.dispose();
    }
    for (var f in [
      _dobDayFocus,
      _dobMonthFocus,
      _dobYearFocus,
      _idNumberFocus,
      _nameFocus,
      _emailFocus,
      _passwordFocus,
      _confirmPasswordFocus,
      _phoneFocus,
      _fatherNameFocus,
      _motherNameFocus,
      _primaryTharavaduFocus,
      _houseNameFocus,
      _fatherClanFocus,
      _motherClanFocus,
      _publicDisplayNumberFocus,
      _motherTongueFocus,
      _pincodeFocus,
      _districtFocus,
      _heightFocus,
      _weightFocus,
      _physicalStatusFocus,
      _educationLevelFocus,
      _careerSectorFocus,
      _jobFocus,
      _maritalStatusFocus,
      _acceptChildrenStatusFocus,
      _prefAgeMinFocus,
      _prefAgeMaxFocus,
      _prefEducationFocus,
      _prefCareerFocus,
      _prefDistrictFocus,
      _legal1Focus,
      _legal2Focus,
      _legal3Focus,
      _legal4Focus,
    ]) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _saveDraft();
    }
  }

  void _updateChildrenDetails() {
    _boysCount = int.tryParse(_boysCountController.text.trim()) ?? 0;
    _girlsCount = int.tryParse(_girlsCountController.text.trim()) ?? 0;
    setState(() {
      _childrenCount = _boysCount + _girlsCount;
    });
    _childrenGenders.clear();
    for (int i = 0; i < _boysCount; i++) {
      _childrenGenders.add('Son');
    }
    for (int i = 0; i < _girlsCount; i++) {
      _childrenGenders.add('Daughter');
    }
  }

  Future<void> _nextStep() async {
    bool ok = true;
    if (_currentStep == 0) {
      ok = _formKeyStep1.currentState?.validate() ?? false;
      if (ok) {
        final dStr = _dobDayController.text.trim();
        final mStr = _dobMonthController.text.trim();
        final yStr = _dobYearController.text.trim();
        final day = int.tryParse(dStr);
        final month = int.tryParse(mStr);
        final year = int.tryParse(yStr);

        if (dStr.isEmpty || mStr.isEmpty || yStr.isEmpty) {
          _showError('Please enter your complete Date of Birth');
          ok = false;
        } else if (day == null ||
            month == null ||
            year == null ||
            day < 1 ||
            day > 31 ||
            month < 1 ||
            month > 12 ||
            year < 1900 ||
            year > DateTime.now().year - 18) {
          _showError(
            'Please enter a valid Date of Birth (must be 18+ years old)',
          );
          ok = false;
        } else {
          try {
            final date = DateTime(year, month, day);
            if (date.day != day || date.month != month || date.year != year) {
              _showError('Please enter a valid calendar Date of Birth');
              ok = false;
            } else {
              _dob = date;
            }
          } catch (_) {
            _showError('Invalid Date of Birth format');
            ok = false;
          }
        }
      }
      String cleanPhone = _phoneController.text.trim();
      if (cleanPhone.startsWith('+91')) {
        cleanPhone = cleanPhone.substring(3);
      } else if (cleanPhone.startsWith('+')) {
        cleanPhone = cleanPhone.substring(1);
      }
      cleanPhone = cleanPhone.replaceAll(RegExp(r'\D'), '');
      if (cleanPhone.length == 12 && cleanPhone.startsWith('91')) {
        cleanPhone = cleanPhone.substring(2);
      } else if (cleanPhone.length == 11 && cleanPhone.startsWith('0')) {
        cleanPhone = cleanPhone.substring(1);
      }
      if (cleanPhone.length > 10) {
        cleanPhone = cleanPhone.substring(0, 10);
      }

      if (cleanPhone.length != 10 || !RegExp(r'^[6-9]\d{9}$').hasMatch(cleanPhone)) {
        _showError('സാധുവായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക.');
        ok = false;
      }

      if (ok && !_isPhoneVerified) {
        _showError('അടുത്ത ഘട്ടത്തിലേക്ക് കടക്കുന്നതിന് മുമ്പ് ദയവായി നിങ്ങളുടെ ഇമെയിൽ ഒടിപി വെരിഫൈ ചെയ്യുക.');
        ok = false;
        return;
      }

      if (ok) {

        setState(() => _isUploadingProfile = true);
        try {
          final prefs = await SharedPreferences.getInstance();
          if (!mounted) return;
          final canProceed = await Step1EmailCheckHelper.canProceedToStep2(
            context: context,
            prefs: prefs,
            rawEmail: _emailController.text,
          );
          if (!canProceed) {
            ok = false;
            return;
          }
        } catch (e) {
          debugPrint('Step 1 email check error: $e');
        } finally {
          if (mounted) setState(() => _isUploadingProfile = false);
        }
      }
    } else if (_currentStep == 1) {
      ok = _formKeyStep2.currentState?.validate() ?? false;
      if (ok) {
        _primaryTharavaduClan ??= _clans.cast<Clan?>().firstWhere(
          (c) =>
              c?.name.toLowerCase() ==
                  _primaryTharavaduController.text.trim().toLowerCase() ||
              c?.displayLabel.toLowerCase() ==
                  _primaryTharavaduController.text.trim().toLowerCase(),
          orElse: () => getClanByName(_primaryTharavaduController.text.trim()),
        );
        _fatherClan ??= _clans.cast<Clan?>().firstWhere(
          (c) =>
              c?.name.toLowerCase() ==
                  _fatherClanController.text.trim().toLowerCase() ||
              c?.displayLabel.toLowerCase() ==
                  _fatherClanController.text.trim().toLowerCase(),
          orElse: () => getClanByName(_fatherClanController.text.trim()),
        );
        _motherClan ??= _clans.cast<Clan?>().firstWhere(
          (c) =>
              c?.name.toLowerCase() ==
                  _motherClanController.text.trim().toLowerCase() ||
              c?.displayLabel.toLowerCase() ==
                  _motherClanController.text.trim().toLowerCase(),
          orElse: () => getClanByName(_motherClanController.text.trim()),
        );
        _primaryTharavaduClan = _motherClan;
        if (_motherClan != null) {
          _primaryTharavaduController.text = _motherClan!.displayLabel;
        }
        if (_fatherClan != null && _motherClan != null) {
          if (_fatherClan!.isBandhu && _motherClan!.isBandhu) {
            _showError('അനുവദനീയമല്ല: അച്ഛന്റെയും അമ്മയുടെയും ഗോത്രങ്ങൾ രണ്ടും ബന്ധു-ബന്ധു വരാൻ പാടില്ല.');
            ok = false;
          } else if (_fatherClan!.isPanthi && _motherClan!.isPanthi) {
            _showError('അനുവദനീയമല്ല: അച്ഛന്റെയും അമ്മയുടെയും ഗോത്രങ്ങൾ രണ്ടും പന്തി-പന്തി വരാൻ പാടില്ല.');
            ok = false;
          }
        }
      } else {
        final order = [
          step2Keys['primaryTharavadu'],
          step2Keys['house'],
          step2Keys['father'],
          step2Keys['mother'],
          step2Keys['forbidden'],
          step2Keys['restrictedList'],
          step2Keys['height'],
          step2Keys['weight'],
          step2Keys['blood'],
          step2Keys['physical'],
          step2Keys['education'],
          step2Keys['eduOther'],
        ];

        for (final key in order) {
          if (key?.currentState?.hasError == true) {
            final ctx = key?.currentContext;
            if (ctx != null) {
              Scrollable.ensureVisible(
                ctx,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                alignment: 0.1,
              );
              break;
            }
          }
        }
      }
    } else if (_currentStep == 2) {
      ok = _formKeyStep3.currentState?.validate() ?? false;
      final pin = _pincodeController.text.trim().isNotEmpty
          ? _pincodeController.text.trim()
          : (_pincode ?? '');
      if (pin.isEmpty || pin.length < 6) {
        _showError('ദയവായി ശരിയായ 6 അക്ക പിൻകോഡ് നൽകുക (Please enter a valid 6-digit Pincode)');
        ok = false;
      } else {
        _pincode = pin;
      }

      // Ensure all location variables are retained and synced
      if (_districtController.text.trim().isNotEmpty) {
        _district = _districtController.text.trim();
      }
      if (_talukController.text.trim().isNotEmpty) {
        _taluk = _talukController.text.trim();
      }
      if (_panchayathController.text.trim().isNotEmpty) {
        _panchayath = _panchayathController.text.trim();
      }
      if (_postOfficeController.text.trim().isNotEmpty) {
        _postOffice = _postOfficeController.text.trim();
      }
      if (_digipinController.text.trim().isNotEmpty) {
        _digipin = _digipinController.text.trim().toUpperCase();
      }
    } else if (_currentStep == 3) {
      ok = _formKeyStep4.currentState?.validate() ?? false;
    } else if (_currentStep == 4) {
      ok = _formKeyStep5.currentState?.validate() ?? false;
    } else if (_currentStep == 5) {
      ok = _formKeyStep6.currentState?.validate() ?? false;
    } else if (_currentStep == 6) {
      final formValid = _formKeyStep7.currentState?.validate() ?? false;
      final hasDoc = hasSelectedIdDocument;
      if (!hasDoc) {
        _showError('Please upload an ID document to proceed.');
        ok = false;
      } else if (!formValid) {
        ok = false;
      } else {
        ok = true;
      }
    } else if (_currentStep == 7) {
      if (_isUploadingProfile) {
        _showError(RegistrationLocalizer.tr(context, ml: 'ഫോട്ടോ ഡാറ്റാബേസിലേക്ക് സേവ് ചെയ്തു വരുന്നു. ദയവായി കാത്തിരിക്കുക...', en: 'Photo is uploading to database. Please wait...'));
        ok = false;
      } else if (!hasSelectedPhoto || _profilePhotoUrl == null || _profilePhotoUrl!.isEmpty) {
        final errMsg = RegistrationLocalizer.tr(context, ml: 'തുടരുന്നതിന് മുൻപ് പ്രൊഫൈൽ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്ത് ഡാറ്റാബേസിൽ ഉറപ്പുവരുത്തുക', en: 'Please upload and confirm a profile photo before proceeding.');
        setState(() {
          _profilePhotoError = errMsg;
        });
        _showError(errMsg);
        ok = false;
      } else if (!['approved', 'verified'].contains(
          (_photoReviewStatus ?? '').toLowerCase())) {
        _showError(
          'അഡ്മിൻ ഫോട്ടോ പരിശോധിച്ച് അംഗീകരിച്ചാൽ മാത്രമേ അടുത്ത ഘട്ടത്തിലേക്ക് പോകാൻ കഴിയൂ.',
        );
        ok = false;
      } else {
        ok = _formKeyStep8.currentState?.validate() ?? false;
      }
    } else if (_currentStep == 8) {
      ok = _formKeyStep9.currentState?.validate() ?? false;
      if (ok &&
          !(_legalCheck1 &&
              _legalCheck2 &&
              _legalCheck3 &&
              _legalCheck4)) {
        _showError(
          'ദയവായി എല്ലാ സത്യവാങ്മൂലങ്ങളും നിബന്ധനകളും അംഗീകരിക്കുക (Please accept all legal declarations)',
        );
        ok = false;
      }
    }

    if (!ok) {
      return;
    }
    if (_currentStep < _totalSteps - 1) {
      if (_pageController.hasClients) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      } else {
        setState(() => _currentStep++);
      }
      _saveDraft();
    } else {
      _submitFinal();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      _pageController.hasClients
          ? _pageController.previousPage(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            )
          : setState(() => _currentStep--);
      _saveDraft();
    }
  }

  bool get _isBusyLockedForBack =>
      _isPickerOrCameraActive ||
      _isAiProcessingId ||
      _isUploadingID ||
      _isUploadingProfile ||
      _isSubmitting;

  void _handleWizardBackNavigation() {
    if (_isBusyLockedForBack) {
      _showError(
        RegistrationLocalizer.tr(
          context,
          ml: 'ദയവായി കാത്തിരിക്കുക, രേഖ പ്രോസസ്സ് ചെയ്തുകൊണ്ടിരിക്കുന്നു...',
          en: 'Please wait while document processing completes...',
          hi: 'कृपया प्रतीक्षा करें, दस्तावेज़ संसाधित हो रहा है...',
        ),
      );
      return;
    }
    if (_currentStep > 0) {
      _previousStep();
      return;
    }
    _saveDraft();
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _promptMissingIdAtSubmit() async {
    await _saveDraft();
    if (!mounted) return;
    final action = await Step9MissingIdDialog.show(context);
    if (!mounted || action == null) return;
    if (action == MissingIdAction.camera) {
      await _pickAndUploadImage(false, ImageSource.camera);
    } else if (action == MissingIdAction.gallery) {
      await _pickAndUploadImage(false, ImageSource.gallery);
    } else if (action == MissingIdAction.goToStep7) {
      setState(() => _currentStep = 6);
      await _saveDraft();
    }
  }

  Future<void> _submitFinal() async {
    if (_isSubmitting) return;
    setState(() {
      _submitError = null;
      _isSubmitting = true;
    });
    debugPrint('\n=======================================');
    debugPrint('--- SUBMIT FINAL STARTED ---');
    final phone = _phoneController.text.trim();
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(_emailController.text);
    final bool hasRealEmail =
        cleanEmail.isNotEmpty &&
        cleanEmail.contains('@') &&
        !isSyntheticEmail(cleanEmail);

    // Pre-validate required local inputs & media BEFORE changing FirebaseAuth state
    final preTrimmedName = _nameController.text.trim();
    if (preTrimmedName.length < 2) {
      _showError(
        'ദയവായി ശരിയായ പേര് നൽകുക (Please enter your full name)',
      );
      setState(() => _isSubmitting = false);
      return;
    }

    if (!hasSelectedPhoto) {
      _showError(
        'ദയവായി പ്രൊഫൈൽ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക (Valid profile photo upload is required before submission).',
      );
      setState(() => _isSubmitting = false);
      return;
    }

    if (!hasSelectedIdDocument) {
      _showError(
        'ദയവായി തിരിച്ചറിയൽ രേഖയുടെ (PAN / Aadhaar) വ്യക്തമായ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.',
      );
      setState(() => _isSubmitting = false);
      await _promptMissingIdAtSubmit();
      return;
    }

    // Synthetic auth email used only as fallback for password authentication
    final authEmail = hasRealEmail ? cleanEmail : '$phone@auth.kurichiyar.com';
    final profileEmail = hasRealEmail ? cleanEmail : '';

    String password = _passwordController.text;
    if (password.isEmpty) {
      password = 'Kurichiyar@123';
    }
    debugPrint(
      'PHONE: $phone | AUTH_EMAIL: $authEmail | PROFILE_EMAIL: $profileEmail (hasRealEmail: $hasRealEmail)',
    );

    String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      try {
        final fbCred = await FirebaseAuth.instance.signInAnonymously();
        uid = fbCred.user?.uid ?? '';
      } catch (fbErr) {
        debugPrint('Firebase anonymous login notice: $fbErr');
      }
    }
    String? lastErrorMsg;
    try {
      debugPrint('ATTEMPTING FIREBASE SIGN IN...');
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: authEmail,
        password: password,
      );
      if (uid.isEmpty) uid = cred.user?.uid ?? '';
      debugPrint('SIGN IN SUCCESS. UID: $uid');
    } catch (e1) {
      debugPrint('SIGN IN FAILED: $e1');
      lastErrorMsg = e1.toString();
      debugPrint('ATTEMPTING FIREBASE SIGN UP...');
      try {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: authEmail,
          password: password,
        );
        uid = cred.user?.uid ?? '';
        debugPrint('SIGN UP SUCCESS. UID: $uid');
        lastErrorMsg = null;
      } catch (e2) {
        debugPrint('SIGN UP FAILED: $e2');
        lastErrorMsg = e2.toString();
      }
    }

    if (uid.isEmpty) {
      debugPrint('FALLBACK TO CURRENT SESSION...');
      uid = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (uid.isEmpty) {
        try {
          final anonCred = await FirebaseAuth.instance.signInAnonymously();
          uid = anonCred.user?.uid ?? '';
        } catch (_) {}
      }
      if (uid.isEmpty) {
        debugPrint(
          'CRITICAL: NO CURRENT USER UID. ATTEMPTING LOCAL TEMP ID FALLBACK.',
        );
        final prefs = await SharedPreferences.getInstance();
        final tid = prefs.getString('registration_temp_id');
        if (tid != null && tid.isNotEmpty) {
          uid = tid;
          debugPrint(
            'RECOVERED WITH TEMP ID: $uid (Auth Error: $lastErrorMsg)',
          );
        } else {
          debugPrint(
            'CRITICAL: NO UID OR TEMP ID AVAILABLE. ABORTING. Error: $lastErrorMsg',
          );
          _showError(
            lastErrorMsg != null
                ? 'Auth Error: $lastErrorMsg'
                : 'Unable to create or fetch Auth user session. Please check your credentials or try again.',
          );
          setState(() => _isSubmitting = false);
          return;
        }
      }
    }

    try {
      debugPrint('CHECKING EXISTING PROFILES FOR CONFLICTS...');
      final validation = await Step9SubmissionHelper.validateSubmission(
        db: FirebaseFirestore.instance,
        rawEmail: _emailController.text,
        phone: phone,
        currentUid: uid,
      );
      if (!validation.canProceed) {
        setState(() => _isSubmitting = false);
        return _showError(validation.errorMessage ?? 'Profile exists');
      }
    } catch (e) {
      debugPrint('EXISTING PROFILE CHECK ERROR (NON-FATAL): $e');
    }
    debugPrint('FINAL UID: $uid');

    final trimmedName = _nameController.text.trim();
    if (trimmedName.length < 2) {
      _showError(
        'ദയവായി ശരിയായ പേര് നൽകുക (Please enter your full name)',
      );
      setState(() => _isSubmitting = false);
      return;
    }

    // Ensure Profile Photo is uploaded to Firebase Storage and has a real HTTPS download URL
    if (_profilePhotoUrl == null || !_profilePhotoUrl!.startsWith('http')) {
      Uint8List? bytesToUpload = _profilePhotoBytes;
      if (bytesToUpload == null && !kIsWeb && _profilePhotoLocalPath != null) {
        try {
          final f = File(_profilePhotoLocalPath!);
          if (f.existsSync()) {
            bytesToUpload = await f.readAsBytes();
          }
        } catch (e) {
          debugPrint('Error reading local photo path: $e');
        }
      }

      if (bytesToUpload != null) {
        try {
          final fileName = '${DateTime.now().millisecondsSinceEpoch}_profile.jpg';
          final ref = FirebaseStorage.instance.ref().child('profiles/profile_photos/$fileName');
          await ref
              .putData(
                bytesToUpload,
                SettableMetadata(
                  contentType: 'image/jpeg',
                  customMetadata: {
                    'review_status': _photoReviewStatus ?? 'pending_review',
                    'moderation_status': _photoReviewStatus ?? 'pending_review',
                    'photo_type': 'primary_passport_profile',
                  },
                ),
              )
              .timeout(const Duration(seconds: 90));
          _profilePhotoUrl = await ref.getDownloadURL();
        } catch (uploadErr) {
          debugPrint('Profile photo upload at submit note: $uploadErr');
        }
      }
    }

    final resolvedSubmitPhoto = (_profilePhotoUrl != null && _profilePhotoUrl!.trim().isNotEmpty)
        ? resolveGsUrl(_profilePhotoUrl!.trim())
        : '';
    if (!resolvedSubmitPhoto.startsWith('https://')) {
      _showError(
        'ദയവായി പ്രൊഫൈൽ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക (Valid profile photo upload is required before submission).',
      );
      setState(() => _isSubmitting = false);
      return;
    }

    // Ensure ID Document is uploaded to Firebase Storage and has a real download URL
    if (_idDocumentUrl == null || !_idDocumentUrl!.startsWith('http')) {
      if (_idDocumentBytes == null && _idDocumentLocalPath != null && !kIsWeb) {
        try {
          final f = File(_idDocumentLocalPath!);
          if (f.existsSync()) {
            _idDocumentBytes = await f.readAsBytes();
          }
        } catch (e) {
          debugPrint('Error reading ID doc from path: $e');
        }
      }
      if (_idDocumentBytes != null) {
        try {
          final fileName = '${DateTime.now().millisecondsSinceEpoch}_id_doc.jpg';
          final authUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
          final ownerSegment = authUid.isNotEmpty ? authUid : uid;
          final storagePath = RegistrationIdStorageHelper.buildStoragePath(
            ownerUid: ownerSegment,
            fileName: fileName,
          );
          final ref = FirebaseStorage.instance.ref().child(storagePath);
          await ref.putData(_idDocumentBytes!, SettableMetadata(contentType: 'image/jpeg')).timeout(const Duration(seconds: 90));
          _idDocumentUrl = await ref.getDownloadURL();
        } catch (uploadErr) {
          debugPrint('ID document upload at submit note: $uploadErr');
        }
      }
    }

    if (_idDocumentUrl == null || !_idDocumentUrl!.startsWith('http')) {
      _showError(
        'ദയവായി തിരിച്ചറിയൽ രേഖയുടെ (PAN / Aadhaar) വ്യക്തമായ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.',
      );
      setState(() => _isSubmitting = false);
      await _promptMissingIdAtSubmit();
      return;
    }

    try {
      debugPrint('CALCULATING OUT OF CASTE...');
      final out = calculateIsOutOfCaste(
        _fatherClan?.id ?? 1,
        _motherClan?.id ?? 1,
      );
      final hasA = _agentCodeController.text.trim().isNotEmpty;

      debugPrint('PRIVACY LOGIC...');
      final isHidden = _isProfileHiddenPaid;
      DateTime? privacyExpiry;
      if (isHidden) {
        privacyExpiry = DateTime.now().add(
          Duration(days: 30 * _privacyDuration),
        );
      }

      final primaryTharavadu = _primaryTharavaduController.text.trim().isNotEmpty
          ? _primaryTharavaduController.text.trim()
          : (_primaryTharavaduClan?.name ?? (_houseNameController.text.trim().isNotEmpty ? _houseNameController.text.trim() : ''));
      final fatherTharavadu = _fatherClan?.name ?? _fatherClanController.text.trim();
      final motherTharavadu = _motherClan?.name ??
          (_motherClanController.text.trim().isNotEmpty
              ? _motherClanController.text.trim()
              : _mothersTarawadController.text.trim());
      final houseName = _houseNameController.text.trim();
      final finalPhotoUrl = resolvedSubmitPhoto;
      final finalIdUrl = _idDocumentUrl!;

      final fatherClanId = _fatherClan?.id ??
          (_fatherClanController.text.isNotEmpty
              ? getClanByName(_fatherClanController.text.trim())?.id ?? 1
              : 1);
      final motherClanId = _motherClan?.id ??
          (motherTharavadu.isNotEmpty
              ? getClanByName(motherTharavadu)?.id ?? 1
              : 1);

      final bool mIsBandhuInit = _motherClan?.isBandhu ?? false;
      final panthiClanInit = mIsBandhuInit ? fatherTharavadu : motherTharavadu;
      final bandhuClanInit = mIsBandhuInit ? motherTharavadu : fatherTharavadu;

      int computedAge = int.tryParse(ageController.text.trim()) ?? (_exactAge ?? 0);
      if (_dob != null) {
        final now = DateTime.now();
        int calc = now.year - _dob!.year;
        if (now.month < _dob!.month ||
            (now.month == _dob!.month && now.day < _dob!.day)) {
          calc--;
        }
        if (calc > 0) computedAge = calc;
      }

      debugPrint('BUILDING PAYLOAD...');
      String deviceId = LocalCacheService.instance.getOrCreateDeviceId();
      final pinVal = _pincodeController.text.trim().isNotEmpty
          ? _pincodeController.text.trim()
          : (_pincode ?? '');
      final distVal = _districtController.text.trim().isNotEmpty
          ? _districtController.text.trim()
          : (_district ?? '');
      final talukVal = _talukController.text.trim().isNotEmpty
          ? _talukController.text.trim()
          : (_taluk ?? '');
      final panchVal = _panchayathController.text.trim().isNotEmpty
          ? _panchayathController.text.trim()
          : (_panchayath ?? '');
      final postVal = _postOfficeController.text.trim().isNotEmpty
          ? _postOfficeController.text.trim()
          : (_postOffice ?? '');
      final digiVal = _digipinController.text.trim().isNotEmpty
          ? _digipinController.text.trim().toUpperCase()
          : (_digipin?.toUpperCase() ?? '');
      final guardianPhone = _gender == Gender.female
          ? (_publicDisplayNumberController.text.trim().isNotEmpty
              ? _publicDisplayNumberController.text.trim()
              : phone)
          : phone;

      final data = <String, dynamic>{
        ...RegistrationPayloadBuilder.buildCoreProfileData(
          uid: uid,
          profileEmail: profileEmail,
          phone: phone,
          fullName: trimmedName,
          age: computedAge,
          dob: _dob,
          photoUrl: finalPhotoUrl,
          photoReviewStatus: _photoReviewStatus ?? 'pending_review',
          idDocumentUrl: finalIdUrl,
          idType: _idType,
          idNumber: _idNumberController.text.trim(),
          gender: _gender == Gender.female ? 'Female' : 'Male',
          maritalStatus: _maritalStatus.name,
          primaryTharavadu: primaryTharavadu,
          motherTharavadu: motherTharavadu,
          fatherTharavadu: fatherTharavadu,
          motherClanId: motherClanId,
          fatherClanId: fatherClanId,
          houseName: houseName,
          fatherName: _fatherNameController.text.trim(),
          motherName: _motherNameController.text.trim(),
          isFatherDeceased: _isFatherDeceased,
          isMotherDeceased: _isMotherDeceased,
          isOutOfCaste: out,
          hasFamilyRestriction: _hasFamilyRestriction,
          restrictedClanIds: _selectedRestrictedFamilies.map((c) => c.id).toList(),
          restrictedClanNames: _selectedRestrictedFamilies.map((c) => c.name).toList(),
          bandhuList: [if (bandhuClanInit.isNotEmpty) bandhuClanInit],
          panthiList: [if (panthiClanInit.isNotEmpty) panthiClanInit],
          guardianPhone: guardianPhone,
          height: _height,
          weight: _weight,
          bloodGroup: _bloodGroup,
          physicalStatus: _physicalStatus ?? 'Normal / Fit',
          educationLevel: _educationLevel,
          educationSubClass: _educationSubClass,
          educationOther: _educationOtherController.text.trim(),
          careerSector: _careerSector,
          careerDetail: _careerDetailController.text.trim(),
          pincode: pinVal,
          district: distVal,
          taluk: talukVal,
          panchayath: panchVal,
          postOffice: postVal,
          digipin: digiVal,
        ),
        ...RegistrationPreferencesPayload.buildExtraData(
          smokingHabit: _smokingHabit,
          drinkingHabit: _drinkingHabit,
          hobbies: [
            ..._selectedHobbies,
            if (_customHobbyController.text.trim().isNotEmpty)
              _customHobbyController.text.trim(),
          ],
          timeline: _timeline,
          hasChildren: _hasChildren,
          readyToAcceptChildren: _readyToAcceptChildren,
          boysCount: int.tryParse(_boysCountController.text) ?? 0,
          girlsCount: int.tryParse(_girlsCountController.text) ?? 0,
          childrenGenders: _childrenGenders,
          prefAgeMin: _prefAgeMin.toInt(),
          prefAgeMax: _prefAgeMax.toInt(),
          prefEducation: _prefEducation,
          prefCareer: _prefCareer,
          prefDistrict: _prefDistrict,
          prefHabits: _prefHabits,
          prefRelocateToBrideHome: _prefRelocateToBrideHome,
          residencePreference: _residencePreference,
          parentCarePreference: _parentCarePreference,
          prefIncome: _prefIncome,
          agentCode: hasA ? _agentCodeController.text.trim() : null,
          motherTongue: _motherTongue,
          languagesKnown: _languagesKnown,
          coreValues: _coreValues,
          bio: _aboutMeController.text.trim(),
          acceptChildrenStatus: _acceptChildrenStatus,
          adoptionPreference: _adoptionPreference,
          groomStayWifeHouse: _gender == Gender.male ? _groomStayWifeHouse : null,
          brideHusbandStayHome:
              _gender == Gender.female ? _brideHusbandStayHome : null,
          willingMarryRemarriage:
              _maritalStatus == MaritalStatus.first ? _willingMarryRemarriage : null,
          firstMarriageAdoptChildren:
              (_maritalStatus == MaritalStatus.first &&
                      _willingMarryRemarriage == 'YES_WILLING')
                  ? _firstMarriageAdoptChildren
                  : null,
          firstMarriageMaxChildren:
              (_maritalStatus == MaritalStatus.first &&
                      _willingMarryRemarriage == 'YES_WILLING' &&
                      _firstMarriageAdoptChildren == 'YES_WILLING')
                  ? _firstMarriageMaxChildren
                  : null,
          isHidden: isHidden,
          privacyExpiry: privacyExpiry,
          isAutoRenewalEnabled: _isAutoRenewalEnabled,
          hideContactInfo: _hideContactInfo,
          isMarketingAllowed: _isMarketingAllowed,
          isPromotionalOptIn: _isPromotionalOptIn,
          legalCheck1: _legalCheck1,
          legalCheck2: _legalCheck2,
          legalCheck3: _legalCheck3,
          legalCheck4: _legalCheck4,
          deviceId: deviceId,
        ),
        if (_idVerificationSummary != null) ...{
          'id_verification_score': _idVerificationSummary!.overallScore,
          'id_clarity_score': _idVerificationSummary!.clarityScore,
          'id_number_photo_match': _idVerificationSummary!.numberMatchesPhoto,
        },
      };
      debugPrint('PAYLOAD BUILT SUCCESSFULLY.');

      // Enforce Unique Mobile Number across active accounts
      debugPrint('CHECKING MOBILE NUMBER UNIQUENESS...');
      final phoneToCheck =
          data['phone']?.toString().trim() ?? _phoneController.text.trim();
      if (phoneToCheck.isNotEmpty && phoneToCheck != '0000000000' && phoneToCheck != '9999999999') {
        try {
          final existingFs = await FirebaseFirestore.instance
              .collection('users')
              .where('phone', isEqualTo: phoneToCheck)
              .get()
              .timeout(const Duration(seconds: 4));
          for (final doc in existingFs.docs) {
            final docData = doc.data();
            final docEmail = ProfileEmailLookupHelper.normalizeEmail(docData['email']?.toString());
            final isDeleted = ProfileEmailLookupHelper.isDeletedMap(docData) ||
                docData['approval_status'] == 'deleted' ||
                docData['status'] == 'deleted';
            final isOrphanOrDraft = doc.id.startsWith('u_') ||
                doc.id.startsWith('lead_') ||
                doc.id.startsWith('draft_') ||
                doc.id.startsWith('anon_') ||
                docData['is_submitted'] != true;

            if (isDeleted || isOrphanOrDraft || docEmail == profileEmail || doc.id == uid) {
              try { await doc.reference.delete(); } catch (_) {}
            } else {
              throw Exception('MOBILE_IN_USE');
            }
          }
        } catch (e) {
          if (e.toString().contains('MOBILE_IN_USE')) rethrow;
          debugPrint('Firestore uniqueness check notice: $e');
        }

        try {
          final existingKp = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .where('phone', isEqualTo: phoneToCheck)
              .get()
              .timeout(const Duration(seconds: 4));

          for (final doc in existingKp.docs) {
            final docData = doc.data();
            final docEmail = ProfileEmailLookupHelper.normalizeEmail(docData['email']?.toString());
            final isDeleted = ProfileEmailLookupHelper.isDeletedMap(docData) ||
                docData['approval_status'] == 'deleted' ||
                docData['status'] == 'deleted';
            final isOrphanOrDraft = doc.id.startsWith('u_') ||
                doc.id.startsWith('lead_') ||
                doc.id.startsWith('draft_') ||
                doc.id.startsWith('anon_') ||
                docData['is_submitted'] != true;

            if (isDeleted || isOrphanOrDraft || docEmail == profileEmail || doc.id == uid) {
              try { await doc.reference.delete(); } catch (_) {}
            } else {
              throw Exception('MOBILE_IN_USE');
            }
          }
        } catch (e) {
          if (e.toString().contains('MOBILE_IN_USE')) rethrow;
          debugPrint('Firestore kurichiyar_profiles uniqueness check notice: $e');
        }
      }

      debugPrint('===========================================================');
      debugPrint('=== FINAL SUBMISSION LOCATION PAYLOAD VERIFICATION ===');
      debugPrint('pincode: "${data['pincode']}"');
      debugPrint('district: "${data['district']}"');
      debugPrint('taluk: "${data['taluk']}"');
      debugPrint('panchayath: "${data['panchayath']}"');
      debugPrint('grama_panchayath: "${data['grama_panchayath']}"');
      debugPrint('post_office: "${data['post_office']}"');
      debugPrint('digipin: "${data['digipin']}"');
      debugPrint('===========================================================');
      debugPrint('SAVING PROFILE TO FIRESTORE (PRIMARY SOURCE OF TRUTH)...');
      try {
        // Primary Document ID & Canonical Fields: Email is single primary user ID
        final primaryDocId = profileEmail.isNotEmpty ? profileEmail : (uid.isNotEmpty ? uid : FirebaseFirestore.instance.collection('kurichiyar_profiles').doc().id);
        uid = primaryDocId;
        data['id'] = primaryDocId;
        data['uid'] = primaryDocId;
        data['user_id'] = primaryDocId;
        if (profileEmail.isNotEmpty) data['email'] = profileEmail;

        data['status'] = 'PENDING';
        data['approval_status'] = 'pending';
        data['is_approved'] = false;
        data['isApproved'] = false;
        data['is_submitted'] = true;
        data['account_status'] = 'pending';
        data['verification_status'] = 'pending';
        data['is_deleted'] = false;
        data['created_at'] = FieldValue.serverTimestamp();
        data['updated_at'] = FieldValue.serverTimestamp();

        final bool mIsBandhuForData = _motherClan?.isBandhu ?? false;
        final motherNameForData = _motherClan?.displayName ??
            _motherClan?.nameMl ??
            _motherClan?.name ??
            _motherClanController.text.trim();
        final fatherNameForData = _fatherClan?.displayName ??
            _fatherClan?.nameMl ??
            _fatherClan?.name ??
            _fatherClanController.text.trim();
        final panthiClanForData = mIsBandhuForData ? fatherNameForData : motherNameForData;
        final bandhuClanForData = mIsBandhuForData ? motherNameForData : fatherNameForData;
        data['bandhu_list'] = [bandhuClanForData];
        data['panthi_list'] = [panthiClanForData];

        final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
        data['is_lifetime_paid'] = false;
        data['is_premium'] = false;
        data['isAdmin'] = false;
        data['is_admin'] = false;
        data['is_approved'] = false;
        data['isApproved'] = false;
        data['email_uid'] = primaryDocId;
        if (authUid.isNotEmpty) {
          data['auth_uid'] = authUid;
        }

        // 2. Auto-sync matrimony registration directly to ft_members (Family Tree module)
        final effectiveFtUid = uid.isNotEmpty ? uid : authUid;
        final bool mIsBandhu = _motherClan?.isBandhu ?? false;
        final motherName = _motherClan?.displayName ??
            _motherClan?.nameMl ??
            _motherClan?.name ??
            _motherClanController.text.trim();
        final fatherName = _fatherClan?.displayName ??
            _fatherClan?.nameMl ??
            _fatherClan?.name ??
            _fatherClanController.text.trim();
        final panthiClan = mIsBandhu ? fatherName : motherName;
        final bandhuClan = mIsBandhu ? motherName : fatherName;

        final Map<String, dynamic>? ftData = effectiveFtUid.isNotEmpty
            ? {
                'uid': effectiveFtUid,
                'full_name': _nameController.text.trim(),
                'phone': phone,
                'gender': _gender.name,
                'dob': _dob != null
                    ? '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}'
                    : null,
                'date_of_birth': _dob != null
                    ? '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}'
                    : null,
                'father_name': _fatherNameController.text.trim(),
                'fatherName': _fatherNameController.text.trim(),
                'father_full_name': _fatherNameController.text.trim(),
                'mother_name': _motherNameController.text.trim(),
                'motherName': _motherNameController.text.trim(),
                'mother_full_name': _motherNameController.text.trim(),
                'house_name': _houseNameController.text.trim(),
                'houseName': _houseNameController.text.trim(),
                'tharavadu': primaryTharavadu,
                'primary_tharavadu': primaryTharavadu,
                'primaryTharavadu': primaryTharavadu,
                'mother_tharavadu': motherName,
                'motherTharavadu': motherName,
                'father_tharavadu': fatherName,
                'fatherTharavadu': fatherName,
                'panthi_tharavadu': panthiClan,
                'bandhu_tharavadu': bandhuClan,
                'bandhu_list': [bandhuClan],
                'panthi_list': [panthiClan],
                'mother_category': mIsBandhu ? 'Bandhu' : 'Panthi',
                'father_category': mIsBandhu ? 'Panthi' : 'Bandhu',
                'mother_tharavadu_name': motherName,
                'father_tharavadu_name': fatherName,
                'profile_photo': finalPhotoUrl,
                'profilePhoto': finalPhotoUrl,
                'profile_photo_url': finalPhotoUrl,
                'profilePhotoUrl': finalPhotoUrl,
                'photo_url': finalPhotoUrl,
                'photoUrl': finalPhotoUrl,
                'image_url': finalPhotoUrl,
                'imageUrl': finalPhotoUrl,
                'profile_image': finalPhotoUrl,
                'profileImage': finalPhotoUrl,
                'id_document_url': finalIdUrl,
                'idDocumentUrl': finalIdUrl,
                'pan_card_url': finalIdUrl,
                'approval_status': 'pending',
                'photo_review_status': _photoReviewStatus ?? 'pending_review',
                'photo_moderation_status': _photoReviewStatus ?? 'pending_review',
                'source': 'matrimony_auto_sync',
                'created_at': FieldValue.serverTimestamp(),
                'updated_at': FieldValue.serverTimestamp(),
              }
            : null;

        final writeResult = await RegistrationFirestoreWriter.writePendingProfile(
          db: FirebaseFirestore.instance,
          profileData: data,
          primaryEmailUid: primaryDocId,
          authUid: authUid,
          ftUid: effectiveFtUid,
          ftData: ftData,
        );
        if (!writeResult.savedPrimary) {
          throw Exception(
            writeResult.lastError ?? 'Firestore save returned no persisted record',
          );
        }

        await LocalCacheService.instance.unmarkProfileDeleted(uid);
        if (authUid.isNotEmpty) {
          await LocalCacheService.instance.unmarkProfileDeleted(authUid);
        }
        await AdminProfileApprovalService.syncEmailLookup(
          db: FirebaseFirestore.instance,
          uid: primaryDocId,
          authUid: authUid.isNotEmpty ? authUid : uid,
          email: profileEmail,
          fields: {
            'approval_status': 'pending',
            'email_uid': primaryDocId,
            'photo_review_status': _photoReviewStatus ?? 'pending_review',
            'photo_moderation_status': _photoReviewStatus ?? 'pending_review',
            'is_approved': false,
            'is_verified': false,
          },
        );
        debugPrint('FIRESTORE PROFILE SAVE COMPLETE: ${writeResult.savedPaths}');

        if (mounted) {
          setState(() {
            _isSubmitting = false;
          });
        }

        // 👨‍👩‍👧‍👦 Two-way automatic parent-child reciprocal linking
        FamilyLinkService().performTwoWayParentChildLinking(
          memberUid: effectiveFtUid,
          memberName: _nameController.text.trim(),
          memberGender: _gender.name,
          memberPhone: phone,
          memberTharavadu: primaryTharavadu,
          memberDob: _dob != null
              ? '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}'
              : null,
          fatherName: _fatherNameController.text.trim(),
          motherName: _motherNameController.text.trim(),
        );
      } catch (fsErr) {
        debugPrint('FIRESTORE SAVE FAILED: $fsErr');
        _showError(
          'പ്രൊഫൈൽ വിവരങ്ങൾ സെർവറിലേക്ക് സേവ് ചെയ്യാൻ സാധിച്ചില്ല. ഇന്റർനെറ്റ് പരിശോധിച്ചു വീണ്ടും ശ്രമിക്കുക.',
        );
        if (mounted) {
          setState(() => _isSubmitting = false);
        }
        return;
      }

      debugPrint('CLEARING DRAFT & TRIGGERING NAVIGATION...');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('registration_submitted', true);
      final fbAuthUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final canonicalUserId = profileEmail.isNotEmpty
          ? profileEmail
          : (uid.isNotEmpty ? uid : fbAuthUid);
      if (canonicalUserId.isNotEmpty) {
        await prefs.setString('pending_user_id', canonicalUserId);
        await prefs.setString('auth_user_id', canonicalUserId);
        await prefs.setString('pending_user_email', authEmail);
        await prefs.setString('pending_user_password', password);
      }
      if (fbAuthUid.isNotEmpty && fbAuthUid != canonicalUserId) {
        await prefs.setString('firebase_auth_uid', fbAuthUid);
      }
      await _clearDraft(uid: canonicalUserId, email: profileEmail);
      if (fbAuthUid.isNotEmpty && fbAuthUid != canonicalUserId) {
        await _clearDraft(uid: fbAuthUid, email: profileEmail);
      }

      // Trigger Instant High-Priority Admin Notification with Sound
      try {
        final registeredName =
            data['name']?.toString() ?? _nameController.text.trim();
        final registeredPhone =
            data['phone']?.toString() ?? _phoneController.text.trim();
        final registeredUserId = canonicalUserId;
        NotificationManager.instance.notifyAdminNewRegistration(
          userName: registeredName,
          userPhone: registeredPhone,
          userId: registeredUserId,
        );
      } catch (e) {
        debugPrint('Error triggering admin notification: $e');
      }

      // NAVIGATE DIRECTLY TO VERIFICATION PENDING SCREEN (POST-REGISTRATION REDIRECTION)
      try {
        final prefs = await SharedPreferences.getInstance();
        await SessionIdentityGuard.markPendingSubmission(
          prefs,
          uid: canonicalUserId,
          email: hasRealEmail ? profileEmail : authEmail,
          phone: phone,
        );
        await RegistrationRouteHelper.persistWebSession(
          uid: canonicalUserId,
          email: hasRealEmail ? profileEmail : authEmail,
          authUid: fbAuthUid,
          status: 'pending',
          isSubmitted: true,
        );
        await LocalCacheService.instance.clearAllProfileCaches();
        MockData().clearCurrentUserMemory();
      } catch (e) {
        debugPrint('Notice saving pending flags to prefs: $e');
      }

      if (mounted) {
        debugPrint('NAVIGATING TO VERIFICATION PENDING SCREEN...');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'പ്രൊഫൈൽ വിജയകരമായി സബ്മിറ്റ് ചെയ്തു. അഡ്മിന്റെ അപ്രൂവലിനായി കാത്തിരിക്കുന്നു.',
            ),
            backgroundColor: Color(0xFF2E7D32),
            duration: Duration(seconds: 4),
          ),
        );
        // അഡ്മിൻ അപ്രൂവലിനായി വെയിറ്റിംഗ് സ്ക്രീനിലേക്ക് റീഡയറക്റ്റ് ചെയ്യുന്നു
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/waiting',
          (r) => false,
        );
      }
      debugPrint('--- SUBMIT FINAL COMPLETED SUCCESSFULLY ---');
      debugPrint('=======================================\n');
    } on FirebaseException catch (pgError) {
      debugPrint('--- FIRESTORE EXCEPTION CAUGHT ---');
      debugPrint('Message: ${pgError.message}');
      debugPrint('Code: ${pgError.code}');
      if (mounted) {
        if (pgError.code == 'already-exists' || pgError.code == '23505') {
          setState(() {
            _submitError =
                'This phone number is already registered in our system. Each child must have a unique mobile number.';
          });
        } else {
          showDialog(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Database Insert Failed'),
              content: Text('Error: ${pgError.message}\nCode: ${pgError.code}'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e, stacktrace) {
      if (e.toString().contains('MOBILE_IN_USE')) {
        if (mounted) {
          setState(() {
            _submitError =
                'This phone number is already registered. Each profile must have a unique mobile number.';
          });
        }
        return;
      }
      debugPrint('--- UNKNOWN EXCEPTION CAUGHT ---');
      debugPrint('Error: $e');
      debugPrint('Stacktrace: $stacktrace');
      if (mounted) {
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('System Error'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showAddTharavaduDialog(BuildContext ctx) {
    showAddTharavaduDialog(ctx);
  }

  final _formKeyStep1 = GlobalKey<FormState>(),
      _formKeyStep2 = GlobalKey<FormState>(),
      _formKeyStep3 = GlobalKey<FormState>(),
      _formKeyStep4 = GlobalKey<FormState>(),
      _formKeyStep5 = GlobalKey<FormState>(),
      _formKeyStep6 = GlobalKey<FormState>(),
      _formKeyStep7 = GlobalKey<FormState>(),
      _formKeyStep8 = GlobalKey<FormState>(),
      _formKeyStep9 = GlobalKey<FormState>();
  final _nameController = TextEditingController(),
      _phoneController = TextEditingController(),
      _primaryTharavaduController = TextEditingController(),
      _publicDisplayNumberController = TextEditingController(),
      _otpController = TextEditingController(),
      _fatherNameController = TextEditingController(),
      _motherNameController = TextEditingController(),
      _houseNameController = TextEditingController(),
      _fatherClanController = TextEditingController(),
      _motherClanController = TextEditingController(),
      _mothersTarawadController = TextEditingController(),
      _educationOtherController = TextEditingController(),
      _careerDetailController = TextEditingController(),
      _customHobbyController = TextEditingController(),
      _aboutMeController = TextEditingController(),
      _agentCodeController = TextEditingController(),
      _pincodeController = TextEditingController(),
      _digipinController = TextEditingController(),
      _districtController = TextEditingController(),
      _talukController = TextEditingController(),
      _panchayathController = TextEditingController(),
      _postOfficeController = TextEditingController();
  final _emailController = TextEditingController(),
      _passwordController = TextEditingController(),
      _confirmPasswordController = TextEditingController();
  final _idNumberController = TextEditingController();
  final _idNumberFocus = FocusNode();
  final _boysCountController = TextEditingController(),
      _girlsCountController = TextEditingController();
  final ageController = TextEditingController();
  final _dobDayController = TextEditingController(),
      _dobMonthController = TextEditingController(),
      _dobYearController = TextEditingController();
  final _dobDayFocus = FocusNode(),
      _dobMonthFocus = FocusNode(),
      _dobYearFocus = FocusNode();

  // Validation FocusNodes
  final _nameFocus = FocusNode(),
      _emailFocus = FocusNode(),
      _passwordFocus = FocusNode(),
      _confirmPasswordFocus = FocusNode(),
      _phoneFocus = FocusNode();
  final _fatherNameFocus = FocusNode(),
      _motherNameFocus = FocusNode(),
      _primaryTharavaduFocus = FocusNode(),
      _houseNameFocus = FocusNode(),
      _fatherClanFocus = FocusNode(),
      _motherClanFocus = FocusNode();
  final _publicDisplayNumberFocus = FocusNode(),
      _motherTongueFocus = FocusNode(),
      _pincodeFocus = FocusNode(),
      _districtFocus = FocusNode();
  final _heightFocus = FocusNode(),
      _weightFocus = FocusNode(),
      _physicalStatusFocus = FocusNode(),
      _educationLevelFocus = FocusNode(),
      _careerSectorFocus = FocusNode(),
      _jobFocus = FocusNode();
  final _maritalStatusFocus = FocusNode(),
      _acceptChildrenStatusFocus = FocusNode();
  final _prefAgeMinFocus = FocusNode(),
      _prefAgeMaxFocus = FocusNode(),
      _prefEducationFocus = FocusNode(),
      _prefCareerFocus = FocusNode(),
      _prefDistrictFocus = FocusNode();
  final _legal1Focus = FocusNode(),
      _legal2Focus = FocusNode(),
      _legal3Focus = FocusNode(),
      _legal4Focus = FocusNode();

  DateTime? _dob;
  Gender _gender = Gender.male;
  Clan? _primaryTharavaduClan, _fatherClan, _motherClan;
  String _idType = 'Aadhaar Card';
  String? _detectedIdType;
  bool _hasManuallyEditedIdNumber = false;
  String? _lastExtractedIdOcrText;
  String? _lastExtractedIdNumber;
  String? _lastAutoFilledNumberForCurrentDoc;
  IdImageClarityResult? _lastIdClarity;
  IdVerificationSummary? _idVerificationSummary;

  void _startAiProcessingIndicator() {
    _aiProcessingSafetyTimer?.cancel();
    if (mounted) {
      setState(() => _isAiProcessingId = true);
    } else {
      _isAiProcessingId = true;
    }
    _aiProcessingSafetyTimer = Timer(const Duration(seconds: 10), () {
      _clearAiProcessingIndicator();
    });
  }

  void _clearAiProcessingIndicator() {
    _aiProcessingSafetyTimer?.cancel();
    _aiProcessingSafetyTimer = null;
    if (!_isAiProcessingId) return;
    if (mounted) {
      setState(() => _isAiProcessingId = false);
    } else {
      _isAiProcessingId = false;
    }
  }

  void _recomputeIdVerification() {
    if (!hasSelectedIdDocument) return;
    final summary = IdVerificationCalculator.evaluate(
      clarity: _lastIdClarity,
      selectedIdType: _idType,
      detectedIdType: _detectedIdType,
      extractedNumber: _lastExtractedIdNumber,
      enteredNumber: _idNumberController.text,
      rawOcrText: _lastExtractedIdOcrText,
      photoByteLength: _idDocumentBytes?.length ?? 0,
    );
    if (mounted) {
      setState(() => _idVerificationSummary = summary);
    } else {
      _idVerificationSummary = summary;
    }
  }

  void _markIdNumberManuallyEdited() {
    _hasManuallyEditedIdNumber = _idNumberController.text.trim().isNotEmpty;
    _recomputeIdVerification();
  }

  void _clearIdNumber() {
    setState(() {
      _hasManuallyEditedIdNumber = false;
      _lastAutoFilledNumberForCurrentDoc = null;
      _idNumberController.clear();
    });
    _recomputeIdVerification();
    _saveDraft();
  }

  void _selectIdDocumentType(String nextType) {
    setState(() {
      _idType = nextType;
      _detectedIdType = null;
      final cachedOcr = _lastExtractedIdOcrText;
      if (cachedOcr != null && cachedOcr.isNotEmpty) {
        final candidate = IdDocumentOcrExtractor.extractIdNumber(
          cachedOcr,
          nextType,
        );
        _lastExtractedIdNumber = candidate;
        final resolved = Step7IdProcessingHelper.resolveNumberForNewDocument(
          existingText: _idNumberController.text,
          hasManuallyEdited: _hasManuallyEditedIdNumber,
          lastAutoFilledNumber: _lastAutoFilledNumberForCurrentDoc,
          detectedType: nextType,
          extractedNumber: candidate,
        );
        if (resolved.resetManualEditFlag) {
          _hasManuallyEditedIdNumber = false;
        }
        _lastAutoFilledNumberForCurrentDoc = resolved.nextAutoFilledNumber;
        if (resolved.shouldUpdateText) {
          _idNumberController.value = TextEditingValue(
            text: resolved.nextNumber,
            selection: TextSelection.collapsed(
              offset: resolved.nextNumber.length,
            ),
          );
        }
      }
    });
    _recomputeIdVerification();
    _saveDraft();
  }

  void _applyOcrTextToIdField(
    String extractedText, {
    bool notify = true,
    bool isNewPhoto = false,
  }) {
    _lastExtractedIdOcrText = extractedText;
    final inspected = IdDocumentOcrExtractor.inspectDocument(
      extractedText,
      preferredType: _idType,
    );
    final detectedType = inspected.detectedType;
    final candidate = inspected.number;
    _lastExtractedIdNumber = candidate;

    final resolved = isNewPhoto
        ? Step7IdProcessingHelper.resolveNumberForNewDocument(
            existingText: _idNumberController.text,
            hasManuallyEdited: _hasManuallyEditedIdNumber,
            lastAutoFilledNumber: _lastAutoFilledNumberForCurrentDoc,
            detectedType: detectedType ?? _idType,
            extractedNumber: candidate,
          )
        : (
            nextNumber: candidate?.trim() ?? '',
            shouldUpdateText: IdDocumentOcrExtractor.shouldAutoFillExtractedNumber(
              hasManuallyEdited: _hasManuallyEditedIdNumber,
              currentText: _idNumberController.text,
              extractedNumber: candidate,
            ),
            resetManualEditFlag: false,
            nextAutoFilledNumber: candidate?.trim(),
          );

    setState(() {
      if (detectedType != null && detectedType.isNotEmpty) {
        _detectedIdType = detectedType;
        _idType = detectedType;
      } else {
        _detectedIdType = null;
      }
      if (resolved.resetManualEditFlag) {
        _hasManuallyEditedIdNumber = false;
      }
      _lastAutoFilledNumberForCurrentDoc = resolved.nextAutoFilledNumber;
      if (resolved.shouldUpdateText) {
        _idNumberController.value = TextEditingValue(
          text: resolved.nextNumber,
          selection: TextSelection.collapsed(
            offset: resolved.nextNumber.length,
          ),
        );
      }
    });

    _recomputeIdVerification();
    _saveDraft();

    if (notify && resolved.shouldUpdateText && resolved.nextNumber.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            RegistrationLocalizer.tr(
              context,
              ml: 'തിരിച്ചറിയൽ നമ്പർ ഓട്ടോ-ഫിൽ ചെയ്തു ✓ (തെറ്റുണ്ടെങ്കിൽ തിരുത്താം)',
              en: 'ID Number Auto-Filled ✨ (Edit if needed)',
              hi: 'पहचान संख्या स्वतः भरी गई ✨ (यदि आवश्यक हो तो संपादित करें)',
            ),
          ),
          backgroundColor: Colors.indigo,
        ),
      );
    }
  }
  String? _timeline,
      _residencePreference,
      _parentCarePreference,
      _motherTongue,
      _coreValues,
      _pincode,
      _digipin,
      _panchayath,
      _postOffice,
      _taluk,
      _district,
      _height,
      _weight,
      _bloodGroup,
      _physicalStatus,
      _educationLevel,
      _educationSubClass,
      _careerSector,
      _smokingHabit,
      _drinkingHabit,
      _idDocumentUrl,
      _profilePhotoUrl,
      _photoReviewStatus;
  String? _photoRejectionReason;
  int _photoRejectionCount = 0;
  String? _photoAdminCustomNote;
  final List<StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
      _photoReviewSubscriptions = [];
  Set<String> _photoReviewListeningIds = <String>{};

  void _cancelPhotoReviewListeners() {
    for (final sub in _photoReviewSubscriptions) {
      sub.cancel();
    }
    _photoReviewSubscriptions.clear();
    _photoReviewListeningIds = <String>{};
  }

  void _handlePhotoReviewSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    if (!mounted || data == null) return;
    final status = (data['photo_review_status'] ??
            data['photo_moderation_status'] ??
            data['photo_status'] ??
            '')
        .toString()
        .toLowerCase();
    final rawCount = data['photo_rejection_count'] ?? data['photoRejectionCount'];
    final parsedCount = rawCount is int
        ? rawCount
        : rawCount is num
            ? rawCount.toInt()
            : int.tryParse(rawCount?.toString() ?? '') ?? 0;
    setState(() {
      if (status.isNotEmpty) _photoReviewStatus = status;
      _photoRejectionReason = data['photo_rejection_reason']?.toString();
      _photoRejectionCount = parsedCount < 0 ? 0 : parsedCount;
      final note = (data['photo_admin_custom_note'] ??
              data['photoAdminCustomNote'] ??
              data['admin_custom_note'])
          ?.toString()
          .trim();
      _photoAdminCustomNote = (note == null || note.isEmpty) ? null : note;
    });
  }

  void _refreshPhotoReviewListeners() {
    if (!mounted) return;
    final fbUser = FirebaseAuth.instance.currentUser;
    final authUid = fbUser?.uid.trim() ?? '';
    final emailFromCtrl = ProfileEmailLookupHelper.normalizeEmail(
      _emailController.text.trim(),
    );
    final emailFromAuth = ProfileEmailLookupHelper.normalizeEmail(
      fbUser?.email ?? '',
    );
    final cleanEmail = emailFromCtrl.isNotEmpty ? emailFromCtrl : emailFromAuth;

    final targetIds = <String>{
      if (authUid.isNotEmpty) authUid,
      if (cleanEmail.isNotEmpty) cleanEmail,
    };

    if (setEquals(targetIds, _photoReviewListeningIds)) return;
    _cancelPhotoReviewListeners();
    _photoReviewListeningIds = targetIds;

    for (final docId in targetIds) {
      _photoReviewSubscriptions.add(
        FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(docId)
            .snapshots()
            .listen(
              _handlePhotoReviewSnapshot,
              onError: (Object error) {
                debugPrint('Photo review listener notice ($docId): $error');
              },
            ),
      );
    }
  }
  Uint8List? _profilePhotoBytes;
  Uint8List? _step8RawProfilePhotoBytes;
  Uint8List? _idDocumentBytes;

  Future<void> _handlePickedStep8ProfilePhoto(XFile img) async {
    final rawBytes = await img.readAsBytes();
    final aiCheck = await Step8AiPhotoDetector.inspect(
      bytes: rawBytes,
      fileName: img.name,
      filePath: img.path,
      mimeType: img.mimeType,
    );
    if (!aiCheck.isAllowed) {
      _rejectStep8AiPhoto(aiCheck.errorMessageMl);
      return;
    }
    if (!mounted) return;
    final selection = await Step8PassportCropDialog.show(
      context,
      sourceBytes: rawBytes,
    );
    if (selection == null || !mounted) return;
    _step8RawProfilePhotoBytes = rawBytes;
    await _processStep8CroppedSelection(selection, sourceName: img.name);
  }

  void _rejectStep8AiPhoto(String errorMessageMl) {
    if (mounted) {
      setState(() {
        _profilePhotoError = errorMessageMl;
        _profilePhotoBytes = null;
        _profilePhotoLocalPath = null;
        _profilePhotoUrl = null;
        _photoReviewStatus = null;
        _step8RawProfilePhotoBytes = null;
        _isUploadingProfile = false;
      });
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            errorMessageMl,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(seconds: 5),
        ),
      );
    } else {
      _profilePhotoError = errorMessageMl;
      _profilePhotoBytes = null;
      _profilePhotoLocalPath = null;
      _profilePhotoUrl = null;
      _step8RawProfilePhotoBytes = null;
      _isUploadingProfile = false;
    }
    _saveDraft();
  }

  Future<void> _openStep8Cropper() async {
    if (_isUploadingProfile) return;
    final hadVerifiedRaw = _step8RawProfilePhotoBytes != null;
    final raw = await Step8PassportPhotoHelper.resolveEditableBytes(
      rawBytes: _step8RawProfilePhotoBytes,
      currentBytes: _profilePhotoBytes,
      localPath: _profilePhotoLocalPath,
      remoteUrl: _profilePhotoUrl,
    );
    if (!mounted) return;
    if (raw == null || raw.isEmpty) {
      _showImageSourceActionSheet(true);
      return;
    }
    if (!hadVerifiedRaw) {
      final aiCheck = await Step8AiPhotoDetector.inspect(
        bytes: raw,
        filePath: _profilePhotoLocalPath,
      );
      if (!aiCheck.isAllowed) {
        _rejectStep8AiPhoto(aiCheck.errorMessageMl);
        return;
      }
      if (!mounted) return;
    }
    _step8RawProfilePhotoBytes ??= raw;
    final selection = await Step8PassportCropDialog.show(
      context,
      sourceBytes: raw,
    );
    if (selection == null || !mounted) return;
    await _processStep8CroppedSelection(selection);
  }

  Future<void> _processStep8CroppedSelection(
    Step8CropSelection selection, {
    String sourceName = 'passport_profile',
  }) async {
    if (mounted) {
      setState(() {
        _profilePhotoError = null;
        _isUploadingProfile = true;
      });
    }
    try {
      final encoded = await Step8PassportPhotoHelper.cropFromSelection(
        selection,
      );
      if (!mounted) return;
      await _applyAndUploadStep8PassportPhoto(encoded, sourceName: sourceName);
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingProfile = false);
      }
      debugPrint('Step 8 crop processing notice: $e');
    }
  }

  Future<User> _ensureStep8FirebaseAuth() async {
    final existing = FirebaseAuth.instance.currentUser;
    if (existing != null) return existing;
    try {
      final cred = await FirebaseAuth.instance.signInAnonymously();
      final user = cred.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'null-user',
          message: 'Firebase anonymous sign-in returned no user session.',
        );
      }
      return user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'operation-not-allowed' ||
          e.code == 'admin-restricted-operation') {
        throw Exception(
          'Anonymous sign-in is disabled in Firebase Authentication (${e.code}). Enable the Anonymous provider in Firebase Console or continue with Google Sign-In.',
        );
      }
      rethrow;
    }
  }

  Future<void> _applyAndUploadStep8PassportPhoto(
    Step8PassportEncodeResult encoded, {
    String sourceName = 'passport_profile',
  }) async {
    final bytes = encoded.bytes;
    final tempFile = await Step8PassportPhotoHelper.writeTempPassportFile(bytes);
    final baseName = sourceName.replaceAll(RegExp(r'\.[^.]+$'), '');
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$baseName.jpg';

    if (mounted) {
      setState(() {
        _profilePhotoError = null;
        _profilePhotoBytes = bytes;
        _profilePhotoLocalPath = tempFile?.path;
        _photoRejectionReason = null;
        _isUploadingProfile = true;
      });
    }
    _saveDraft();

    try {
      if (tempFile != null) {
        final valResult = await PhotoQualityValidatorService.instance
            .validateProfilePhoto(tempFile, checkTextOcr: false);
        if (!valResult.isValid) {
          if (!mounted) return;
          final errMsg = valResult.getLocalizedMessage(context);
          setState(() {
            _profilePhotoError = errMsg;
            _profilePhotoBytes = null;
            _profilePhotoLocalPath = null;
            _profilePhotoUrl = null;
            _photoReviewStatus = null;
            _isUploadingProfile = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errMsg),
              backgroundColor: Colors.red.shade800,
              duration: const Duration(seconds: 4),
            ),
          );
          return;
        }
      }

      await _ensureStep8FirebaseAuth();
      final ref = FirebaseStorage.instance
          .ref()
          .child('profiles/profile_photos/$fileName');
      await ref
          .putData(
            bytes,
            SettableMetadata(
              contentType: 'image/jpeg',
              customMetadata: const {
                'review_status': 'pending_review',
                'moderation_status': 'pending_review',
                'photo_type': 'primary_passport_profile',
              },
            ),
          )
          .timeout(const Duration(seconds: 120));
      final url = await ref.getDownloadURL();

      if (mounted) {
        setState(() {
          _profilePhotoUrl = url;
          _photoRejectionReason = null;
          _profilePhotoError = null;
        });
      }

      await _syncStep8PhotoToFirestore(url);
    } catch (e) {
      debugPrint('Step 8 passport upload notice: $e');
      if (mounted) {
        setState(() {
          _photoReviewStatus = null;
          _profilePhotoError =
              'ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യാൻ കഴിഞ്ഞില്ല ($e). ദയവായി വീണ്ടും ശ്രമിക്കുക.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ഫോട്ടോ അപ്‌ലോഡ് പരാജയപ്പെട്ടു: $e',
            ),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingProfile = false);
      }
    }
  }

  Future<void> _syncStep8PhotoToFirestore(String url) async {
    bool syncedToFirestore = false;
    String? lastFsErr;
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      _emailController.text.trim(),
    );
    final uid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    final targetIds = <String>{
      if (uid.isNotEmpty) uid,
      if (cleanEmail.isNotEmpty) cleanEmail,
    };

    if (url.isNotEmpty && targetIds.isNotEmpty) {
      for (final docId in targetIds) {
        try {
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(docId)
              .set({
            'photo_url': url,
            'photoUrl': url,
            'profile_photo_url': url,
            'photo_review_status': 'pending_review',
            'photo_moderation_status': 'pending_review',
            'photo_status': 'pending_review',
            'photo_uploaded_at': FieldValue.serverTimestamp(),
            'is_anonymous': false,
            'is_registration_photo_pending': true,
            'photo_rejection_reason': FieldValue.delete(),
            if (_nameController.text.trim().isNotEmpty)
              'full_name': _nameController.text.trim(),
            if (_nameController.text.trim().isNotEmpty)
              'name': _nameController.text.trim(),
            if (cleanEmail.isNotEmpty) 'email': cleanEmail,
            if (_phoneController.text.trim().isNotEmpty)
              'phone': _phoneController.text.trim(),
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          syncedToFirestore = true;
        } catch (fsErr) {
          lastFsErr = fsErr.toString();
          debugPrint('Firestore photo sync notice ($docId): $fsErr');
        }
      }
    }

    if (mounted) {
      setState(() {
        if (syncedToFirestore) {
          _photoReviewStatus = 'pending_review';
          _profilePhotoError = null;
        } else {
          // Do not lock the user in "Pending Review" when nothing reached Firestore.
          _photoReviewStatus = null;
          final reason = targetIds.isEmpty
              ? 'Firebase അക്കൗണ്ട് ലോഗിൻ ചെയ്യപ്പെട്ടിട്ടില്ല.'
              : (lastFsErr ?? 'Database sync failed');
          _profilePhotoError =
              'ഫോട്ടോ അഡ്മിൻ പരിശോധനയ്ക്ക് സമർപ്പിക്കാൻ കഴിഞ്ഞില്ല ($reason). ദയവായി സൈൻ ഇൻ ചെയ്ത് / ഇന്റർനെറ്റ് പരിശോധിച്ച് Retry അമർത്തുക.';
        }
      });
    }

    _refreshPhotoReviewListeners();
    _saveDraft();

    if (mounted) {
      if (syncedToFirestore) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('പ്രൊഫൈൽ ഫോട്ടോ വിജയകരമായി അപ്‌ലോഡ് ചെയ്തു ✓'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'ഫോട്ടോ സ്റ്റോറേജിൽ അപ്‌ലോഡ് ആയി, പക്ഷേ അഡ്മിൻ പരിശോധനയ്ക്ക് സമർപ്പിക്കാൻ കഴിഞ്ഞില്ല: ${lastFsErr ?? "No signed-in user"}',
            ),
            backgroundColor: Colors.orange.shade900,
            duration: const Duration(seconds: 7),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () {
                unawaited(_syncStep8PhotoToFirestore(url));
              },
            ),
          ),
        );
      }
    }
  }
  String?
      _prefEducation,
      _prefCareer,
      _prefDistrict,
      _prefIncome,
      _acceptChildrenStatus,
      _adoptionPreference,
      _groomStayWifeHouse,
      _brideHusbandStayHome,
      _willingMarryRemarriage,
      _firstMarriageAdoptChildren,
      _firstMarriageMaxChildren;
  bool _isProfileHiddenPaid = false,
      _isAutoRenewalEnabled = false,
      _hideContactInfo = false,
      _isMarketingAllowed = false,
      _isPromotionalOptIn = true;
  bool get isPromotionalOptIn => _isPromotionalOptIn;
  set isPromotionalOptIn(bool val) => _isPromotionalOptIn = val;
  double _privacyFee = 100;
  int _privacyDuration = 6;
  double _prefAgeMin = 20, _prefAgeMax = 50;
  bool _hasCustomizedAgePref = false;
  List<String> _selectedHobbies = [],
      _childrenGenders = [],
      _languagesKnown = [],
      _postOffices = [];
  MaritalStatus _maritalStatus = MaritalStatus.first;
  bool? _hasChildren, _readyToAcceptChildren, _prefRelocateToBrideHome;
  int _childrenCount = 0, _boysCount = 0, _girlsCount = 0;
  String _prefHabits = 'Open';
  bool _legalCheck1 = false,
      _legalCheck2 = false,
      _legalCheck3 = false,
      _legalCheck4 = false;
  String? _profilePhotoError;
  int? _exactAge;
  // Family restriction fields (Step 2 warning feature)
  bool _hasFamilyRestriction = false;
  List<Clan> _selectedRestrictedFamilies = [];
  // Parent deceased status (Step 1)
  bool _isFatherDeceased = false;
  bool _isMotherDeceased = false;
  // Submission state flag (used by BottomBar) — mutated, cannot be final
  // ignore: prefer_final_fields
  bool _isSubmitting = false;

  bool get hasSelectedPhoto =>
      _profilePhotoBytes != null ||
      (!kIsWeb &&
          _profilePhotoLocalPath != null &&
          _profilePhotoLocalPath!.isNotEmpty) ||
      (_profilePhotoUrl != null && _profilePhotoUrl!.trim().startsWith('http'));

  bool get hasSelectedIdDocument =>
      _idDocumentBytes != null ||
      (_idDocumentLocalPath != null && _idDocumentLocalPath!.isNotEmpty) ||
      (_idDocumentUrl != null && _idDocumentUrl!.isNotEmpty);

}
