import 'package:flutter/material.dart';
import '../services/user_family_tree_service.dart';
import '../user_family_tree_registration_screen.dart';

/// State management mixin for UserFamilyTreeRegistrationScreen.
/// Handles controllers, OTP verification flows, and one-time submission.
mixin UserFamilyTreeStateMixin on State<UserFamilyTreeRegistrationScreen> {
  bool isLoading = true;
  bool hasSubmitted = false;
  Map<String, dynamic>? userData;

  // Phone & OTP verification state
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController otpController = TextEditingController();
  bool isPhoneVerified = false;
  bool isSendingOtp = false;
  bool isVerifyingOtp = false;
  bool isOtpSent = false;
  String? generatedOtp;

  // Form field controllers
  final TextEditingController nameController = TextEditingController();
  final TextEditingController tharavaduController = TextEditingController();
  final TextEditingController bandhuController = TextEditingController();
  final TextEditingController panthiController = TextEditingController();

  @override
  void initState() {
    super.initState();
    checkUserSubmissionStatus();
  }

  @override
  void dispose() {
    phoneController.dispose();
    otpController.dispose();
    nameController.dispose();
    tharavaduController.dispose();
    bandhuController.dispose();
    panthiController.dispose();
    super.dispose();
  }

  /// Checks if user has already submitted registration.
  Future<void> checkUserSubmissionStatus() async {
    try {
      final result =
          await UserFamilyTreeService.instance.checkUserStatus(widget.userId);

      if (!mounted) return;
      setState(() {
        userData = result['userData'] as Map<String, dynamic>?;
        hasSubmitted = result['hasSubmitted'] as bool? ?? false;
        final initialPhone = result['initialPhone'] as String?;
        if (initialPhone != null && initialPhone.isNotEmpty) {
          phoneController.text = initialPhone;
        }
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Error checking user status: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  /// 1. Send OTP to entered phone number
  Future<void> sendOtp() async {
    final phone = phoneController.text.trim();
    if (phone.isEmpty || phone.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('സാധുവായ 10 അക്ക ഫോൺ നമ്പർ നൽകുക')),
      );
      return;
    }

    setState(() {
      isSendingOtp = true;
    });

    try {
      final otp = await UserFamilyTreeService.instance.sendPhoneOtp(phone);
      generatedOtp = otp;

      if (!mounted) return;
      setState(() {
        isOtpSent = true;
        isSendingOtp = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'നിങ്ങളുടെ നമ്പറിലേക്ക് ഒടിപി അയച്ചിട്ടുണ്ട് (SMS / App Alert). OTP: $otp',
          ),
          backgroundColor: Colors.indigo,
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isSendingOtp = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ഒടിപി അയക്കുന്നതിൽ തടസ്സം: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 2. Verify entered OTP
  Future<void> verifyOtp() async {
    final enteredOtp = otpController.text.trim();
    if (enteredOtp.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ലഭിച്ച ഒടിപി നൽകുക')),
      );
      return;
    }

    setState(() {
      isVerifyingOtp = true;
    });

    try {
      final isValid = await UserFamilyTreeService.instance.verifyPhoneOtp(
        rawPhone: phoneController.text,
        enteredOtp: enteredOtp,
        fallbackOtp: generatedOtp,
      );

      if (!mounted) return;
      if (isValid) {
        setState(() {
          isPhoneVerified = true;
          isVerifyingOtp = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'ഫോൺ നമ്പർ വിജയകരമായി വെരിഫൈ ചെയ്തു! ഇനി ബാക്കി വിവരങ്ങൾ പൂരിപ്പിക്കാം.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() {
          isVerifyingOtp = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('തെറ്റായ ഒടിപി. ദയവായി വീണ്ടും ശ്രമിക്കുക.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isVerifyingOtp = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('പരിശോധനയിൽ തടസ്സം: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 3. One-time submission of family registration
  Future<void> submitDataOnce() async {
    if (!isPhoneVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'ഫോം സമർപ്പിക്കുന്നതിന് മുൻപായി ഫോൺ വെരിഫിക്കേഷൻ പൂർത്തിയാക്കുക.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final name = nameController.text.trim();
    final tharavadu = tharavaduController.text.trim();
    final bandhuList = bandhuController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final panthiList = panthiController.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (name.isEmpty || tharavadu.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('പേരും തറവാടും നിർബന്ധമായും നൽകണം')),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final payload = await UserFamilyTreeService.instance.submitMemberData(
        userId: widget.userId,
        name: name,
        tharavadu: tharavadu,
        phone: phoneController.text,
        bandhuList: bandhuList,
        panthiList: panthiList,
      );

      if (mounted) {
        setState(() {
          userData = payload;
          hasSubmitted = true;
          isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'വിവരങ്ങൾ വിജയകരമായി രേഖപ്പെടുത്തി! ഇനി ഈ ഫോം മാറ്റാൻ സാധിക്കില്ല.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('സേവ് ചെയ്യുന്നതിൽ തടസ്സം: $e')),
        );
      }
    }
  }
}

