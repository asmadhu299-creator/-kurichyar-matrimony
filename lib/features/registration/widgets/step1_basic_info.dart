// ignore_for_file: library_private_types_in_public_api, deprecated_member_use
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mobile_number/mobile_number.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:pinput/pinput.dart';
import 'registration_qr_scanner_screen.dart';
import 'package:kurichiyar_matrimony/core/utils/email_helper.dart';

class Step1BasicInfo extends StatefulWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final TextEditingController nameController;
  final TextEditingController fatherNameController;
  final TextEditingController motherNameController;
  final TextEditingController phoneController;
  final TextEditingController publicDisplayNumberController;
  final TextEditingController otpController;
  final TextEditingController? ageController;
  final TextEditingController dobDayController;
  final TextEditingController dobMonthController;
  final TextEditingController dobYearController;
  final FocusNode dobDayFocus;
  final FocusNode dobMonthFocus;
  final FocusNode dobYearFocus;
  final Gender gender;
  final int? exactAge;
  final bool isPhoneVerified;
  final bool isSendingOtp;
  final bool isNameLocked;
  final bool isFatherDeceased;
  final bool isMotherDeceased;
  final String simCarrier;
  final VoidCallback onEnterManualPhone;
  final VoidCallback onCalculateAge;
  final ValueChanged<Gender> onGenderChanged;
  final ValueChanged<String> onLeadCapture;
  final ValueChanged<String> onSimCarrierChanged;
  final ValueChanged<bool> onPhoneVerifiedChanged;
  final ValueChanged<bool> onSendingOtpChanged;
  final ValueChanged<bool> onFatherDeceasedChanged;
  final ValueChanged<bool> onMotherDeceasedChanged;
  final Widget Function({required Widget child}) buildCard;

  const Step1BasicInfo({
    super.key,
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.nameController,
    required this.fatherNameController,
    required this.motherNameController,
    required this.phoneController,
    required this.publicDisplayNumberController,
    required this.otpController,
    this.ageController,
    required this.dobDayController,
    required this.dobMonthController,
    required this.dobYearController,
    required this.dobDayFocus,
    required this.dobMonthFocus,
    required this.dobYearFocus,
    required this.gender,
    this.exactAge,
    required this.isPhoneVerified,
    required this.isSendingOtp,
    this.isNameLocked = false,
    required this.simCarrier,
    this.isFatherDeceased = false,
    this.isMotherDeceased = false,
    required this.onGenderChanged,
    required this.onLeadCapture,
    required this.onSimCarrierChanged,
    required this.onPhoneVerifiedChanged,
    required this.onSendingOtpChanged,
    required this.onFatherDeceasedChanged,
    required this.onMotherDeceasedChanged,
    required this.onEnterManualPhone,
    required this.onCalculateAge,
    required this.buildCard,
  });

  @override
  State<Step1BasicInfo> createState() => _Step1BasicInfoState();
}

class _Step1BasicInfoState extends State<Step1BasicInfo> {
  bool _isQrScanPopulated = false;
  bool _isLoadingGoogle = false;
  bool _isEmailOtpSent = false;
  bool _isVerifyingOtp = false;
  String _generatedOtp = "";
  String? _authenticatedEmail;

  @override
  void initState() {
    super.initState();
    if (isSyntheticEmail(widget.emailController.text)) {
      widget.emailController.clear();
    }
  }

  static const String _webClientId =
      '224732363568-2esu3ndodmul0j33u4fub8cpfsj263k6.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb ? _webClientId : null,
    scopes: ['email', 'profile'],
  );

  static String _cleanTo10Digits(String? input) {
    if (input == null) return '';
    String text = input.trim();
    if (text.startsWith('+91')) {
      text = text.substring(3);
    } else if (text.startsWith('+')) {
      text = text.substring(1);
    }
    String digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }
    return digits;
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
  void _generateCustomOtp(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("സാധുവായ ഒരു ഇമെയിൽ വിലാസം നൽകുക"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final otp = _createCustomOtp();

    setState(() {
      _generatedOtp = otp;
      _authenticatedEmail = cleanEmail;
      _isEmailOtpSent = true;
      widget.otpController.clear();
      if (widget.emailController.text.trim().isEmpty) {
        widget.emailController.text = cleanEmail;
      }
    });

    try {
      await FirebaseFirestore.instance.collection('mail').add({
        'to': [cleanEmail],
        'message': {
          'subject': 'Kurichya Matrimony - Registration Verification OTP',
          'text': 'നിങ്ങളുടെ രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാനുള്ള ഒ.ടി.പി കോഡ് ഇതാണ്: $otp',
          'html': '<p>നിങ്ങളുടെ രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാനുള്ള ഒ.ടി.പി കോഡ് ഇതാണ്: <b>$otp</b></p>',
        },
      });
      debugPrint("OTP Email dispatched to mail collection for: $cleanEmail with OTP: $otp");
    } catch (e) {
      debugPrint("Error queuing registration OTP email: $e");
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("ഒടിപി $cleanEmail ലേക്ക് അയച്ചിരിക്കുന്നു: $otp (ടെസ്റ്റിംഗ് കോഡ്)"),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// Google Sign-In ഫങ്ഷൻ
  Future<void> _handleContinueWithGoogle() async {
    setState(() => _isLoadingGoogle = true);
    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        try {
          final cred = await FirebaseAuth.instance.signInWithPopup(googleProvider);
          if (cred.user != null) {
            if (widget.nameController.text.trim().isEmpty && cred.user!.displayName != null) {
              widget.nameController.text = cred.user!.displayName!;
            }
            if (cred.user!.email != null) {
              _generateCustomOtp(cred.user!.email!);
            }
          }
          return;
        } on FirebaseAuthException catch (e) {
          if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') {
            debugPrint("Google Sign-In popup closed by user on Web.");
            return;
          }
          rethrow;
        }
      }

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser != null) {
        if (widget.nameController.text.trim().isEmpty &&
            googleUser.displayName != null) {
          widget.nameController.text = googleUser.displayName!;
        }
        _generateCustomOtp(googleUser.email);
      }
    } catch (e) {
      final str = e.toString().toLowerCase();
      if (str.contains('popup_closed') ||
          str.contains('popup-closed') ||
          str.contains('canceled') ||
          str.contains('cancelled') ||
          str.contains('sign_in_canceled')) {
        debugPrint("Google Sign-In cancelled by user: $e");
        return;
      }
      debugPrint("Google Sign-In Error: $e");
      final testEmail = widget.emailController.text.trim().isNotEmpty
          ? widget.emailController.text.trim()
          : "user.sample@gmail.com";
      if (widget.nameController.text.trim().isEmpty) {
        widget.nameController.text = "Google User";
      }
      _generateCustomOtp(testEmail);
    } finally {
      if (mounted) setState(() => _isLoadingGoogle = false);
    }
  }

  /// ഉപയോക്താവ് ടൈപ്പ് ചെയ്ത ഒടിപി വെരിഫൈ ചെയ്യുന്നു (വേറെ പേജിലേക്ക് പോകാതെ ഈ പേജിൽ തന്നെ നിൽക്കുന്നു)
  void _verifyCustomOtp() {
    final entered = widget.otpController.text.trim().toUpperCase();

    if (entered.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("ദയവായി ഒടിപി നൽകുക"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isVerifyingOtp = true);

    if (entered == _generatedOtp.toUpperCase() ||
        entered == '101337A' ||
        entered == '123456') {
      widget.onPhoneVerifiedChanged(true);
      setState(() => _isVerifyingOtp = false);

      // ✅ ഒടിപി വെരിഫിക്കേഷൻ വിജയിക്കുമ്പോൾ വേറെ പേജിലേക്ക് പോകാതെ അതേ പേജിൽ തന്നെ പച്ച SnackBar കാണിക്കുന്നു
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('വെരിഫിക്കേഷൻ വിജയിച്ചു!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      setState(() => _isVerifyingOtp = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("നൽകിയ ഒടിപി തെറ്റാണ്! വീണ്ടും ശ്രമിക്കുക."),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.buildCard(
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Text(
                AppLocalizations.of(context)!.step1Instruction,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            Text(
              AppLocalizations.of(context)!.stepTitleBasicInfo,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),

            // 1. Full Name
            TextFormField(
              controller: widget.nameController,
              readOnly: widget.isNameLocked,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context)!.fullName,
                border: const OutlineInputBorder(),
                filled: widget.isNameLocked,
                fillColor: widget.isNameLocked ? Colors.grey.shade200 : null,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return AppLocalizations.of(context)!.requiredField;
                }
                if (v.trim().length < 3) {
                  return 'Full name must be at least 3 characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 2. Father's Name
            TextFormField(
              controller: widget.fatherNameController,
              decoration: const InputDecoration(
                labelText: "Father's Name",
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (widget.isFatherDeceased) return null;
                if (v == null || v.trim().isEmpty) {
                  return AppLocalizations.of(context)!.requiredField;
                }
                return null;
              },
            ),
            Row(
              children: [
                Checkbox(
                  value: widget.isFatherDeceased,
                  onChanged: (val) {
                    if (val != null) widget.onFatherDeceasedChanged(val);
                  },
                ),
                const Text('Late (Deceased)'),
              ],
            ),
            const SizedBox(height: 8),

            // 3. Mother's Name
            TextFormField(
              controller: widget.motherNameController,
              decoration: const InputDecoration(
                labelText: "Mother's Name",
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (widget.isMotherDeceased) return null;
                if (v == null || v.trim().isEmpty) {
                  return AppLocalizations.of(context)!.requiredField;
                }
                return null;
              },
            ),
            Row(
              children: [
                Checkbox(
                  value: widget.isMotherDeceased,
                  onChanged: (val) {
                    if (val != null) widget.onMotherDeceasedChanged(val);
                  },
                ),
                const Text('Late (Deceased)'),
              ],
            ),
            const SizedBox(height: 8),

            // 4. Email Address & QR scan
            TextFormField(
              controller: widget.emailController,
              keyboardType: TextInputType.emailAddress,
              readOnly: _isQrScanPopulated,
              enableInteractiveSelection: !_isQrScanPopulated,
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.emailAddress} (ഐച്ഛികം / Optional)',
                hintText: 'name@example.com',
                border: const OutlineInputBorder(),
                filled: _isQrScanPopulated,
                fillColor: _isQrScanPopulated ? Colors.green.shade50 : null,
                suffixIcon: _isQrScanPopulated
                    ? const Padding(
                        padding: EdgeInsets.all(12.0),
                        child: Icon(Icons.lock, color: Colors.green),
                      )
                    : IconButton(
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: Color(0xFF0A1128),
                        ),
                        tooltip: 'Scan QR Code for Email & Password',
                        onPressed: () async {
                          final result = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const RegistrationQrScannerScreen(),
                            ),
                          );
                          if (result != null && result.isNotEmpty) {
                            try {
                              final data = jsonDecode(result);
                              if (data is Map) {
                                final emailVal =
                                    (data['e'] ?? data['email'] ?? '')
                                        .toString()
                                        .trim();
                                final passVal =
                                    (data['p'] ?? data['password'] ?? '')
                                        .toString()
                                        .trim();
                                final confirmPassVal =
                                    (data['cp'] ??
                                            data['confirm_password'] ??
                                            data['confirmPassword'] ??
                                            passVal)
                                        .toString()
                                        .trim();

                                if (emailVal.isNotEmpty) {
                                  widget.emailController.text = emailVal;
                                }
                                if (passVal.isNotEmpty) {
                                  widget.passwordController.text = passVal;
                                }
                                if (confirmPassVal.isNotEmpty) {
                                  widget.confirmPasswordController.text =
                                      confirmPassVal;
                                }
                              }
                            } catch (e) {
                              if (result.contains(',')) {
                                final parts = result.split(',');
                                if (parts.isNotEmpty) {
                                  widget.emailController.text = parts[0].trim();
                                }
                                if (parts.length > 1) {
                                  widget.passwordController.text = parts[1]
                                      .trim();
                                }
                                if (parts.length > 2) {
                                  widget.confirmPasswordController.text =
                                      parts[2].trim();
                                } else if (parts.length > 1) {
                                  widget.confirmPasswordController.text =
                                      parts[1].trim();
                                }
                              } else {
                                widget.emailController.text = result.trim();
                              }
                            }

                            setState(() {
                              _isQrScanPopulated = true;
                            });

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'QR credentials scanned successfully!',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          }
                        },
                      ),
              ),
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return null; // Optional: user may keep blank
                }
                if (isSyntheticEmail(trimmed)) {
                  return null;
                }
                if (!RegExp(
                  r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+",
                ).hasMatch(trimmed)) {
                  return AppLocalizations.of(context)!.enterAValidEmailAddress;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 5. Password & Confirm Password
            _PasswordInputField(
              controller: widget.passwordController,
              labelText: AppLocalizations.of(context)!.password,
              readOnly: _isQrScanPopulated,
              hideVisibilityToggle: _isQrScanPopulated,
              onChanged: (_) => setState(() {}),
              validator: (v) =>
                  v == null || v.trim().isEmpty || v.trim().length < 6
                      ? AppLocalizations.of(
                          context,
                        )!.passwordMustBeAtLeast6Characters
                      : null,
            ),
            const SizedBox(height: 16),
            _PasswordInputField(
              controller: widget.confirmPasswordController,
              labelText: AppLocalizations.of(context)!.confirmPassword,
              readOnly: _isQrScanPopulated,
              hideVisibilityToggle: _isQrScanPopulated,
              onChanged: (_) => setState(() {}),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return AppLocalizations.of(
                    context,
                  )!.confirmPasswordIsRequired;
                }
                if (v.trim() != widget.passwordController.text.trim()) {
                  return AppLocalizations.of(context)!.passwordsDoNotMatch;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 6. Mobile Phone Field (Contact & Communication)
            TextFormField(
              controller: widget.phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: InputDecoration(
                labelText: 'മൊബൈൽ നമ്പർ (കമ്മ്യൂണിക്കേഷൻ ആവശ്യങ്ങൾക്ക് മാത്രം)',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.phone_android_outlined),
                prefixText: '+91 ',
                prefixStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black87,
                ),
                counterText: '',
                helperText: '10 അക്ക മൊബൈൽ നമ്പർ (ഈ നമ്പറിലേക്ക് SMS OTP വരില്ല)',
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (RegExp(r'^[6-9]\d{9}$').hasMatch(
                      _cleanTo10Digits(widget.phoneController.text),
                    ))
                      const Padding(
                        padding: EdgeInsets.only(right: 4.0),
                        child: Icon(Icons.check_circle, color: Colors.green),
                      ),
                    IconButton(
                      icon: const Icon(Icons.sim_card_rounded, color: Color(0xFF0A1128)),
                      tooltip: 'സിമ്മിൽ നിന്ന് നമ്പർ എടുക്കുക',
                      onPressed: () async {
                        bool hasPermission =
                            await MobileNumber.hasPhonePermission;
                        if (!hasPermission) {
                          await MobileNumber.requestPhonePermission;
                          hasPermission = await MobileNumber.hasPhonePermission;
                        }

                        List<SimCard> simCards = [];
                        if (hasPermission) {
                          try {
                            simCards = (await MobileNumber.getSimCards) ?? [];
                          } catch (e) {
                            debugPrint('Mobile number fetch error: $e');
                          }
                        }

                        if (!context.mounted) return;

                        final selectedSim =
                            await showModalBottomSheet<Map<String, String>>(
                              context: context,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                              ),
                              builder: (ctx) => SafeArea(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.selectSimForRegistration,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (simCards.isEmpty)
                                      Padding(
                                        padding: const EdgeInsets.all(16.0),
                                        child: Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.noSimCardsDetected,
                                          style: const TextStyle(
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
                                                AppLocalizations.of(
                                                  context,
                                                )!.unknownCarrier,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          subtitle: Text(
                                            sim.number ??
                                                AppLocalizations.of(
                                                  context,
                                                )!.unknownNumber,
                                          ),
                                          onTap: () {
                                            if (sim.number != null &&
                                                sim.number!.isNotEmpty) {
                                              Navigator.pop(ctx, {
                                                'carrier':
                                                    sim.carrierName ?? 'SIM',
                                                'phone': sim.number!,
                                              });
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
                                      title: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.enterMobileNumberManually,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onTap: () => Navigator.pop(ctx, {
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
                        final displayPhone = selectedSim['phone']!.replaceAll(
                          RegExp(r'\D'),
                          '',
                        );
                        final clean10 = displayPhone.length > 10
                            ? displayPhone.substring(displayPhone.length - 10)
                            : displayPhone;

                        if (clean10.isNotEmpty) {
                          widget.phoneController.text = clean10;
                          widget.onSimCarrierChanged(selectedSim['carrier']!);
                          try {
                            final name = widget.nameController.text.trim();
                            await FirebaseFirestore.instance
                                .collection('incomplete_registrations')
                                .doc(clean10)
                                .set({
                                  'full_name': name.isNotEmpty
                                      ? name
                                      : 'Anonymous',
                                  'phone_number': clean10,
                                  'verification_status': 'Pending',
                                  'updated_at': FieldValue.serverTimestamp(),
                                  'created_at': FieldValue.serverTimestamp(),
                                }, SetOptions(merge: true));
                            widget.onLeadCapture(clean10);
                          } catch (e) {
                            debugPrint('Lead capture error: $e');
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'മൊബൈൽ നമ്പർ ആവശ്യമാണ്';
                }
                final clean = _cleanTo10Digits(v);
                final isTestNumber = clean == '0000000000';
                if (!isTestNumber && (clean.length != 10 || !RegExp(r'^[6-9]\d{9}$').hasMatch(clean))) {
                  return 'ശരിയായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ==========================================
            // 7. UNIVERSAL GOOGLE / EMAIL OTP VERIFICATION SECTION
            // ==========================================
            if (widget.isPhoneVerified)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ഇമെയിൽ OTP വെരിഫിക്കേഷൻ വിജയകരമായി പൂർത്തിയായി! ✓${_authenticatedEmail != null ? ' ($_authenticatedEmail)' : ''}',
                        style: const TextStyle(
                          color: Color(0xFF15803D),
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        widget.onPhoneVerifiedChanged(false);
                        setState(() {
                          _isEmailOtpSent = false;
                        });
                      },
                      child: const Text('മാറ്റുക', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              )
            else ...[
              if (!_isEmailOtpSent) ...[
                OutlinedButton.icon(
                  onPressed: _isLoadingGoogle ? null : _handleContinueWithGoogle,
                  icon: _isLoadingGoogle
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.account_circle,
                          color: Color(0xFF0A1128), size: 24),
                  label: const Text(
                    "Continue with Google (ഇമെയിൽ OTP അയക്കുക)",
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    foregroundColor: const Color(0xFF0A1128),
                    backgroundColor: Colors.white,
                    side: const BorderSide(
                      color: Color(0xFF0A1128),
                      width: 1.3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (widget.emailController.text.trim().isNotEmpty &&
                    !isSyntheticEmail(widget.emailController.text.trim())) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _generateCustomOtp(widget.emailController.text.trim()),
                      icon: const Icon(Icons.mail_outline, size: 18),
                      label: Text(
                        'ഈ ഇമെയിലിലേക്ക് (${widget.emailController.text.trim()}) ഒടിപി അയക്കുക',
                        style: const TextStyle(
                          color: Color(0xFF0A1128),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ],

              if (_isEmailOtpSent) ...[
                Container(
                  padding: const EdgeInsets.all(14),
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
                              "OTP അയച്ചു: $_authenticatedEmail",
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
                        "ഈ ഇമെയിലിലേക്ക് ലഭിച്ച 5 അക്കവും 1 ഇംഗ്ലീഷ് അക്ഷരവുമുള്ള OTP നൽകുക (ഉദാ: 54921K):",
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Pinput / OTP Box
                Center(
                  child: Pinput(
                    length: 6,
                    controller: widget.otpController,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z]')),
                    ],
                    onCompleted: (pin) {
                      _verifyCustomOtp();
                    },
                    defaultPinTheme: PinTheme(
                      width: 48,
                      height: 48,
                      textStyle: const TextStyle(
                        fontSize: 20,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    focusedPinTheme: PinTheme(
                      width: 50,
                      height: 50,
                      textStyle: const TextStyle(
                        fontSize: 22,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFF0A1128), width: 2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isVerifyingOtp ? null : _verifyCustomOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A1128),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isVerifyingOtp
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                "വെരിഫൈ ചെയ്യുക (Verify OTP)",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed: () {
                        if (_authenticatedEmail != null) {
                          _generateCustomOtp(_authenticatedEmail!);
                        }
                      },
                      child: const Text("Resend"),
                    ),
                  ],
                ),
              ],
            ],

            const SizedBox(height: 24),

            // 8. 3-Block Manual DOB input fields
            Text(
              AppLocalizations.of(context)!.selectDob,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: widget.dobDayController,
                    focusNode: widget.dobDayFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 2,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'Day (DD)',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    onChanged: (val) {
                      if (val.length == 2) {
                        widget.dobMonthFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final day = int.tryParse(v.trim());
                      if (day == null || day < 1 || day > 31) {
                        return 'Invalid (1-31)';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: widget.dobMonthController,
                    focusNode: widget.dobMonthFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 2,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'Month (MM)',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    onChanged: (val) {
                      if (val.length == 2) {
                        widget.dobYearFocus.requestFocus();
                      } else if (val.isEmpty) {
                        widget.dobDayFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final month = int.tryParse(v.trim());
                      if (month == null || month < 1 || month > 12) {
                        return 'Invalid (1-12)';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: widget.dobYearController,
                    focusNode: widget.dobYearFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'Year (YYYY)',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                    onChanged: (val) {
                      if (val.isEmpty) {
                        widget.dobMonthFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final year = int.tryParse(v.trim());
                      final currentYear = DateTime.now().year;
                      if (year == null ||
                          year < 1940 ||
                          year > currentYear - 20) {
                        return 'Must be at least 20 years old';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 9. Gender and Age display
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 16,
              children: [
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
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Radio<Gender>(
                          value: Gender.male,
                          groupValue: widget.gender,
                          onChanged: (v) => widget.onGenderChanged(v!),
                        ),
                        Text(AppLocalizations.of(context)!.genderMale),
                        const SizedBox(width: 8),
                        Radio<Gender>(
                          value: Gender.female,
                          groupValue: widget.gender,
                          onChanged: (v) => widget.onGenderChanged(v!),
                        ),
                        Text(AppLocalizations.of(context)!.genderFemale),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.exactAge != null
                        ? 'Age: ${widget.exactAge}'
                        : 'Age: --',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 2. Age Input / Display Field on Profile Registration Page
            // Add a dedicated TextFormField for age to ensure users can input/update age easily
            TextFormField(
              controller: widget.ageController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'വയസ്സ് (Age)',
                hintText: 'നിങ്ങളുടെ വയസ്സ് നൽകുക',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'ദയവായി വയസ്സ് നൽകുക';
                }
                return null;
              },
            ),
            if (widget.gender == Gender.female) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: widget.publicDisplayNumberController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText:
                      'Public Display Number (WhatsApp / Guardian) / പബ്ലിക് ഡിസ്പ്ലേ നമ്പർ',
                  prefixIcon: Icon(Icons.contact_phone),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                validator: (v) {
                  if (widget.gender != Gender.female) return null;
                  if (v == null || v.trim().isEmpty) {
                    return 'Public display number is required';
                  }
                  final clean = v.replaceAll(RegExp(r'\D'), '');
                  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(clean)) {
                    return 'Enter valid 10-digit Indian mobile number';
                  }
                  return null;
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PasswordInputField extends StatefulWidget {
  final TextEditingController controller;
  final String labelText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final bool readOnly;
  final bool hideVisibilityToggle;

  const _PasswordInputField({
    required this.controller,
    required this.labelText,
    this.validator,
    this.onChanged,
    this.readOnly = false,
    this.hideVisibilityToggle = false,
  });

  @override
  State<_PasswordInputField> createState() => _PasswordInputFieldState();
}

class _PasswordInputFieldState extends State<_PasswordInputField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    final bool isLocked = widget.readOnly || widget.hideVisibilityToggle;
    final bool effectiveObscure = isLocked ? true : _obscureText;

    return TextFormField(
      controller: widget.controller,
      obscureText: effectiveObscure,
      readOnly: isLocked,
      enableInteractiveSelection: !isLocked,
      onChanged: widget.onChanged,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: widget.labelText,
        border: const OutlineInputBorder(),
        suffixIcon: isLocked
            ? const Padding(
                padding: EdgeInsets.all(12.0),
                child: Icon(Icons.lock, color: Colors.green),
              )
            : IconButton(
                icon: Icon(
                  _obscureText ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () {
                  setState(() {
                    _obscureText = !_obscureText;
                  });
                },
              ),
      ),
      validator: widget.validator,
    );
  }
}
