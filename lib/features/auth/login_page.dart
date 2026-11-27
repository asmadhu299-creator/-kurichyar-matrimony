import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pinput/pinput.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/config/admin_config.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/services/firebase_auth_service.dart';
import '../../core/services/auth_service.dart';
import '../registration/registration_type_selection_screen.dart';
import '../../core/services/feature_toggle_service.dart';
import 'forgot_password_screen.dart';

import '../family_tree/family_tree_auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneInputController = TextEditingController();
  final _phoneOtpController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isPhoneOtpMode = false;
  bool _isSendingPhoneOtp = false;
  bool _isPhoneOtpSent = false;
  String? _phoneVerificationId;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneInputController.dispose();
    _phoneOtpController.dispose();
    super.dispose();
  }

  Future<void> _onLoginSuccess(User user, String input) async {
    bool isSuperAdmin = AdminConfig.isSuperAdmin(
      phone: input,
      email: user.email,
    ) || AdminConfig.isSuperAdmin(
      phone: user.phoneNumber,
    );

    bool isAdmin = isSuperAdmin || user.email?.toLowerCase() == 'kuricha8@gmail.com';

    if (!isAdmin) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists && (doc.data()?['role'] == 'admin' || doc.data()?['role'] == 'super_admin' || doc.data()?['isAdmin'] == true)) {
          isAdmin = true;
        }
      } catch (_) {}
    }

    if (!isAdmin) {
      try {
        final profileDoc = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(user.uid)
            .get();
        if (profileDoc.exists && profileDoc.data() != null) {
          final profile = profileDoc.data()!;
          final role = profile['role']?.toString().toLowerCase().trim();
          final phone = (profile['guardian_phone'] ?? profile['public_display_number'])?.toString();
          if (role == 'admin' || role == 'super_admin' || AdminConfig.isSuperAdmin(phone: phone)) {
            isAdmin = true;
          }
        }
      } catch (_) {}
    }

    if (!isAdmin) {
      try {
        final adminDoc = await FirebaseFirestore.instance
            .collection('admin_users')
            .doc(user.uid)
            .get();
        if (adminDoc.exists) {
          isAdmin = true;
        }
      } catch (_) {}
    }

    if (isAdmin || isSuperAdmin) {
      isAdmin = true;
      unawaited(AdminConfig.ensureAdminRecord(
        user.uid,
        phone: input,
        email: user.email,
      ));
    }


    if (mounted) {
      final regStatus = isAdmin ? 'approved' : null;
      await RegistrationRouteHelper.persistWebSession(
        uid: user.uid,
        email: user.email,
        status: regStatus,
        isSubmitted: false,
      );

      if (!mounted) return;

      if (isAdmin) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
        return;
      }

      // Check user registration and approval status in Firestore
      final regResult =
          await RegistrationRouteHelper.checkUserRegistrationDetails(user);
      if (!mounted) return;

      if (!regResult.isRegistered) {
        // STRICT BLOCK: Immediately sign out session
        await FirebaseAuth.instance.signOut();
        try {
          await GoogleSignIn().signOut();
        } catch (_) {}

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ! രജിസ്റ്റർ ചെയ്യാതെ ലോഗിൻ ചെയ്യാൻ കഴിയില്ല.',
            ),
            backgroundColor: Color(0xFFDC2626),
            duration: Duration(seconds: 4),
          ),
        );
        await RegistrationTypeSelectionScreen.show(
          context,
          isMandatory: true,
          alertMessage:
              'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ!',
        );
        return;
      }

      // Agent bypasses pending screen directly into agent dashboard
      if (regResult.category == RegisteredCategory.agent) {
        Navigator.pushNamedAndRemoveUntil(context, '/agent_dashboard', (route) => false);
        return;
      }
      
      // Family Tree / Kinship bypasses pending screen directly into family tree
      if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ലോഗിൻ വിജയിച്ചു! തറവാട് കുടുംബവൃക്ഷത്തിലേക്ക് സ്വാഗതം.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pushNamedAndRemoveUntil(context, '/family_tree', (route) => false);
        return;
      }

      // Strict Access Control ONLY for Matrimonial profiles: Unapproved or Pending users are NOT allowed into the main home page!
      if (!regResult.isApproved || regResult.status == 'pending') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'നിങ്ങളുടെ പ്രൊഫൈൽ അഡ്മിന്റെ പരിശോധനയിലാണ്. അപ്രൂവൽ ലഭിച്ചതിന് ശേഷം മാത്രമേ ആപ്പ് ഉപയോഗിക്കാൻ കഴിയൂ.',
            ),
            backgroundColor: Color(0xFFE65100),
            duration: Duration(seconds: 4),
          ),
        );
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/verification_pending',
          (route) => false,
        );
      } else {
        // Approved matrimonial user gains direct entry to the main application
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ലോഗിൻ വിജയിച്ചു! സ്വാഗതം.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/home',
          (route) => false,
        );
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final userCredential = await AuthService.instance.signInWithGoogle();
      if (!mounted) return;

      if (userCredential == null || userCredential.user == null) {
        // User closed or cancelled Google sign in dialog
        return;
      }

      final user = userCredential.user!;
      final regResult = await RegistrationRouteHelper.checkUserRegistrationDetails(user);

      if (!mounted) return;

      if (regResult.isRegistered) {
        // Existing registered user -> route to their specific module
        if (regResult.category == RegisteredCategory.agent) {
          Navigator.pushNamedAndRemoveUntil(context, '/agent_dashboard', (route) => false);
          return;
        } else if (regResult.category == RegisteredCategory.familyTree || regResult.isKinshipOnly) {
          Navigator.pushNamedAndRemoveUntil(context, '/family_tree', (route) => false);
          return;
        }
        await _onLoginSuccess(user, user.email ?? '');
      } else {
        // STRICT BLOCK: Immediately sign out Google session
        await FirebaseAuth.instance.signOut();
        try {
          await GoogleSignIn().signOut();
        } catch (_) {}

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ! രജിസ്റ്റർ ചെയ്യാതെ ഗൂഗിൾ വഴി പ്രവേശിക്കാൻ കഴിയില്ല.',
            ),
            backgroundColor: Color(0xFFDC2626),
            duration: Duration(seconds: 4),
          ),
        );

        await RegistrationTypeSelectionScreen.show(
          context,
          isMandatory: true,
          alertMessage:
              'നിങ്ങൾ ഇതിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല. ദയവായി ആദ്യം രജിസ്റ്റർ ചെയ്യൂ! രജിസ്റ്റർ ചെയ്യാതെ ഗൂഗിൾ വഴി പ്രവേശിക്കാൻ കഴിയില്ല.',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google Sign-In Error: $e'),
            backgroundColor: Colors.red,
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

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final input = _emailController.text.trim();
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
        await _onLoginSuccess(user, input);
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
                    label: 'Reset Password',
                    textColor: Colors.amberAccent,
                    onPressed: () {
                      FirebaseAuthService.showPasswordResetOptions(
                        context,
                        initialInput: _emailController.text.trim(),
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
              label: 'Reset Password',
              textColor: Colors.amberAccent,
              onPressed: () {
                FirebaseAuthService.showPasswordResetOptions(
                  context,
                  initialInput: _emailController.text.trim(),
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

  Future<void> _handleSendPhoneOtp() async {
    final raw = _phoneInputController.text.trim();
    String clean = raw;
    if (clean.startsWith('+91')) {
      clean = clean.substring(3);
    } else if (clean.startsWith('+')) {
      clean = clean.substring(1);
    }
    clean = clean.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 12 && clean.startsWith('91')) {
      clean = clean.substring(2);
    } else if (clean.length == 11 && clean.startsWith('0')) {
      clean = clean.substring(1);
    }
    if (clean.length > 10) {
      clean = clean.substring(0, 10);
    }

    if (clean.length != 10 || !RegExp(r'^[6-9]\d{9}$').hasMatch(clean)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ശരിയായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_phoneInputController.text != clean) {
      _phoneInputController.text = clean;
    }

    setState(() {
      _isSendingPhoneOtp = true;
    });

    final formattedPhone = '+91$clean';
    try {
      await FirebaseAuthService.instance.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;
          setState(() {
            _isSendingPhoneOtp = false;
            _isPhoneOtpSent = true;
            _phoneVerificationId = verificationId;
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
            _isSendingPhoneOtp = false;
          });
          final readableMsg = FirebaseAuthService.getReadableErrorMessage(err);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(readableMsg),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        },
        onVerificationCompleted: (credential) async {
          if (!mounted) return;
          setState(() {
            _isSendingPhoneOtp = false;
            _isPhoneOtpSent = true;
          });
          final user = credential.user;
          if (user != null) {
            await _onLoginSuccess(user, clean);
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSendingPhoneOtp = false;
      });
      final readableMsg = FirebaseAuthService.getReadableErrorMessage(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(readableMsg),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  Future<void> _handleVerifyPhoneOtp(String pin) async {
    final clean = pin.trim();
    if (clean.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('6 അക്ക ഒടിപി നൽകുക'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    String? errorDetail;
    final userCredential = await FirebaseAuthService.instance.verifyOTP(
      verificationId: _phoneVerificationId,
      smsCode: clean,
      onError: (err) {
        errorDetail = FirebaseAuthService.getReadableErrorMessage(err);
      },
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (userCredential != null && userCredential.user != null) {
      await _onLoginSuccess(userCredential.user!, _phoneInputController.text.trim());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorDetail ?? 'നൽകിയ ഒടിപി തെറ്റാണ്. ദയവായി പരിശോധിക്കുക.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Login'),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.lock_person,
                    size: 80,
                    color: Color(0xFF000080),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Welcome Back',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF000080),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in to continue',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),

                  // Mode Selector: Password vs Phone OTP
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Password'),
                        icon: Icon(Icons.password_rounded, size: 18),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Phone OTP'),
                        icon: Icon(Icons.sms_outlined, size: 18),
                      ),
                    ],
                    selected: {_isPhoneOtpMode},
                    onSelectionChanged: (Set<bool> newSelection) {
                      setState(() {
                        _isPhoneOtpMode = newSelection.first;
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  if (!_isPhoneOtpMode) ...[
                    // Phone / Email Field
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Phone Number or Email',
                        hintText: 'e.g. 8129057934 or user@email.com',
                        prefixIcon: const Icon(
                          Icons.person_outline,
                          color: Color(0xFF000080),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF000080),
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (!_isPhoneOtpMode && (value == null || value.trim().isEmpty)) {
                          return 'Please enter your phone number or email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Password Field
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                          color: Color(0xFF000080),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: Colors.grey,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF000080),
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (!_isPhoneOtpMode && (value == null || value.isEmpty)) {
                          return 'Please enter your password';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),

                    // Forgot Password link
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
                        label: Text(
                          'Forgot Password? (പാസ്‌വേഡ് മാറ്റുക)',
                          style: TextStyle(
                            color: Colors.indigo.shade900,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Login Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Log In',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ] else ...[
                    // Phone Number Input
                    TextFormField(
                      controller: _phoneInputController,
                      keyboardType: TextInputType.phone,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: InputDecoration(
                        labelText: 'Phone Number (+91)',
                        hintText: 'e.g. 9876543210',
                        prefixIcon: const Icon(
                          Icons.phone_android,
                          color: Color(0xFF000080),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: Color(0xFF000080),
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (!_isPhoneOtpMode) return null;
                        if (value == null || value.trim().isEmpty) {
                          return 'മൊബൈൽ നമ്പർ നൽകുക';
                        }
                        String clean = value.trim();
                        if (clean.startsWith('+91')) {
                          clean = clean.substring(3);
                        } else if (clean.startsWith('+')) {
                          clean = clean.substring(1);
                        }
                        clean = clean.replaceAll(RegExp(r'\D'), '');
                        if (clean.length == 12 && clean.startsWith('91')) {
                          clean = clean.substring(2);
                        } else if (clean.length == 11 && clean.startsWith('0')) {
                          clean = clean.substring(1);
                        }
                        if (clean.length > 10) clean = clean.substring(0, 10);

                        if (clean.length != 10 || !RegExp(r'^[6-9]\d{9}$').hasMatch(clean)) {
                          return 'ശരിയായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // Send OTP Button
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        onPressed: _isSendingPhoneOtp ? null : _handleSendPhoneOtp,
                        icon: _isSendingPhoneOtp
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(_isSendingPhoneOtp ? 'അയക്കുന്നു...' : (_isPhoneOtpSent ? 'വീണ്ടും അയക്കുക' : 'ഒടിപി അയക്കുക')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF000080),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (_isPhoneOtpSent) ...[
                      const Text(
                        'നൽകിയ ഫോണിലേക്ക് വന്ന 6 അക്ക ഒടിപി ഇവിടെ നൽകുക:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Pinput(
                          length: 6,
                          controller: _phoneOtpController,
                          onCompleted: (pin) {
                            _handleVerifyPhoneOtp(pin);
                          },
                          defaultPinTheme: PinTheme(
                            width: 48,
                            height: 48,
                            textStyle: const TextStyle(
                              fontSize: 20,
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              border: Border.all(color: Colors.grey.shade400),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          focusedPinTheme: PinTheme(
                            width: 50,
                            height: 50,
                            textStyle: const TextStyle(
                              fontSize: 20,
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: const Color(0xFF000080), width: 2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      ElevatedButton(
                        onPressed: _isLoading ? null : () => _handleVerifyPhoneOtp(_phoneOtpController.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'ഒടിപി വെരിഫൈ ചെയ്തു ലോഗിൻ ചെയ്യുക',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 18),
                  GoogleSignInButton(
                    label: 'Continue with Google',
                    onPressed: _isLoading ? null : _handleGoogleSignIn,
                  ),
                  const SizedBox(height: 16),

                  // Prominent New User Registration Button
                  OutlinedButton.icon(
                    onPressed: () {
                      RegistrationTypeSelectionScreen.show(context);
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Flexible(
                      child: Text(
                        'പുതിയ ഉപയോക്താവാണോ? രജിസ്റ്റർ ചെയ്യുക (Register)',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF000080),
                      side: const BorderSide(color: Color(0xFF000080), width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Divider(),

                  // Become an Agent
                  TextButton.icon(
                    onPressed: () {
                      if (!FeatureToggleService.instance.isAgentRegEnabled) {
                        FeatureToggleService.showComingSoon(
                          context,
                          featureName: 'ഏജന്റ് രജിസ്ട്രേഷൻ (Agent Partner)',
                        );
                        return;
                      }
                      Navigator.pushNamed(context, '/agent_register');
                    },
                    icon: const Icon(Icons.assignment_ind),
                    label: const Text('Apply to Become an Agent'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF000080),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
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
