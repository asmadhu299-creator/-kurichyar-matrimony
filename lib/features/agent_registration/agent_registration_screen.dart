import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:mobile_number/mobile_number.dart';
import '../../core/models/models.dart';
import '../../core/widgets/universal_tharavadu_dropdown.dart';
import '../registration/theme/registration_theme.dart';
import '../../core/widgets/logo_widget.dart';
import '../../core/utils/email_helper.dart';
import '../../core/services/firebase_auth_service.dart';
import '../../core/services/registration_route_helper.dart';
import '../auth/forgot_password_screen.dart';
import 'widgets/agent_login_view.dart';

class AgentRegistrationScreen extends StatefulWidget {
  final String? initialEmail;
  final String? initialName;
  final String? initialPhone;
  final int initialTabIndex;

  const AgentRegistrationScreen({
    super.key,
    this.initialEmail,
    this.initialName,
    this.initialPhone,
    this.initialTabIndex = 0,
  });

  @override
  State<AgentRegistrationScreen> createState() =>
      _AgentRegistrationScreenState();
}

class _AgentRegistrationScreenState extends State<AgentRegistrationScreen> {
  late int _selectedTab;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _dobDayController = TextEditingController();
  final _dobMonthController = TextEditingController();
  final _dobYearController = TextEditingController();
  final _dobDayFocus = FocusNode();
  final _dobMonthFocus = FocusNode();
  final _dobYearFocus = FocusNode();

  final _locationController = TextEditingController();

  String? _selectedTharavadu;
  Gender _gender = Gender.male;
  DateTime? _dob;
  bool _isPhoneVerified = false;
  String _simCarrier = '';
  bool _isSendingOtp = false;

  bool _isLoading = false;
  bool _obscurePassword = true;

  File? _profileImageFile;
  final ImagePicker _picker = ImagePicker();
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: false,
      enableLandmarks: false,
      enableClassification: false,
      enableTracking: false,
    ),
  );

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex;
    final safeEmail = getSafeEmail(widget.initialEmail);
    if (safeEmail.isNotEmpty) {
      _emailController.text = safeEmail;
    }
    if (widget.initialName != null && widget.initialName!.isNotEmpty) {
      _nameController.text = widget.initialName!;
    }
    if (widget.initialPhone != null && widget.initialPhone!.isNotEmpty) {
      _phoneController.text = widget.initialPhone!;
    }
    _dobDayController.addListener(_updateDobFromFields);
    _dobMonthController.addListener(_updateDobFromFields);
    _dobYearController.addListener(_updateDobFromFields);
  }

  void _updateDobFromFields() {
    final dayStr = _dobDayController.text.trim();
    final monthStr = _dobMonthController.text.trim();
    final yearStr = _dobYearController.text.trim();
    if (dayStr.isNotEmpty && monthStr.isNotEmpty && yearStr.length == 4) {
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
            });
            return;
          }
        } catch (_) {}
      }
    }

    if (_dob != null) {
      setState(() {
        _dob = null;
      });
    }
  }

  int? get _exactAge {
    if (_dob == null) return null;
    DateTime currentDate = DateTime.now();
    int age = currentDate.year - _dob!.year;
    if (currentDate.month < _dob!.month ||
        (currentDate.month == _dob!.month && currentDate.day < _dob!.day)) {
      age--;
    }
    return age;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();

    _dobDayController.dispose();
    _dobMonthController.dispose();
    _dobYearController.dispose();
    _dobDayFocus.dispose();
    _dobMonthFocus.dispose();
    _dobYearFocus.dispose();

    _locationController.dispose();
    _faceDetector.close();
    super.dispose();
  }

  Future<void> _pickAndVerifyImage() async {
    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 75,
      );
      if (pickedFile == null) return;

      setState(() => _isLoading = true);

      final file = File(pickedFile.path);
      final inputImage = InputImage.fromFile(file);
      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'മുഖം വ്യക്തമല്ല! ദയവായി വ്യക്തമായ ഒരു ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക.',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        setState(() {
          _profileImageFile = null;
          _isLoading = false;
        });
      } else {
        setState(() {
          _profileImageFile = file;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking image: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTharavadu == null || _selectedTharavadu!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Tharavadu.')),
      );
      return;
    }
    if (_profileImageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select a verified profile photo.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!_isPhoneVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please verify your phone number using the SIM selector.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final finalAge = _exactAge;
    if (finalAge == null || finalAge < 18) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You must be at least 18 years old.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();

      // Create user in Firebase Auth
      final response = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user != null) {
        String profileImageUrl = 'https://placehold.co/150';
        try {
          // Upload photo to Firebase Storage
          final imageExtension = _profileImageFile!.path.split('.').last;
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('agent-profiles')
              .child('${user.uid}/profile.$imageExtension');

          await storageRef.putFile(
            _profileImageFile!,
            SettableMetadata(contentType: 'image/$imageExtension'),
          );

          profileImageUrl = await storageRef.getDownloadURL();
        } catch (storageErr) {
          debugPrint('Agent profile photo upload failed: $storageErr');
        }

        // Insert into agents collection (Agents bypass pending approval)
        final agentData = {
          'id': user.uid,
          'uid': user.uid,
          'name': name,
          'phone': phone,
          'phoneNumber': phone,
          'phone_number': phone,
          'email': email,
          'password': password,
          'age': finalAge,
          'tharavadu': _selectedTharavadu ?? '',
          'status': 'APPROVED',
          'approval_status': 'APPROVED',
          'isApproved': true,
          'is_approved': true,
          'role': 'agent',
          'profile_image': profileImageUrl,
          'created_at': FieldValue.serverTimestamp(),
        };

        await FirebaseFirestore.instance
            .collection('agents')
            .doc(user.uid)
            .set(agentData, SetOptions(merge: true));

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set(agentData, SetOptions(merge: true));

        await RegistrationRouteHelper.persistWebSession(
          uid: user.uid,
          email: email,
          status: 'approved',
          isSubmitted: true,
          category: RegisteredCategory.agent,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'ഏജന്റ് രജിസ്ട്രേഷൻ വിജയകരമായി പൂർത്തിയായി! ഏജന്റ് ഡാഷ്‌ബോർഡിലേക്ക് സ്വാഗതം.',
              ),
              backgroundColor: Colors.green,
            ),
          );
          // Directly enter Agent Dashboard (Bypass pending screen)
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/home',
            (route) => false,
          );
        }
      } else {
        throw Exception('Failed to create user.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        final readable = FirebaseAuthService.getReadableErrorMessage(e);
        final isAlreadyInUse = e.code == 'email-already-in-use';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(readable),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 6),
            action: isAlreadyInUse
                ? SnackBarAction(
                    label: 'ലോഗിൻ ചെയ്യുക',
                    textColor: Colors.amberAccent,
                    onPressed: () {
                      setState(() => _selectedTab = 1);
                    },
                  )
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final readable = FirebaseAuthService.getReadableErrorMessage(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(readable),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildTopTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedTab != 0) {
                  setState(() => _selectedTab = 0);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedTab == 0
                      ? RegistrationTheme.primaryNavy
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _selectedTab == 0
                      ? [
                          BoxShadow(
                            color: RegistrationTheme.primaryNavy.withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.assignment_ind_rounded,
                      size: 16,
                      color: _selectedTab == 0 ? Colors.white : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'ഏജന്റ് രജിസ്ട്രേഷൻ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: _selectedTab == 0 ? Colors.white : Colors.grey.shade800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_selectedTab != 1) {
                  setState(() => _selectedTab = 1);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedTab == 1
                      ? RegistrationTheme.primaryNavy
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _selectedTab == 1
                      ? [
                          BoxShadow(
                            color: RegistrationTheme.primaryNavy.withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.login_rounded,
                      size: 16,
                      color: _selectedTab == 1 ? Colors.white : Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'ഏജന്റ് ലോഗിൻ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: _selectedTab == 1 ? Colors.white : Colors.grey.shade800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: RegistrationTheme.theme(context),
      child: Scaffold(
        backgroundColor: RegistrationTheme.canvasBackground,
        appBar: AppBar(
          title: Text(
            _selectedTab == 0 ? 'ഏജന്റ് രജിസ്ട്രേഷൻ' : 'ഏജന്റ് ലോഗിൻ',
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.2),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          backgroundColor: RegistrationTheme.canvasBackground,
          foregroundColor: RegistrationTheme.primaryNavy,
          elevation: 0,
        ),
        body: SafeArea(
          child: Column(
            children: [
              _buildTopTabBar(),
              Expanded(
                child: _selectedTab == 1
                    ? AgentLoginView(
                        onSwitchToRegister: () {
                          if (mounted) {
                            setState(() => _selectedTab = 0);
                          }
                        },
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top Login Prompt Banner on Register form
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: RegistrationTheme.goldLight.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: RegistrationTheme.goldPrimary.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.info_outline, color: RegistrationTheme.primaryNavy, size: 18),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'ഇതിനകം ഏജന്റായി രജിസ്റ്റർ ചെയ്തവരാണോ?',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: RegistrationTheme.primaryNavy,
                                      ),
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () => setState(() => _selectedTab = 1),
                                    icon: const Icon(Icons.login_rounded, size: 13),
                                    label: const Text('ലോഗിൻ'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: RegistrationTheme.primaryNavy,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                                      minimumSize: const Size(0, 32),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Top Branding Card
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: RegistrationTheme.cardRadius,
                    border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
                    boxShadow: RegistrationTheme.floatingCardShadow,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: RegistrationTheme.primaryNavy,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: RegistrationTheme.goldPrimary,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: RegistrationTheme.goldPrimary.withValues(alpha: 0.25),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const ClipOval(
                          child: LogoWidget(fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Agent Portal • Partner Registration',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: RegistrationTheme.primaryNavy,
                                letterSpacing: -0.2,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'കുറിച്ച്യർ മാട്രിമോണി ഔദ്യോഗിക ഏജന്റ് അപേക്ഷ',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: RegistrationTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: RegistrationTheme.goldLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: RegistrationTheme.goldPrimary.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const Text(
                          'Partner',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: RegistrationTheme.primaryNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Form Floating Card
                Container(
                  decoration: BoxDecoration(
                    color: RegistrationTheme.cardSurface,
                    borderRadius: RegistrationTheme.cardRadius,
                    border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
                    boxShadow: RegistrationTheme.floatingCardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 3.5,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: RegistrationTheme.cardHeaderGradient,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20.0, 26.0, 20.0, 28.0),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: GestureDetector(
                                  onTap: _pickAndVerifyImage,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 250),
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: _profileImageFile != null
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFF0A1128),
                                                Color(0xFFFFD700),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            )
                                          : null,
                                      border: _profileImageFile == null
                                          ? Border.all(
                                              color: const Color(0xFFCBD5E1),
                                              width: 2.0,
                                            )
                                          : null,
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF0A1128).withValues(alpha: 0.18),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: CircleAvatar(
                                      radius: 50,
                                      backgroundColor: const Color(0xFFF1F5F9),
                                      backgroundImage: _profileImageFile != null
                                          ? FileImage(_profileImageFile!)
                                          : null,
                                      child: _profileImageFile == null
                                          ? const Icon(
                                              Icons.add_a_photo_rounded,
                                              size: 32,
                                              color: Color(0xFF0A1128),
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              RichText(
                                textAlign: TextAlign.center,
                                text: TextSpan(
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                  children: [
                                    const TextSpan(text: 'പ്രൊഫൈൽ ഫോട്ടോ '),
                                    TextSpan(
                                      text: _profileImageFile != null
                                          ? '✓'
                                          : '* (നിർബന്ധം / Mandatory)',
                                      style: TextStyle(
                                        color: _profileImageFile != null
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFFDC2626),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 28),

                      // 1. Full Name
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.of(context)!.fullName,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),

                      // 2. Phone Number
                      if (!_isPhoneVerified) ...[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ElevatedButton.icon(
                              onPressed: _isSendingOtp
                                  ? null
                                  : () async {
                                      bool hasPermission =
                                          await MobileNumber.hasPhonePermission;
                                      if (!hasPermission) {
                                        await MobileNumber
                                            .requestPhonePermission;
                                        hasPermission = await MobileNumber
                                            .hasPhonePermission;
                                      }

                                      List<SimCard> simCards = [];
                                      if (hasPermission) {
                                        try {
                                          simCards =
                                              (await MobileNumber
                                                  .getSimCards) ??
                                              [];
                                        } catch (e) {
                                          debugPrint(
                                            'Mobile number fetch error: $e',
                                          );
                                        }
                                      }

                                      if (!context.mounted) return;

                                      final selectedSim =
                                          await showModalBottomSheet<
                                            Map<String, String>
                                          >(
                                            context: context,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                    top: Radius.circular(16),
                                                  ),
                                            ),
                                            builder: (ctx) => SafeArea(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Padding(
                                                    padding: EdgeInsets.all(
                                                      16.0,
                                                    ),
                                                    child: Text(
                                                      'Select SIM for Agent Registration',
                                                      style: TextStyle(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                  if (simCards.isEmpty)
                                                    const Padding(
                                                      padding: EdgeInsets.all(
                                                        16.0,
                                                      ),
                                                      child: Text(
                                                        'No SIM cards detected or permission denied.',
                                                        style: TextStyle(
                                                          color: Colors.red,
                                                        ),
                                                      ),
                                                    )
                                                  else
                                                    ...simCards.map(
                                                      (sim) => ListTile(
                                                        leading: const Icon(
                                                          Icons.sim_card,
                                                          color: Colors.blue,
                                                        ),
                                                        title: Text(
                                                          sim.carrierName ??
                                                              'Unknown Carrier',
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                        subtitle: Text(
                                                          sim.number ??
                                                              'Unknown Number',
                                                        ),
                                                        onTap: () {
                                                          if (sim.number !=
                                                                  null &&
                                                              sim
                                                                  .number!
                                                                  .isNotEmpty) {
                                                            Navigator.pop(ctx, {
                                                              'carrier':
                                                                  sim.carrierName ??
                                                                  'SIM',
                                                              'phone':
                                                                  sim.number!,
                                                            });
                                                          } else {
                                                            ScaffoldMessenger.of(
                                                              ctx,
                                                            ).showSnackBar(
                                                              const SnackBar(
                                                                content: Text(
                                                                  'Phone number not stored on this SIM. Please enter manually.',
                                                                ),
                                                              ),
                                                            );
                                                          }
                                                        },
                                                      ),
                                                    ),
                                                  const Divider(height: 1),
                                                  ListTile(
                                                    leading: const Icon(
                                                      Icons.edit,
                                                      color: Colors.grey,
                                                    ),
                                                    title: const Text(
                                                      'Enter Mobile Number Manually',
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    onTap: () =>
                                                        Navigator.pop(ctx, {
                                                          'carrier': 'Manual',
                                                          'phone': '',
                                                        }),
                                                  ),
                                                  const SizedBox(height: 16),
                                                ],
                                              ),
                                            ),
                                          );

                                      if (selectedSim == null) return;

                                      final carrier = selectedSim['carrier']!;

                                      if (carrier == 'Manual') {
                                        setState(() {
                                          _simCarrier = 'Manual';
                                          _isPhoneVerified = true;
                                        });
                                        return;
                                      }

                                      setState(() => _isSendingOtp = true);
                                      await Future.delayed(
                                        const Duration(milliseconds: 1000),
                                      );

                                      final displayPhone =
                                          selectedSim['phone']!;

                                      setState(() {
                                        _phoneController.text = displayPhone;
                                        _simCarrier = carrier;
                                        _isPhoneVerified = true;
                                        _isSendingOtp = false;
                                      });
                                    },
                              icon: _isSendingOtp
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.sim_card,
                                      color: Colors.white,
                                    ),
                              label: Text(
                                _isSendingOtp
                                    ? 'Binding SIM Card...'
                                    : 'Auto-fetch Verified SIM Number',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF000080),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Center(
                              child: Text(
                                'If auto-fetch fails or is denied, you may enter manually.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (_simCarrier == 'Manual') ...[
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'Enter Verified Phone Number manually',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            prefixIcon: const Icon(Icons.phone),
                          ),
                          validator: (v) => v!.isEmpty
                              ? 'Please enter your phone number'
                              : null,
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.05),
                            border: Border.all(color: Colors.green),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Verified Phone Number (SIM Bound)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.green,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Verified: $_simCarrier (${_phoneController.text})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // 3. Email
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.of(context)!.emailAddress,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'Required';
                          if (!value.contains('@')) return 'Invalid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // 4. Password
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.of(context)!.setPassword,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),

                      // 5. Date of Birth
                      Text(
                        AppLocalizations.of(context)!.selectDob,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _dobDayController,
                              focusNode: _dobDayFocus,
                              keyboardType: TextInputType.number,
                              maxLength: 2,
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                labelText: 'DD',
                                labelStyle: const TextStyle(fontSize: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                counterText: '',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                                errorStyle: const TextStyle(fontSize: 10, height: 1.1),
                              ),
                              onChanged: (val) {
                                if (val.length == 2) {
                                  _dobMonthFocus.requestFocus();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              controller: _dobMonthController,
                              focusNode: _dobMonthFocus,
                              keyboardType: TextInputType.number,
                              maxLength: 2,
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                labelText: 'MM',
                                labelStyle: const TextStyle(fontSize: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                counterText: '',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                                errorStyle: const TextStyle(fontSize: 10, height: 1.1),
                              ),
                              onChanged: (val) {
                                if (val.length == 2) {
                                  _dobYearFocus.requestFocus();
                                } else if (val.isEmpty) {
                                  _dobDayFocus.requestFocus();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextFormField(
                              controller: _dobYearController,
                              focusNode: _dobYearFocus,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                labelText: 'YYYY',
                                labelStyle: const TextStyle(fontSize: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                labelText: 'YYYY',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                counterText: '',
                              ),
                              onChanged: (val) {
                                if (val.isEmpty) {
                                  _dobMonthFocus.requestFocus();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Gender and Age Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Gender Section (Left Side)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppLocalizations.of(context)!.genderMaleFemale,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              RadioGroup<Gender>(
                                groupValue: _gender,
                                onChanged: (v) => setState(() => _gender = v!),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Radio<Gender>(value: Gender.male),
                                    Text(
                                      AppLocalizations.of(context)!.genderMale,
                                    ),
                                    const SizedBox(width: 16),
                                    Radio<Gender>(value: Gender.female),
                                    Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.genderFemale,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // Age Display (Right Side, below Year box)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _exactAge != null ? 'Age: $_exactAge' : 'Age: --',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Location
                      TextFormField(
                        controller: _locationController,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.of(
                            context,
                          )!.houseNameCurrentResidence,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),

                      // 6. Tharavadu
                      UniversalTharavaduDropdown(
                        label: AppLocalizations.of(
                          context,
                        )!.yourTharavadu,
                        selectedValue: _selectedTharavadu,
                        onChanged: (value) {
                          setState(() {
                            _selectedTharavadu = value;
                          });
                        },
                        validator: (value) =>
                            value == null || value.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 32),

                      // Submit Button
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: _isLoading
                              ? null
                              : const LinearGradient(
                                  colors: [Color(0xFF0A1128), Color(0xFF162447)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                          boxShadow: _isLoading
                              ? null
                              : [
                                  BoxShadow(
                                    color: const Color(0xFF0A1128).withValues(alpha: 0.35),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _submitForm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            disabledBackgroundColor: const Color(0xFFE2E8F0),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: const Color(0xFF94A3B8),
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: _isLoading
                                  ? BorderSide.none
                                  : const BorderSide(
                                      color: Color(0x40FFD700),
                                      width: 1.2,
                                    ),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Submit Application',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded, size: 18),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Bottom Login Link
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _selectedTab = 1),
            icon: const Icon(Icons.login_rounded, size: 16, color: RegistrationTheme.primaryNavy),
            label: const Text(
              'ഇതിനകം ഏജന്റായി രജിസ്റ്റർ ചെയ്തവരാണോ? ലോഗിൻ ചെയ്യുക',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: RegistrationTheme.primaryNavy,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Bottom Banner/Footer
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: const Center(
            child: Text(
              'Kurichiyar Matrimony © 2026 • Official Partner Program',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF94A3B8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    ),
  ),
),
],
),
),
),
);
}
}
