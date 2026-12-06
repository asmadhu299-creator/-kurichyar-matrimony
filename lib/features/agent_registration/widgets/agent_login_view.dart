import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'package:kurichiyar_matrimony/core/widgets/logo_widget.dart';
import 'package:kurichiyar_matrimony/features/auth/forgot_password_screen.dart';

/// Clean, dedicated Agent Login View for existing Kurichiyar Matrimony agents.
/// Enforces strict check: Unregistered phone/Google sessions are immediately signed out and blocked.
class AgentLoginView extends StatefulWidget {
  final VoidCallback onSwitchToRegister;

  const AgentLoginView({
    super.key,
    required this.onSwitchToRegister,
  });

  @override
  State<AgentLoginView> createState() => _AgentLoginViewState();
}

class _AgentLoginViewState extends State<AgentLoginView> {
  final _formKey = GlobalKey<FormState>();

  // Input Controllers
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  // State flags
  int _loginMethodTab = 0; // 0: Phone, 1: Email
  bool _useOtpForPhone = false; // false: Password, true: OTP
  bool _isLoading = false;
  bool _obscurePassword = true;

  // OTP state
  bool _isSendingOtp = false;
  bool _isOtpSent = false;
  String? _verificationId;

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String _cleanPhone(String raw) {
    String clean = raw.replaceAll(RegExp(r'\D'), '');
    if (clean.startsWith('91') && clean.length == 12) {
      clean = clean.substring(2);
    } else if (clean.startsWith('0') && clean.length == 11) {
      clean = clean.substring(1);
    }
    if (clean.length > 10) {
      clean = clean.substring(clean.length - 10);
    }
    return clean;
  }

  // 1. Send OTP to Phone (Checks if registered agent first)
  Future<void> _handleSendOtp() async {
    final clean = _cleanPhone(_phoneController.text.trim());
    if (clean.length != 10 || !RegExp(r'^[6-9]\d{9}$').hasMatch(clean)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ശരിയായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക (Enter valid 10-digit number)'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSendingOtp = true;
    });

    // Check if phone number is registered as an agent
    try {
      final agentSnap = await FirebaseFirestore.instance
          .collection('agents')
          .where('phone', isEqualTo: clean)
          .limit(1)
          .get();
      if (agentSnap.docs.isEmpty) {
        final userSnap = await FirebaseFirestore.instance
            .collection('users')
            .where('phone', isEqualTo: clean)
            .where('role', isEqualTo: 'agent')
            .limit(1)
            .get();
        if (userSnap.docs.isEmpty) {
          final userPhoneSnap = await FirebaseFirestore.instance
              .collection('users')
              .where('phoneNumber', isEqualTo: '+91$clean')
              .limit(1)
              .get();
          if (userPhoneSnap.docs.isEmpty) {
            setState(() {
              _isSendingOtp = false;
            });
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'ഈ ഫോൺ നമ്പർ ഏജന്റായി രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ!',
                ),
                backgroundColor: Color(0xFFDC2626),
                duration: Duration(seconds: 4),
              ),
            );
            widget.onSwitchToRegister();
            return;
          }
        }
      }
    } catch (_) {}

    final formatted = '+91$clean';
    try {
      await FirebaseAuthService.instance.verifyPhoneNumber(
        phoneNumber: formatted,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() {
            _isSendingOtp = false;
            _isOtpSent = true;
            _verificationId = verificationId;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ഒടിപി അയച്ചിരിക്കുന്നു! (OTP sent successfully)'),
              backgroundColor: Colors.green,
            ),
          );
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isSendingOtp = false;
          });
          final msg = FirebaseAuthService.getReadableErrorMessage(err);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        },
        onVerificationCompleted: (credential) async {
          if (!mounted) return;
          setState(() {
            _isSendingOtp = false;
            _isOtpSent = true;
          });
          final user = credential.user;
          if (user != null) {
            await _onLoginSuccess(user);
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSendingOtp = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // 2. Submit Phone OTP
  Future<void> _handleVerifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ശരിയായ 6 അക്ക ഒടിപി നൽകുക (Enter 6-digit OTP)'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final credential = await FirebaseAuthService.instance.verifyOTP(
        verificationId: _verificationId,
        smsCode: otp,
        onError: (err) {
          if (!mounted) return;
          final msg = FirebaseAuthService.getReadableErrorMessage(err);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.red),
          );
        },
      );

      final user = credential?.user;
      if (user != null) {
        await _onLoginSuccess(user);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ലോഗിൻ പരാജയപ്പെട്ടു: $e'), backgroundColor: Colors.red),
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

  // 3. Submit Phone or Email with Password
  Future<void> _handlePasswordLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final input = _loginMethodTab == 0
          ? _phoneController.text.trim()
          : _emailController.text.trim();
      final password = _passwordController.text;

      final userCredential = await FirebaseAuthService.instance.signInWithEmailOrPhoneAndPassword(
        emailOrPhone: input,
        password: password,
        onError: (err) {
          throw err;
        },
      );

      final user = userCredential?.user;
      if (user != null) {
        await _onLoginSuccess(user);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        final readable = FirebaseAuthService.getReadableErrorMessage(e);
        final isPasswordOrCredError = e.code == 'wrong-password' ||
            e.code == 'invalid-credential' ||
            e.code == 'INVALID_LOGIN_CREDENTIALS' ||
            e.code == 'user-not-found';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(readable),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 6),
            action: isPasswordOrCredError
                ? SnackBarAction(
                    label: 'പാസ്‌വേഡ് മാറ്റുക',
                    textColor: Colors.amberAccent,
                    onPressed: () {
                      FirebaseAuthService.showPasswordResetOptions(
                        context,
                        initialInput: _loginMethodTab == 0
                            ? _phoneController.text.trim()
                            : _emailController.text.trim(),
                      );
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
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'പാസ്‌വേഡ് മാറ്റുക',
              textColor: Colors.amberAccent,
              onPressed: () {
                FirebaseAuthService.showPasswordResetOptions(
                  context,
                  initialInput: _loginMethodTab == 0
                      ? _phoneController.text.trim()
                      : _emailController.text.trim(),
                );
              },
            ),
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

  // 4. Strict Check on Login Success: Unregistered sessions are immediately purged
  Future<void> _onLoginSuccess(User user) async {
    try {
      final uid = user.uid;

      // 1. Check agents collection
      final agentDoc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(uid)
          .get();

      if (agentDoc.exists && agentDoc.data() != null) {
        final data = agentDoc.data()!;
        final statusVal = (data['approval_status'] ?? data['status'] ?? data['approvalStatus'])
            ?.toString()
            .toUpperCase()
            .trim();
        final isApproved = statusVal == 'APPROVED' || data['isApproved'] == true || data['is_approved'] == true;
        final isRejected = statusVal == 'REJECTED' || data['isRejected'] == true;

        if (!mounted) return;

        if (isApproved) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ലോഗിൻ വിജയിച്ചു! ഏജന്റ് ഡാഷ്‌ബോർഡിലേക്ക് സ്വാഗതം.'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
          return;
        } else if (isRejected) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('നിങ്ങളുടെ ഏജന്റ് അപേക്ഷ നിരസിക്കപ്പെട്ടു. അഡ്മിനുമായി ബന്ധപ്പെടുക.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 4),
            ),
          );
          return;
        } else {
          // Agent registered -> route directly to matrimony home
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
          return;
        }
      }

      // 2. Check users collection
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      if (userDoc.exists && userDoc.data() != null) {
        final userData = userDoc.data()!;
        final role = userData['role']?.toString().toLowerCase();

        if (role == 'agent') {
          final statusVal = (userData['approval_status'] ?? userData['status'])?.toString().toUpperCase().trim();
          final isRejected = statusVal == 'REJECTED';

          if (!mounted) return;

          if (isRejected) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('നിങ്ങളുടെ ഏജന്റ് അപേക്ഷ നിരസിക്കപ്പെട്ടു. അഡ്മിനുമായി ബന്ധപ്പെടുക.'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 4),
              ),
            );
            return;
          }

          // Direct entry to matrimony home
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
          return;
        } else if (role == 'admin' || role == 'super_admin') {
          if (!mounted) return;
          Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
          return;
        }
      }

      // 3. STRICT BLOCK: Unregistered Agent Account!
      await FirebaseAuth.instance.signOut();
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ! ഏജന്റ് രജിസ്ട്രേഷൻ പൂർത്തിയാക്കുക.',
          ),
          backgroundColor: Color(0xFFDC2626),
          duration: Duration(seconds: 4),
        ),
      );
      widget.onSwitchToRegister();
    } catch (e) {
      debugPrint('[AgentLoginView] onLoginSuccess error: $e');
      if (mounted) {
        await FirebaseAuth.instance.signOut();
        widget.onSwitchToRegister();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Branding Card
            Container(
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
                          'Agent Portal • Partner Login',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: RegistrationTheme.primaryNavy,
                            letterSpacing: -0.2,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'ഔദ്യോഗിക ഏജന്റ് അക്കൗണ്ടിലേക്ക് ലോഗിൻ ചെയ്യുക',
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
            const SizedBox(height: 16),

            // Login Method Toggle (Phone / Email)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (_loginMethodTab != 0) {
                          setState(() {
                            _loginMethodTab = 0;
                            _isOtpSent = false;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _loginMethodTab == 0 ? RegistrationTheme.primaryNavy : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '📱 ഫോൺ നമ്പർ (Phone)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: _loginMethodTab == 0 ? Colors.white : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (_loginMethodTab != 1) {
                          setState(() {
                            _loginMethodTab = 1;
                            _isOtpSent = false;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _loginMethodTab == 1 ? RegistrationTheme.primaryNavy : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '✉️ ഇമെയിൽ (Email)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: _loginMethodTab == 1 ? Colors.white : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Form Body Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: RegistrationTheme.cardRadius,
                border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
                boxShadow: RegistrationTheme.floatingCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loginMethodTab == 0) ...[
                    // PHONE NUMBER INPUT
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: InputDecoration(
                        labelText: 'ഏജന്റ് മൊബൈൽ നമ്പർ (Phone)',
                        hintText: '9XXXXXXXXX',
                        prefixIcon: const Icon(Icons.phone_android_rounded, color: RegistrationTheme.primaryNavy),
                        prefixText: '+91 ',
                        prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'മൊബൈൽ നമ്പർ നൽകുക';
                        final clean = _cleanPhone(val);
                        if (clean.length != 10) return '10 അക്ക മൊബൈൽ നമ്പർ നൽകുക';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Phone auth choice: Password vs OTP
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('പാസ്‌വേഡ് (Password)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                            selected: !_useOtpForPhone,
                            onSelected: (val) {
                              if (val) setState(() => _useOtpForPhone = false);
                            },
                            selectedColor: RegistrationTheme.primaryNavy,
                            labelStyle: TextStyle(color: !_useOtpForPhone ? Colors.white : Colors.black87),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('OTP വഴി ലോഗിൻ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                            selected: _useOtpForPhone,
                            onSelected: (val) {
                              if (val) setState(() => _useOtpForPhone = true);
                            },
                            selectedColor: RegistrationTheme.primaryNavy,
                            labelStyle: TextStyle(color: _useOtpForPhone ? Colors.white : Colors.black87),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (!_useOtpForPhone) ...[
                      // Password field
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'ഏജന്റ് പാസ്‌വേഡ് (Password)',
                          prefixIcon: const Icon(Icons.lock_outline_rounded, color: RegistrationTheme.primaryNavy),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off : Icons.visibility,
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                        ),
                        validator: (val) => val == null || val.isEmpty ? 'പാസ്‌വേഡ് നൽകുക' : null,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            FirebaseAuthService.showPasswordResetOptions(
                              context,
                              initialInput: _phoneController.text.trim(),
                            );
                          },
                          icon: const Icon(Icons.lock_reset, size: 16),
                          label: const Text(
                            'പാസ്‌വേഡ് മറന്നുപോയോ? (Forgot Password?)',
                            style: TextStyle(
                              color: RegistrationTheme.primaryNavy,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _handlePasswordLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: RegistrationTheme.primaryNavy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                'ഏജന്റ് ലോഗിൻ',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ] else ...[
                      // OTP Mode
                      if (!_isOtpSent) ...[
                        ElevatedButton.icon(
                          onPressed: _isSendingOtp ? null : _handleSendOtp,
                          icon: _isSendingOtp
                              ? const SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            _isSendingOtp ? 'ഒടിപി അയക്കുന്നു...' : 'ഒടിപി അയക്കുക (Send OTP)',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RegistrationTheme.primaryNavy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8),
                          decoration: InputDecoration(
                            labelText: 'ലഭിച്ച 6 അക്ക ഒടിപി നൽകുക',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _isLoading ? null : _handleVerifyOtp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RegistrationTheme.primaryNavy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text(
                                  'ഒടിപി സ്ഥിരീകരിച്ച് ലോഗിൻ ചെയ്യുക',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                        ),
                        TextButton(
                          onPressed: _isSendingOtp ? null : _handleSendOtp,
                          child: const Text('ഒടിപി ലഭിച്ചില്ലേ? വീണ്ടും അയക്കുക (Resend OTP)'),
                        ),
                      ],
                    ],
                  ] else ...[
                    // EMAIL LOGIN
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'ഏജന്റ് ഇമെയിൽ (Email Address)',
                        prefixIcon: const Icon(Icons.email_outlined, color: RegistrationTheme.primaryNavy),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'ഇമെയിൽ നൽകുക';
                        if (!val.contains('@')) return 'സാധുവായ ഇമെയിൽ നൽകുക';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'ഏജന്റ് പാസ്‌വേഡ് (Password)',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, color: RegistrationTheme.primaryNavy),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      validator: (val) => val == null || val.isEmpty ? 'പാസ്‌വേഡ് നൽകുക' : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          FirebaseAuthService.showPasswordResetOptions(
                            context,
                            initialInput: _emailController.text.trim(),
                          );
                        },
                        icon: const Icon(Icons.lock_reset, size: 16),
                        label: const Text(
                          'പാസ്‌വേഡ് മറന്നുപോയോ? (Forgot Password?)',
                          style: TextStyle(
                            color: RegistrationTheme.primaryNavy,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handlePasswordLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RegistrationTheme.primaryNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              'ഏജന്റ് ലോഗിൻ',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Switch to Register button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: RegistrationTheme.goldLight.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RegistrationTheme.goldPrimary.withValues(alpha: 0.4)),
              ),
              child: Column(
                children: [
                  const Text(
                    'പുതിയ ഏജന്റാണോ?',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: RegistrationTheme.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'കുറിച്ച്യർ മാട്രിമോണി ഔദ്യോഗിക പാർട്ണറായി രജിസ്റ്റർ ചെയ്യുക',
                    style: TextStyle(fontSize: 11.5, color: RegistrationTheme.textMuted),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: widget.onSwitchToRegister,
                    icon: const Icon(Icons.assignment_ind, size: 16),
                    label: const Text(
                      'ഏജന്റ് രജിസ്ട്രേഷൻ (Register as Agent)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RegistrationTheme.primaryNavy,
                      side: const BorderSide(color: RegistrationTheme.primaryNavy, width: 1.5),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
