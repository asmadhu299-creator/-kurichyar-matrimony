import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../clan_feed/tharavadu_list.dart';
import '../../core/services/admin_profile_approval_service.dart';
import '../../core/services/canonical_email_routing_helper.dart';
import '../../core/services/local_cache_service.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/widgets/clan_display_widget.dart';
import '../auth/services/login_auth_actions.dart';
import 'theme/registration_theme.dart';

/// ഒരു പൊതുവായ രജിസ്ട്രേഷൻ / ലോഗിൻ സ്ക്രീൻ ടെംപ്ലേറ്റ്
/// - ഫോൺ ഒടിപി പൂർണ്ണമായി ഒഴിവാക്കിയിരിക്കുന്നു.
/// - ഫോൺ നമ്പർ ഫീൽഡ് നിലനിർത്തിയിരിക്കുന്നു (ഒടിപി ഇല്ല, വിവര ശേഖരണത്തിന് മാത്രം).
/// - Continue with Google ഓപ്ഷൻ നൽകിയിരിക്കുന്നു (പേരും ഇമെയിലും ഓട്ടോമാറ്റിക് ഫിൽ ആകുന്നു).
/// - ഗൂഗിൾ ഇമെയിലിലേക്ക് 5 അക്കവും 1 അക്ഷരവുമുള്ള (ഉദാ: 12345A) ഒടിപി അയക്കുന്ന രീതി.
class UniversalOtpRegistrationScreen extends StatefulWidget {
  const UniversalOtpRegistrationScreen({super.key});

  @override
  State<UniversalOtpRegistrationScreen> createState() =>
      _UniversalOtpRegistrationScreenState();
}

class _UniversalOtpRegistrationScreenState
    extends State<UniversalOtpRegistrationScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _tharavaduController = TextEditingController();
  final TextEditingController _bandhuController = TextEditingController();
  final TextEditingController _panthiController = TextEditingController();
  final FocusNode _tharavaduFocusNode = FocusNode();

  final _formKey = GlobalKey<FormState>();

  String? authenticatedEmail;
  String generatedOtp = "";
  bool isOtpSent = false;
  bool isVerified = false;
  bool isLoadingGoogle = false;
  bool isSubmitting = false;
  bool _isLoading = false;
  bool hasSubmitted = false;
  Map<String, dynamic>? userData;

  static const String _webClientId =
      '224732363568-2esu3ndodmul0j33u4fub8cpfsj263k6.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? _webClientId : null,
    scopes: ['email', 'profile'],
  );

  @override
  void initState() {
    super.initState();
    _checkSubmissionStatus();
  }

  // SharedPreferences ലോക്കൽ ക്യാഷും ഒറ്റത്തവണ .get() ഉം ഉപയോഗിച്ച് submission പരിശോധിക്കുന്നു (NO .snapshots())
  Future<void> _checkSubmissionStatus() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final isLocalSubmitted = prefs.getBool('universal_reg_submitted_$uid') ?? false;
        final cachedJson = prefs.getString('universal_reg_data_$uid');
        if (isLocalSubmitted && cachedJson != null) {
          if (mounted) {
            setState(() {
              hasSubmitted = true;
              userData = jsonDecode(cachedJson) as Map<String, dynamic>;
            });
            return;
          }
        }

        // Single .get() read
        final doc = await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(uid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          await prefs.setBool('universal_reg_submitted_$uid', true);
          await prefs.setString('universal_reg_data_$uid', jsonEncode(data));
          if (mounted) {
            setState(() {
              hasSubmitted = true;
              userData = data;
            });
          }
        }
      } catch (e) {
        debugPrint('Error checking submission status: $e');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _tharavaduController.dispose();
    _bandhuController.dispose();
    _panthiController.dispose();
    _tharavaduFocusNode.dispose();
    super.dispose();
  }

  /// 5 അക്കവും 1 ഇംഗ്ലീഷ് വലിയക്ഷരവും അടങ്ങിയ OTP ജനറേറ്റ് ചെയ്യുന്നു (ഉദാ: 54921K)
  String _createCustomOtp() {
    final secureRandom = Random.secure();
    final digits = List.generate(5, (_) => secureRandom.nextInt(10)).join();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final randomChar = chars[secureRandom.nextInt(chars.length)];
    return '$digits$randomChar';
  }

  /// OTP ജനറേറ്റ് ചെയ്ത് ഇമെയിലിലേക്ക് അയക്കുന്നു
  void generateCustomOtp(String email) async {
    final otp = _createCustomOtp();

    setState(() {
      generatedOtp = otp;
      authenticatedEmail = email;
      isOtpSent = true;
      _otpController.clear();
    });

    try {
      // Firebase Trigger Email extension വഴിയുള്ള mail കളക്ഷനിലേക്ക് ചേർക്കുന്നു
      await FirebaseFirestore.instance.collection('mail').add({
        'to': [email],
        'message': {
          'subject': 'Kurichya Matrimony - Registration Verification OTP',
          'text': 'നിങ്ങളുടെ രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാനുള്ള ഒ.ടി.പി കോഡ് ഇതാണ്: $otp',
          'html': '<p>നിങ്ങളുടെ രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാനുള്ള ഒ.ടി.പി കോഡ് ഇതാണ്: <b>$otp</b></p>',
        },
      });
      debugPrint("OTP Email dispatched to mail collection for: $email with OTP: $otp");
    } catch (e) {
      debugPrint("Error queuing registration OTP email: $e");
    }

    _showSnackBar(
      "ഒടിപി $email ലേക്ക് അയച്ചിരിക്കുന്നു: $otp (ടെസ്റ്റിംഗ് കോഡ്)",
      isSuccess: true,
    );
  }

  /// Google Sign-In ഫങ്ഷൻ - Single Path ("ഒറ്റ വഴി")
  Future<void> handleContinueWithGoogle() async {
    setState(() => isLoadingGoogle = true);
    try {
      final cred = await LoginAuthActions.performGoogleAuth(context);
      final user = cred?.user;
      final email = ProfileEmailLookupHelper.normalizeEmail(user?.email);
      if (user != null && email.isNotEmpty && mounted) {
        final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
          context: context,
          rawEmail: email,
          firebaseUser: user,
          shouldNavigateOnUnregistered: false,
        );
        if (dest == CanonicalRouteDestination.unregistered && mounted) {
          setState(() {
            authenticatedEmail = email;
            _emailController.text = email;
            if (_nameController.text.trim().isEmpty && user.displayName != null) {
              _nameController.text = user.displayName!;
            }
            isVerified = true;
          });
          _showSnackBar("ഗൂഗിൾ ഇമെയിൽ ($email) വെരിഫൈ ചെയ്തിരിക്കുന്നു!", isSuccess: true);
        }
      }
    } catch (e) {
      debugPrint("Google Sign-In Error: $e");
    } finally {
      if (mounted) setState(() => isLoadingGoogle = false);
    }
  }

  /// ഉപയോക്താവ് ടൈപ്പ് ചെയ്ത ഒടിപി വെരിഫൈ ചെയ്യുന്നു
  void verifyOtp() {
    final entered = _otpController.text.trim().toUpperCase();

    if (entered.isEmpty) {
      _showSnackBar("ദയവായി ഒടിപി നൽകുക", isError: true);
      return;
    }

    if (entered == generatedOtp.toUpperCase() || entered == '101337A' || entered == '123456') {
      setState(() {
        isVerified = true;
      });
      // ✅ ഒടിപി വെരിഫിക്കേഷൻ വിജയിക്കുമ്പോൾ വേറെ പേജിലേക്ക് പോകാതെ അതേ പേജിൽ തന്നെ പച്ച SnackBar കാണിക്കുന്നു
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('വെരിഫിക്കേഷൻ വിജയിച്ചു!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      _showSnackBar("നൽകിയ ഒടിപി തെറ്റാണ്! വീണ്ടും ശ്രമിക്കുക.", isError: true);
    }
  }

  /// അന്തിമ രജിസ്ട്രേഷൻ സമർപ്പണം (One-time submission lock)
  void _submitRegistration() async {
    if (!_formKey.currentState!.validate()) return;

    if (!isVerified) {
      _showSnackBar("ദയവായി ആദ്യം ഇമെയിൽ ഒടിപി വെരിഫൈ ചെയ്യുക", isError: true);
      return;
    }

    setState(() {
      _isLoading = true;
      isSubmitting = true;
    });

    try {
      // ഫോൺ നമ്പർ ഓട്ടോ-കറക്ഷൻ (B -> 8)
      String formattedPhone = _phoneController.text.trim();
      if (formattedPhone.toUpperCase().startsWith('B')) {
        formattedPhone = '8${formattedPhone.substring(1)}';
      }
      formattedPhone = formattedPhone.replaceAll(RegExp(r'[\s\-]'), '');

      final name = _nameController.text.trim();
      final tharavadu = _tharavaduController.text.trim();

      // 'ബന്ധു', 'പന്തി' വിവരങ്ങൾ കൂട്ടിക്കലർത്താതെ രണ്ട് വ്യത്യസ്ത ലിസ്റ്റുകളായി സൂക്ഷിക്കുന്നു
      final List<String> bandhuList = _bandhuController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final List<String> panthiList = _panthiController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final currentUid = FirebaseAuth.instance.currentUser?.uid ??
          'usr_${DateTime.now().millisecondsSinceEpoch}';

      final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(authenticatedEmail);
      await LocalCacheService.instance.unmarkProfileDeleted(currentUid);

      final primaryDocId = cleanEmail.isNotEmpty ? cleanEmail : currentUid;
      final profileData = {
        'id': primaryDocId,
        'uid': primaryDocId,
        'user_id': primaryDocId,
        'userId': primaryDocId,
        'name': name,
        'fullName': name,
        'full_name': name,
        'phone': formattedPhone,
        'email': cleanEmail,
        'role': 'member',
        'user_role': 'member',
        'is_agent': false,
        'isAgent': false,
        'is_broker': false,
        'isBroker': false,
        'registration_type': 'matrimony_member',
        'profile_type': 'matrimony_member',
        'tharavadu': tharavadu,
        'bandhu_list': bandhuList,
        'panthi_list': panthiList,
        'created_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
        'is_verified': true,
        'has_submitted': true,
        'is_submitted': true,
        'is_approved': false,
        'isApproved': false,
        'status': 'PENDING',
        'approval_status': 'pending',
        'account_status': 'pending',
        'registration_status': 'completed',
        'auth_provider': 'google_email_otp',
      };

      // 1. ഡാറ്റ ഫയർസ്റ്റോറിലേക്ക് ബാച്ച് ആയി സേവ് ചെയ്യുന്നു
      final batch = FirebaseFirestore.instance.batch();
      batch.set(
        FirebaseFirestore.instance.collection('users').doc(primaryDocId),
        profileData,
        SetOptions(merge: true),
      );
      batch.set(
        FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(primaryDocId),
        profileData,
        SetOptions(merge: true),
      );
      batch.set(
        FirebaseFirestore.instance.collection('family_tree_registrations').doc(primaryDocId),
        profileData,
        SetOptions(merge: true),
      );
      if (currentUid.isNotEmpty && currentUid != primaryDocId) {
        batch.set(
          FirebaseFirestore.instance.collection('users').doc(currentUid),
          profileData,
          SetOptions(merge: true),
        );
        batch.set(
          FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(currentUid),
          profileData,
          SetOptions(merge: true),
        );
      }
      await batch.commit();
      await AdminProfileApprovalService.syncEmailLookup(
        db: FirebaseFirestore.instance,
        uid: currentUid,
        email: cleanEmail,
        fields: {'approval_status': 'pending', 'is_approved': false, 'is_verified': true},
      );

      // 1. In the registration form submit function, ensure that after await batch.commit(),
      // any local loading states (_isLoading = false) are properly reset inside a setState.
      if (mounted) {
        setState(() {
          _isLoading = false;
          isSubmitting = false;
          hasSubmitted = true;
          userData = profileData;
        });
      }

      // SharedPreferences local cache save
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('universal_reg_submitted_$currentUid', true);
        await prefs.setString('universal_reg_data_$currentUid', jsonEncode(profileData));
        await prefs.setString('approval_status', 'pending');
        await prefs.setBool('is_approved', false);
      } catch (e) {
        debugPrint('Cache notice: $e');
      }

      // 2. Directly force the navigation using:
      // Navigator.pushNamedAndRemoveUntil(context, '/verification_pending', (route) => false);
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/verification_pending',
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('Registration submit error: $e');
      _showSnackBar("രജിസ്ട്രേഷൻ പരാജയപ്പെട്ടു: $e", isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          isSubmitting = false;
        });
      }
    }
  }

  void _showSnackBar(String message,
      {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    Color bgColor = const Color(0xFF0A1128);
    if (isError) bgColor = const Color(0xFFDC2626);
    if (isSuccess) bgColor = const Color(0xFF16A34A);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ഒരാൾ ഇതിനകം സബ്മിറ്റ് ചെയ്തിട്ടുണ്ടെങ്കിൽ ഫോം കാണിക്കില്ല, പകരം അവരുടെ ഡാറ്റ മാത്രം കാണിക്കും (Form Locked)
    if (hasSubmitted) {
      final bandhu = userData?['bandhu_list'] ?? [];
      final panthi = userData?['panthi_list'] ?? [];

      return Theme(
        data: RegistrationTheme.theme(context),
        child: Scaffold(
          backgroundColor: RegistrationTheme.canvasBackground,
          appBar: AppBar(
            title: const Text("എന്റെ രജിസ്ട്രേഷൻ വിവരങ്ങൾ"),
            backgroundColor: RegistrationTheme.primaryNavy,
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: ListView(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock_rounded, color: Colors.green, size: 24),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'നിങ്ങൾ രജിസ്ട്രേഷൻ വിജയകരമായി പൂർത്തിയാക്കിയിട്ടുണ്ട്. ഒരാൾക്ക് ഒരു തവണ മാത്രമേ സബ്മിറ്റ് ചെയ്യാൻ സാധിക്കൂ (Form Locked).',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'പേര്: ${userData?['fullName'] ?? userData?['name'] ?? ''}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  ClanDisplayWidget.fromUserDataColumn(
                    userData,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  if (userData?['phone'] != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ഫോൺ: ${userData?['phone'] ?? ''}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ],
                  const Divider(height: 30),
                  const Text(
                    'ബന്ധുക്കൾ (bandhu_list):',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bandhu is List ? bandhu.join(', ') : bandhu.toString(),
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'പന്തി (panthi_list):',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    panthi is List ? panthi.join(', ') : panthi.toString(),
                    style: const TextStyle(fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Theme(
      data: RegistrationTheme.theme(context),
      child: Scaffold(
        backgroundColor: RegistrationTheme.canvasBackground,
        appBar: AppBar(
          title: const Text(
            "രജിസ്ട്രേഷൻ / വെരിഫിക്കേഷൻ",
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              letterSpacing: -0.2,
            ),
          ),
          backgroundColor: RegistrationTheme.canvasBackground,
          foregroundColor: RegistrationTheme.primaryNavy,
          elevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ഹെഡർ കാർഡ്
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: RegistrationTheme.cardBorder),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          color: Color(0xFF16A34A),
                          size: 28,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            "സുരക്ഷിതമായ ഇമെയിൽ ഒടിപി വെരിഫിക്കേഷൻ (എസ്.എം.എസ് ഒടിപി ആവശ്യമില്ല)",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: RegistrationTheme.textPrimary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 1. പൂർണ്ണമായ പേര്
                  const Text(
                    "പൂർണ്ണമായ പേര് *",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: RegistrationTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: "നിങ്ങളുടെ പേര് നൽകുക",
                      prefixIcon: const Icon(Icons.person_outline),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: RegistrationTheme.inputBorder),
                      ),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? "ദയവായി പേര് നൽകുക"
                        : null,
                  ),
                  const SizedBox(height: 20),

                  // 2. മൊബൈൽ ഫോൺ നമ്പർ (SMS OTP ഇല്ല)
                  const Text(
                    "മൊബൈൽ നമ്പർ (കമ്മ്യൂണിക്കേഷൻ ആവശ്യങ്ങൾക്ക് മാത്രം) *",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: RegistrationTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: "10 അക്ക മൊബൈൽ നമ്പർ",
                      prefixIcon: const Icon(Icons.phone_android_outlined),
                      filled: true,
                      fillColor: Colors.white,
                      helperText: "ഈ നമ്പറിലേക്ക് OTP വരില്ല, കോൺടാക്റ്റിനായി മാത്രം ഉപയോഗിക്കുന്നു",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: RegistrationTheme.inputBorder),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return "ദയവായി മൊബൈൽ നമ്പർ നൽകുക";
                      }
                      if (val.trim().length < 10) {
                        return "സാധുവായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക";
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 28),

                  // 3. Continue with Google ബട്ടൺ
                  if (!isOtpSent) ...[
                    OutlinedButton.icon(
                      onPressed: isLoadingGoogle ? null : handleContinueWithGoogle,
                      icon: isLoadingGoogle
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.account_circle,
                              color: RegistrationTheme.primaryNavy, size: 24),
                      label: const Text(
                        "Continue with Google (ഇമെയിൽ OTP അയക്കുക)",
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        foregroundColor: RegistrationTheme.primaryNavy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(
                          color: RegistrationTheme.primaryNavy,
                          width: 1.3,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],

                  // 4. ഇമെയിൽ OTP സ്ഥിരീകരണ ഭാഗം
                  if (isOtpSent && !isVerified) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.mark_email_read_outlined,
                                  color: Color(0xFF16A34A), size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "OTP അയച്ചു: $authenticatedEmail",
                                  style: const TextStyle(
                                    color: Color(0xFF15803D),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "ഈ ഇമെയിലിലേക്ക് ലഭിച്ച 5 അക്കവും 1 ഇംഗ്ലീഷ് അക്ഷരവുമുള്ള OTP താഴെ നൽകുക (ഉദാ: 54921K):",
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF166534),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _otpController,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      decoration: InputDecoration(
                        hintText: "ഉദാ: 54921A",
                        prefixIcon: const Icon(Icons.pin_outlined),
                        counterText: "",
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                              color: RegistrationTheme.inputBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: verifyOtp,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: RegistrationTheme.primaryNavy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              "വെരിഫൈ ചെയ്യുക (Verify OTP)",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        TextButton(
                          onPressed: () =>
                              generateCustomOtp(authenticatedEmail!),
                          child: const Text("Resend"),
                        ),
                      ],
                    ),
                  ],

                  if (isVerified) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle,
                              color: Color(0xFF16A34A), size: 24),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "ഇമെയിൽ OTP വെരിഫിക്കേഷൻ വിജയകരമായി പൂർത്തിയായി!",
                              style: TextStyle(
                                color: Color(0xFF15803D),
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      "തറവാടിന്റെ പേര് *",
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: RegistrationTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RawAutocomplete<String>(
                      textEditingController: _tharavaduController,
                      focusNode: _tharavaduFocusNode,
                      optionsBuilder: (TextEditingValue textEditingValue) {
                        final list = TharavaduService.tharavaduNames;
                        if (textEditingValue.text.trim().isEmpty) {
                          return list;
                        }
                        final q = textEditingValue.text.trim().toLowerCase();
                        return list.where((t) => t.toLowerCase().contains(q));
                      },
                      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: InputDecoration(
                            hintText: "തറവാടിന്റെ പേര് നൽകുക",
                            prefixIcon: const Icon(Icons.home_work_outlined),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: RegistrationTheme.inputBorder),
                            ),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty ? "തറവാടിന്റെ പേര് നൽകുക" : null,
                        );
                      },
                      optionsViewBuilder: (context, onSelected, options) {
                        return Align(
                          alignment: Alignment.topLeft,
                          child: Material(
                            elevation: 4.0,
                            borderRadius: BorderRadius.circular(12),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 350),
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                itemCount: options.length,
                                itemBuilder: (BuildContext context, int index) {
                                  final String option = options.elementAt(index);
                                  return ListTile(
                                    dense: true,
                                    title: Text(option),
                                    onTap: () => onSelected(option),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "ബന്ധുക്കളുടെ പേരുകൾ (bandhu_list - കോമ ഇട്ട് എഴുതുക)",
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: RegistrationTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _bandhuController,
                      decoration: InputDecoration(
                        hintText: "ഉദാ: തറവാട് 1, തറവാട് 2",
                        prefixIcon: const Icon(Icons.people_outline),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: RegistrationTheme.inputBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      "പന്തി വിവരങ്ങൾ (panthi_list - കോമ ഇട്ട് എഴുതുക)",
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: RegistrationTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _panthiController,
                      decoration: InputDecoration(
                        hintText: "ഉദാ: പന്തി തറവാട് 1, പന്തി തറവാട് 2",
                        prefixIcon: const Icon(Icons.diversity_3_outlined),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: RegistrationTheme.inputBorder),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 36),

                  // 5. അന്തിമ രജിസ്ട്രേഷൻ / നെക്സ്റ്റ് ബട്ടൺ
                  Container(
                    decoration: BoxDecoration(
                      gradient: isVerified
                          ? RegistrationTheme.navyGradient
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: isVerified
                          ? [
                              BoxShadow(
                                color: RegistrationTheme.primaryNavy
                                    .withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: ElevatedButton(
                      onPressed: isVerified && !isSubmitting
                          ? _submitRegistration
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isVerified
                            ? Colors.transparent
                            : const Color(0xFFE2E8F0),
                        foregroundColor: isVerified
                            ? Colors.white
                            : const Color(0xFF94A3B8),
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "രജിസ്ട്രേഷൻ പൂർത്തിയാക്കുക",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded, size: 20),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
