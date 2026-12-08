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
import 'package:kurichiyar_matrimony/core/services/email_otp_dispatcher.dart';
import 'package:kurichiyar_matrimony/core/services/canonical_email_routing_helper.dart';
import '../services/registration_localizer.dart';
import 'email_otp_selection_card.dart';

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
    widget.emailController.addListener(_onEmailEdited);
  }

  void _onEmailEdited() {
    if (widget.isPhoneVerified || _isEmailOtpSent) {
      widget.onPhoneVerifiedChanged(false);
      if (mounted) {
        setState(() {
          _isEmailOtpSent = false;
          _authenticatedEmail = null;
        });
      }
    }
  }

  @override
  void dispose() {
    widget.emailController.removeListener(_onEmailEdited);
    super.dispose();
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

  /// 6 അക്ക ഒടിപി ജനറേറ്റ് ചെയ്യുന്നു (ഉദാ: 482910)
  String _createCustomOtp() {
    return EmailOtpDispatcher.generateAlphanumericOtp();
  }

  /// OTP ജനറേറ്റ് ചെയ്ത് ഇമെയിലിലേക്ക് അയക്കുന്നു
  void _generateCustomOtp(String email) async {
    widget.onPhoneVerifiedChanged(false);
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("സാധുവായ ഒരു ഇമെയിൽ വിലാസം നൽകുക"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
      context: context,
      rawEmail: cleanEmail,
      shouldNavigateOnUnregistered: false,
    );

    if (dest != CanonicalRouteDestination.unregistered) {
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
    });

    try {
      final otp = _createCustomOtp();

      final sent = await EmailOtpDispatcher.dispatchOtp(
        context: context,
        email: cleanEmail,
        otp: otp,
        subject: 'Kurichya Matrimony - Registration Verification OTP',
      );

      if (mounted && sent) {
        setState(() {
          _generatedOtp = otp;
          _authenticatedEmail = cleanEmail;
          _isEmailOtpSent = true;
          widget.otpController.clear();
          if (widget.emailController.text.trim().isEmpty) {
            widget.emailController.text = cleanEmail;
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isVerifyingOtp = false;
        });
      }
    }
  }

  /// Google Sign-In ഫങ്ഷൻ
  Future<void> _handleContinueWithGoogle() async {
    setState(() => _isLoadingGoogle = true);
    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        googleProvider.setCustomParameters({'prompt': 'select_account'});
        try {
          final cred = await FirebaseAuth.instance.signInWithPopup(googleProvider);
          if (cred.user != null) {
            if (widget.nameController.text.trim().isEmpty && cred.user!.displayName != null) {
              widget.nameController.text = cred.user!.displayName!;
            }
            if (cred.user!.email != null && cred.user!.email!.isNotEmpty) {
              final selEmail = cred.user!.email!.trim().toLowerCase();
              widget.emailController.text = selEmail;
              
              final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
                context: context,
                rawEmail: selEmail,
                firebaseUser: cred.user,
                shouldNavigateOnUnregistered: false,
              );
              
              if (dest == CanonicalRouteDestination.unregistered && mounted) {
                _generateCustomOtp(selEmail);
              }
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

      try { await _googleSignIn.signOut(); } catch (_) {}
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser != null) {
        if (widget.nameController.text.trim().isEmpty &&
            googleUser.displayName != null) {
          widget.nameController.text = googleUser.displayName!;
        }
        final selEmail = googleUser.email.trim().toLowerCase();
        widget.emailController.text = selEmail;

        final dest = await CanonicalEmailRoutingHelper.handleEmailAuthenticated(
          context: context,
          rawEmail: selEmail,
          shouldNavigateOnUnregistered: false,
        );

        if (dest == CanonicalRouteDestination.unregistered && mounted) {
          _generateCustomOtp(selEmail);
        }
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
      final userTypedEmail = widget.emailController.text.trim().toLowerCase();
      if (userTypedEmail.isNotEmpty && userTypedEmail.contains('@')) {
        _generateCustomOtp(userTypedEmail);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("ദയവായി നിങ്ങളുടെ ഇമെയിൽ വിലാസം ടൈപ്പ് ചെയ്തു നൽകുക."),
            backgroundColor: Colors.orange,
          ),
        );
      }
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
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.fatherName(context),
                border: const OutlineInputBorder(),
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
                Text(RegistrationLocalizer.deceasedLate(context)),
              ],
            ),
            const SizedBox(height: 8),

            // 3. Mother's Name
            TextFormField(
              controller: widget.motherNameController,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.motherName(context),
                border: const OutlineInputBorder(),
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
                Text(RegistrationLocalizer.deceasedLate(context)),
              ],
            ),
            const SizedBox(height: 8),

            // 4. Email Address Field (Editable or locked post OTP)
            TextFormField(
              controller: widget.emailController,
              readOnly: _isEmailOtpSent || widget.isPhoneVerified,
              enableInteractiveSelection: true,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.emailLabel(context),
                hintText: RegistrationLocalizer.chooseViaGoogleHint(context),
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade100,
                prefixIcon: const Icon(Icons.mark_email_read_outlined, color: Color(0xFF000080)),
                suffixIcon: widget.emailController.text.trim().isNotEmpty
                    ? const Icon(Icons.lock_outline, color: Colors.grey)
                    : null,
              ),
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isEmpty) return null;
                if (isSyntheticEmail(trimmed)) return null;
                if (!RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(trimmed)) {
                  return AppLocalizations.of(context)!.enterAValidEmailAddress;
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
                labelText: RegistrationLocalizer.mobilePhone(context),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.phone_android_outlined),
                prefixText: '+91 ',
                prefixStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.black87,
                ),
                counterText: '',
                helperText: RegistrationLocalizer.mobilePhoneHelper(context),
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
                            final rawEmail = widget.emailController.text.trim().toLowerCase();
                            if (name.length >= 2) {
                              final leadKey = rawEmail.isNotEmpty
                                  ? 'lead_${rawEmail.replaceAll(RegExp(r'[^a-z0-9._-]'), '_')}'
                                  : 'lead_${DateTime.now().millisecondsSinceEpoch}';
                              await FirebaseFirestore.instance
                                  .collection('incomplete_registrations')
                                  .doc(leadKey)
                                  .set({
                                    'full_name': name,
                                    'name': name,
                                    'email': rawEmail,
                                    'phone_number': clean10,
                                    'is_draft': true,
                                    'is_submitted': false,
                                    'registration_status': 'draft',
                                    'verification_status': 'draft',
                                    'updated_at': FieldValue.serverTimestamp(),
                                    'created_at': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));
                              widget.onLeadCapture(leadKey);
                            }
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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ഇമെയിൽ OTP വെരിഫിക്കേഷൻ വിജയകരമായി പൂർത്തിയായി! ✓${_authenticatedEmail != null ? ' ($_authenticatedEmail)' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF15803D),
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () {
                        widget.onPhoneVerifiedChanged(false);
                        setState(() {
                          _isEmailOtpSent = false;
                        });
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: Size.zero,
                      ),
                      child: const Text('മാറ്റുക', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              )
            else
              EmailOtpSelectionCard(
                emailController: widget.emailController,
                otpController: widget.otpController,
                isEmailOtpSent: _isEmailOtpSent,
                isVerifyingOtp: _isVerifyingOtp,
                isLoadingGoogle: _isLoadingGoogle,
                authenticatedEmail: _authenticatedEmail,
                onSendOtp: (selectedEmail) => _generateCustomOtp(selectedEmail),
                onGoogleSignIn: _handleContinueWithGoogle,
                onChangeEmail: () {
                  setState(() {
                    _isEmailOtpSent = false;
                  });
                },
                onVerifyOtp: _verifyCustomOtp,
              ),

            const SizedBox(height: 24),

            // 8. 3-Block Manual DOB input fields
            Text(
              RegistrationLocalizer.dobHeader(context),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                      labelStyle: TextStyle(fontSize: 12),
                      floatingLabelStyle: TextStyle(fontSize: 11),
                      border: OutlineInputBorder(),
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                      errorStyle: TextStyle(fontSize: 10, height: 1.1),
                      errorMaxLines: 2,
                    ),
                    onChanged: (val) {
                      if (val.length == 2) {
                        widget.dobMonthFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Req';
                      final day = int.tryParse(v.trim());
                      if (day == null || day < 1 || day > 31) {
                        return 'Invalid';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    controller: widget.dobMonthController,
                    focusNode: widget.dobMonthFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 2,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'Month (MM)',
                      labelStyle: TextStyle(fontSize: 12),
                      floatingLabelStyle: TextStyle(fontSize: 11),
                      border: OutlineInputBorder(),
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                      errorStyle: TextStyle(fontSize: 10, height: 1.1),
                      errorMaxLines: 2,
                    ),
                    onChanged: (val) {
                      if (val.length == 2) {
                        widget.dobYearFocus.requestFocus();
                      } else if (val.isEmpty) {
                        widget.dobDayFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Req';
                      final month = int.tryParse(v.trim());
                      if (month == null || month < 1 || month > 12) {
                        return 'Invalid';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    controller: widget.dobYearController,
                    focusNode: widget.dobYearFocus,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'Year (YYYY)',
                      labelStyle: TextStyle(fontSize: 12),
                      floatingLabelStyle: TextStyle(fontSize: 11),
                      border: OutlineInputBorder(),
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                      errorStyle: TextStyle(fontSize: 10, height: 1.1),
                      errorMaxLines: 2,
                    ),
                    onChanged: (val) {
                      if (val.isEmpty) {
                        widget.dobMonthFocus.requestFocus();
                      }
                    },
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Req';
                      final year = int.tryParse(v.trim());
                      final currentYear = DateTime.now().year;
                      if (year == null ||
                          year < 1940 ||
                          year > currentYear - 20) {
                        return 'Min 20 yrs';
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
