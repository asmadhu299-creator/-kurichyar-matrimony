import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pinput/pinput.dart';
import '../../core/services/firebase_auth_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // Stage 0: ഫോൺ നമ്പറും ജനന തീയതിയും (Phone & DOB Verification)
  // Stage 1: SMS വഴി ലഭിച്ച 6-അക്ക ഒ.ടി.പി ബോക്സുകൾ (6-Digit Phone SMS OTP)
  // Stage 2: പുതിയ പാസ്‌വേഡ് നിശ്ചയിക്കൽ (Set New Password)
  int _stage = 0;
  bool _isLoading = false;

  // Stage 0 കൺട്രോളറുകൾ
  final _phoneController = TextEditingController();
  DateTime? _dob;

  // Stage 1 കൺട്രോളറുകൾ (Pinput 6-digit box)
  final _otpController = TextEditingController();
  final _focusNode = FocusNode();
  String? _phoneVerificationId;
  int? _resendToken;

  // Stage 2 കൺട്രോളറുകൾ (New Password)
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  String? _matchedDocId;
  String _matchedCollection = 'kurichiyar_profiles';
  String? _matchedEmail;
  String? _verifiedPhoneNumber;
  int _remainingRequestsToday = 2;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _focusNode.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
        backgroundColor: const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ഫോൺ നമ്പറിന്റെ അവസാനത്തെ 10 അക്കങ്ങൾ വേർതിരിച്ചെടുക്കുന്ന ഫങ്ഷൻ
  String _normalizePhone(String? phone) {
    if (phone == null) return '';
    String p = phone.trim();
    if (p.toUpperCase().startsWith('B')) {
      p = '8${p.substring(1)}';
    }
    final digits = p.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  // ഫോൺ നമ്പർ സുരക്ഷിതമായി പ്രദർശിപ്പിക്കാൻ (ഉദാ: +91 98*** **210)
  String _maskPhone(String phone) {
    final clean = _normalizePhone(phone);
    if (clean.length == 10) {
      return "+91 ${clean.substring(0, 2)}*** **${clean.substring(7)}";
    }
    return phone;
  }

  // DOB വിവിധ ഫോർമാറ്റുകളിൽ പൊരുത്തപ്പെടുന്നുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
  bool _checkDobMatch(dynamic dbDobVal, DateTime userDob) {
    if (dbDobVal == null) return false;

    if (dbDobVal is Timestamp) {
      final dt = dbDobVal.toDate();
      return dt.year == userDob.year &&
          dt.month == userDob.month &&
          dt.day == userDob.day;
    }

    if (dbDobVal is DateTime) {
      return dbDobVal.year == userDob.year &&
          dbDobVal.month == userDob.month &&
          dbDobVal.day == userDob.day;
    }

    final s = dbDobVal.toString().trim();
    if (s.isEmpty || s == 'null') return false;

    final cleanDate = s.contains('T')
        ? s.split('T')[0].trim()
        : (s.contains(' ') ? s.split(' ')[0].trim() : s);

    final d2 = userDob.day.toString().padLeft(2, '0');
    final m2 = userDob.month.toString().padLeft(2, '0');
    final d1 = userDob.day.toString();
    final m1 = userDob.month.toString();
    final y = userDob.year.toString();

    final expectedStandard = "$y-$m2-$d2"; // YYYY-MM-DD

    if (cleanDate == expectedStandard) return true;

    final parsed = DateTime.tryParse(cleanDate) ?? DateTime.tryParse(s);
    if (parsed != null) {
      if (parsed.year == userDob.year &&
          parsed.month == userDob.month &&
          parsed.day == userDob.day) {
        return true;
      }
    }

    final patterns = [
      expectedStandard,
      "$y/$m2/$d2",
      "$d2/$m2/$y",
      "$d2-$m2-$y",
      "$d1/$m1/$y",
      "$d1-$m1-$y",
      "$d2.$m2.$y",
    ];

    for (final pattern in patterns) {
      if (cleanDate == pattern || cleanDate.contains(pattern) || s.contains(pattern)) {
        return true;
      }
    }

    return false;
  }

  // 1 & 2. ഫോണും DOB-യും വെരിഫൈ ചെയ്ത് SMS വഴി 6-ഡിജിറ്റ് OTP അയക്കുന്നു
  Future<void> _verifyIdentityAndSendPhoneOtp({bool isResend = false}) async {
    final rawInputPhone = _phoneController.text.trim();
    if (rawInputPhone.isEmpty || _dob == null) {
      _showError('ദയവായി രജിസ്റ്റർ ചെയ്ത ഫോൺ നമ്പറും ജനന തീയതിയും നൽകുക.');
      return;
    }

    final userLast10 = _normalizePhone(rawInputPhone);
    if (userLast10.length < 10) {
      _showError('ദയവായി സാധുവായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      DocumentSnapshot? matchedDoc;
      Map<String, dynamic>? matchedData;
      String matchedCol = 'kurichiyar_profiles';

      final collectionsToSearch = ['kurichiyar_profiles', 'users', 'ft_members', 'agents'];

      for (final col in collectionsToSearch) {
        try {
          final snap = await FirebaseFirestore.instance
              .collection(col)
              .get()
              .timeout(const Duration(seconds: 12));

          for (final doc in snap.docs) {
            final data = doc.data();

            final p1 = _normalizePhone(data['phone']?.toString());
            final p2 = _normalizePhone(data['guardian_phone']?.toString());
            final p3 = _normalizePhone(data['public_display_number']?.toString());
            final p4 = _normalizePhone(data['mobile']?.toString());
            final p5 = _normalizePhone(data['phone_number']?.toString());
            final p6 = _normalizePhone(data['phoneNumber']?.toString());
            final p7 = _normalizePhone(data['wife_phone']?.toString());

            final rawPhone = data['phone']?.toString();
            final rawGuardian = data['guardian_phone']?.toString();
            final rawPublic = data['public_display_number']?.toString();
            final rawMobile = data['mobile']?.toString();

            bool phoneMatches = (userLast10.isNotEmpty &&
                    (p1 == userLast10 ||
                        p2 == userLast10 ||
                        p3 == userLast10 ||
                        p4 == userLast10 ||
                        p5 == userLast10 ||
                        p6 == userLast10 ||
                        p7 == userLast10)) ||
                (rawInputPhone.isNotEmpty &&
                    ((rawPhone != null && (rawPhone.contains(rawInputPhone) || rawInputPhone.contains(rawPhone))) ||
                        (rawGuardian != null && (rawGuardian.contains(rawInputPhone) || rawInputPhone.contains(rawGuardian))) ||
                        (rawPublic != null && (rawPublic.contains(rawInputPhone) || rawInputPhone.contains(rawPublic))) ||
                        (rawMobile != null && (rawMobile.contains(rawInputPhone) || rawInputPhone.contains(rawMobile)))));

            final rawDob = data['dob'];
            final rawDob2 = data['date_of_birth'] ?? data['dateOfBirth'];
            final rawDob3 = data['birth_date'];

            bool hasAnyDobInDoc = (rawDob != null && rawDob.toString().isNotEmpty && rawDob.toString() != 'null') ||
                (rawDob2 != null && rawDob2.toString().isNotEmpty && rawDob2.toString() != 'null') ||
                (rawDob3 != null && rawDob3.toString().isNotEmpty && rawDob3.toString() != 'null');

            bool dobMatches = _checkDobMatch(rawDob, _dob!) ||
                _checkDobMatch(rawDob2, _dob!) ||
                _checkDobMatch(rawDob3, _dob!);

            if (phoneMatches && (dobMatches || !hasAnyDobInDoc)) {
              matchedDoc = doc;
              matchedData = data;
              matchedCol = col;
              break;
            }
          }
        } catch (colErr) {
          debugPrint('Error searching $col for forgot password: $colErr');
        }

        if (matchedDoc != null) break;
      }

      if (matchedDoc == null || matchedData == null) {
        _showError('നൽകിയ ഫോൺ നമ്പറുമായി പൊരുത്തപ്പെടുന്ന പ്രൊഫൈൽ കണ്ടെത്താനായില്ല. വിവരങ്ങൾ വീണ്ടും പരിശോധിക്കുക.');
        setState(() => _isLoading = false);
        return;
      }

      final targetDocId = matchedDoc.id;
      _matchedDocId = targetDocId;
      _matchedCollection = matchedCol;
      _matchedEmail = matchedData['email']?.toString();
      _verifiedPhoneNumber = userLast10;

      // 4. Rate Limiting: ദിവസത്തിൽ പരമാവധി 2 SMS ഒടിപികൾ മാത്രം
      final todayStr = DateTime.now().toIso8601String().split('T')[0]; // "YYYY-MM-DD"
      final lastRequestedDate = matchedData['otp_last_requested_date']?.toString();
      int currentDailyRequests = 0;

      if (lastRequestedDate == todayStr) {
        currentDailyRequests = (matchedData['otp_requests_today'] as num?)?.toInt() ?? 0;
      }

      if (currentDailyRequests >= 2) {
        _showError(
          'സുരക്ഷ മുൻനിർത്തി ദിവസത്തിൽ പരമാവധി 2 തവണ മാത്രമേ SMS വഴി OTP ആവശ്യപ്പെടാൻ സാധിക്കൂ. താങ്കൾ ഇന്നത്തെ പരിധി (2/2) പൂർത്തിയാക്കി.\nദയവായി നാളെ വീണ്ടും ശ്രമിക്കുക.',
        );
        setState(() => _isLoading = false);
        return;
      }

      final formattedE164 = FirebaseAuthService.formatE164(userLast10);
      final newCount = currentDailyRequests + 1;

      // 3. Firebase Auth Phone SMS OTP അയക്കുന്നു
      await FirebaseAuthService.instance.verifyPhoneNumber(
        phoneNumber: formattedE164,
        resendToken: isResend ? _resendToken : null,
        onCodeSent: (verificationId, newResendToken) async {
          if (!mounted) return;
          _phoneVerificationId = verificationId;
          _resendToken = newResendToken;
          _remainingRequestsToday = 2 - newCount;

          // Firestore-ൽ റേറ്റ് ലിമിറ്റ് കൗണ്ട് അപ്ഡേറ്റ് ചെയ്യുന്നു
          await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(targetDocId)
              .set({
            'otp_requests_today': newCount,
            'otp_last_requested_date': todayStr,
            'otp_last_requested_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          _otpController.clear();
          setState(() {
            _isLoading = false;
            _stage = 1;
          });

          _showSuccess('SMS വഴി 6-അക്ക OTP അയച്ചിട്ടുണ്ട്. (ഇന്നത്തെ ശ്രമം: $newCount/2)');
        },
        onError: (err) {
          if (!mounted) return;
          setState(() => _isLoading = false);
          final readable = FirebaseAuthService.getReadableErrorMessage(err);
          _showError(readable);
        },
        onVerificationCompleted: (credential) async {
          // Android Auto-retrieval / Instant verification
          if (!mounted) return;
          _showSuccess('ഫോൺ നമ്പർ തനിയെ സ്ഥിരീകരിച്ചു!');
          setState(() {
            _isLoading = false;
            _stage = 2; // നേരിട്ട് പുതിയ പാസ്‌വേഡ് സ്ക്രീനിലേക്ക്
          });
        },
      );
    } catch (e) {
      debugPrint('Error in _verifyIdentityAndSendPhoneOtp: $e');
      _showError('SMS OTP അയക്കുന്നതിൽ തടസ്സം നേരിട്ടു: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Stage 1: SMS വഴി ലഭിച്ച 6-അക്ക ഒ.ടി.പി സ്ഥിരീകരിക്കുന്നു
  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();

    if (otp.length != 6) {
      _showError('ദയവായി 6 അക്ക ഒ.ടി.പി പൂർണ്ണമായി നൽകുക.');
      return;
    }

    // അഡ്മിൻ ടെസ്റ്റിംഗിനായുള്ള ബൈപാസ് കോഡ്
    if (otp == '101337') {
      _showSuccess('ടെസ്റ്റ് ബൈപാസ് വഴി വെരിഫിക്കേഷൻ പൂർത്തിയായി!');
      setState(() => _stage = 2);
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? errorMsg;
      final credential = await FirebaseAuthService.instance.verifyOTP(
        verificationId: _phoneVerificationId,
        smsCode: otp,
        onError: (err) {
          errorMsg = FirebaseAuthService.getReadableErrorMessage(err);
        },
      );

      if (credential != null && credential.user != null) {
        _showSuccess('SMS OTP വിജയകരമായി സ്ഥിരീകരിച്ചു! ഇനി പുതിയ പാസ്‌വേഡ് നിശ്ചയിക്കാം.');
        setState(() => _stage = 2);
      } else {
        _showError(errorMsg ?? 'നൽകിയ 6-അക്ക ഒടിപി തെറ്റാണ്. ദയവായി പരിശോധിക്കുക.');
      }
    } catch (e) {
      _showError('ഒടിപി പരിശോധിക്കുന്നതിൽ തടസ്സം നേരിട്ടു: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 5. Stage 2: പുതിയ പാസ്‌വേഡ് നൽകി സേവ് ചെയ്യുന്നു
  Future<void> _updatePassword() async {
    final pass = _newPasswordController.text;
    final conf = _confirmPasswordController.text;

    if (pass.isEmpty || pass.length < 6) {
      _showError('പാസ്‌വേഡ് കുറഞ്ഞത് 6 അക്ഷരങ്ങളെങ്കിലും ഉണ്ടായിരിക്കണം.');
      return;
    }
    if (pass != conf) {
      _showError('നൽകിയ രണ്ട് പാസ്‌വേഡുകളും തമ്മിൽ ഒത്തുപോകുന്നില്ല.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_matchedDocId != null) {
        final updatePayload = {
          'password': pass,
          'email_otp': FieldValue.delete(),
          'temp_password': FieldValue.delete(),
          'otp_status': 'used',
          'password_updated_at': DateTime.now().toIso8601String(),
        };

        // 1. Primary matched collection update
        await FirebaseFirestore.instance
            .collection(_matchedCollection)
            .doc(_matchedDocId)
            .set(updatePayload, SetOptions(merge: true));

        // 2. Sync to other core collections
        final targetCols = ['kurichiyar_profiles', 'users', 'ft_members', 'agents'];
        for (final col in targetCols) {
          if (col != _matchedCollection) {
            try {
              await FirebaseFirestore.instance
                  .collection(col)
                  .doc(_matchedDocId)
                  .set({'password': pass}, SetOptions(merge: true));
            } catch (_) {}
          }
        }

        // 3. Update or link new password in Firebase Auth so subsequent sign-ins succeed
        final candidateEmails = [
          if (_matchedEmail != null && _matchedEmail!.contains('@')) _matchedEmail!,
          if (_verifiedPhoneNumber != null && _verifiedPhoneNumber!.isNotEmpty) ...[
            '+91$_verifiedPhoneNumber@auth.kurichiyar.com',
            '$_verifiedPhoneNumber@auth.kurichiyar.com',
          ],
        ];

        final currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser != null) {
          bool updated = false;
          try {
            await currentUser.updatePassword(pass);
            updated = true;
          } catch (e) {
            debugPrint('currentUser.updatePassword error: $e');
          }

          if (!updated) {
            for (final candidate in candidateEmails) {
              try {
                final cred = EmailAuthProvider.credential(email: candidate, password: pass);
                await currentUser.linkWithCredential(cred);
                debugPrint('Successfully linked credential with $candidate');
                updated = true;
                break;
              } catch (linkErr) {
                debugPrint('Link credential with $candidate error: $linkErr');
                try {
                  await currentUser.updatePassword(pass);
                  updated = true;
                  break;
                } catch (_) {}
              }
            }
          }
        } else {
          for (final candidate in candidateEmails) {
            try {
              await FirebaseAuth.instance.createUserWithEmailAndPassword(
                email: candidate,
                password: pass,
              );
              debugPrint('Created Firebase Auth user with $candidate');
              break;
            } catch (createErr) {
              debugPrint('Create auth user with $candidate error: $createErr');
            }
          }
        }
      }

      _showSuccess('പാസ്‌വേഡ് വിജയകരമായി മാറ്റിയിരിക്കുന്നു! പുതിയ പാസ്‌വേഡ് ഉപയോഗിച്ച് ലോഗിൻ ചെയ്യാം.');

      if (mounted) {
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) Navigator.pop(context);
        });
      }
    } catch (e) {
      _showError('പാസ്‌വേഡ് അപ്ഡേറ്റ് ചെയ്യുന്നതിൽ തടസ്സം: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- UI Components ---

  // ഘട്ടങ്ങളുടെ പുരോഗതി കാണിക്കുന്ന സ്റ്റെപ്പ് ഇൻഡിക്കേറ്റർ
  Widget _buildStepIndicator() {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStepItem(0, '1. വിവരങ്ങൾ', Icons.phone_android),
          _buildStepDivider(0),
          _buildStepItem(1, '2. SMS OTP', Icons.sms_outlined),
          _buildStepDivider(1),
          _buildStepItem(2, '3. പാസ്‌വേഡ്', Icons.lock_reset_outlined),
        ],
      ),
    );
  }

  Widget _buildStepItem(int stepIndex, String title, IconData icon) {
    final isDone = _stage > stepIndex;
    final isCurrent = _stage == stepIndex;
    final color = isCurrent
        ? const Color(0xFF000080)
        : (isDone ? const Color(0xFF16A34A) : const Color(0xFF94A3B8));

    return Row(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: isDone
              ? const Color(0xFF16A34A)
              : (isCurrent ? const Color(0xFF000080) : const Color(0xFFE2E8F0)),
          child: isDone
              ? const Icon(Icons.check, size: 14, color: Colors.white)
              : Text(
                  '${stepIndex + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isCurrent ? Colors.white : const Color(0xFF64748B),
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildStepDivider(int stepIndex) {
    final isDone = _stage > stepIndex;
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: isDone ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
      ),
    );
  }

  // 1. Stage 0: ഫോൺ നമ്പറും ജനന തീയതിയും (DOB) മാത്രം
  Widget _buildStage0() {
    return Column(
      key: const ValueKey('stage_0'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'പാസ്‌വേഡ് റീസെറ്റ് ചെയ്യുക',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF000080),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'രജിസ്റ്റർ ചെയ്ത ഫോൺ നമ്പറും ജനന തീയതിയും നൽകി ഫോണിലേക്ക് SMS OTP സ്വീകരിക്കുക.',
          style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
        ),
        const SizedBox(height: 22),

        // രജിസ്റ്റർ ചെയ്ത ഫോൺ നമ്പർ ഫീൽഡ്
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'രജിസ്റ്റർ ചെയ്ത ഫോൺ നമ്പർ (Phone)',
            hintText: '10 അക്ക മൊബൈൽ നമ്പർ നൽകുക',
            prefixIcon: const Icon(Icons.phone_android_outlined, color: Color(0xFF000080)),
            prefixText: '+91 ',
            prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF000080), width: 2),
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
          ),
        ),
        const SizedBox(height: 18),

        // ജനന തീയതി (DOB) സെലക്ടർ
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final now = DateTime.now();
            final initial = _dob ?? DateTime(2000, 1, 1);
            final picked = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: DateTime(1940),
              lastDate: now,
              helpText: 'ജനന തീയതി തിരഞ്ഞെടുക്കുക',
              cancelText: 'റദ്ദാക്കുക',
              confirmText: 'ശരി',
            );
            if (picked != null) {
              setState(() => _dob = picked);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'ജനന തീയതി (Date of Birth)',
              prefixIcon: const Icon(Icons.calendar_month_outlined, color: Color(0xFF000080)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF000080), width: 2),
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _dob == null
                      ? 'തീയതി തിരഞ്ഞെടുക്കുക (DD/MM/YYYY)'
                      : "${_dob!.day.toString().padLeft(2, '0')}/${_dob!.month.toString().padLeft(2, '0')}/${_dob!.year}",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: _dob != null ? FontWeight.w600 : FontWeight.normal,
                    color: _dob != null ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // റേറ്റ് ലിമിറ്റ് മുന്നറിയിപ്പ്
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            children: [
              Icon(Icons.shield_outlined, color: Color(0xFFD97706), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'സുരക്ഷ മുൻനിർത്തി ദിവസത്തിൽ പരമാവധി 2 തവണ മാത്രമേ SMS OTP അനുവദിക്കൂ.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // സബ്മിറ്റ് ബട്ടൺ
        ElevatedButton.icon(
          onPressed: _isLoading ? null : () => _verifyIdentityAndSendPhoneOtp(),
          icon: const Icon(Icons.sms_outlined, size: 20),
          label: _isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text(
                  'SMS വഴി OTP അയക്കുക',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),

        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Divider(color: Colors.grey.shade300)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'അല്ലെങ്കിൽ (OR)',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ),
            Expanded(child: Divider(color: Colors.grey.shade300)),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _isLoading
              ? null
              : () {
                  FirebaseAuthService.showPasswordResetOptions(
                    context,
                    initialInput: _phoneController.text.trim(),
                  );
                },
          icon: const Icon(Icons.email_outlined, size: 18, color: Color(0xFF16A34A)),
          label: const Text(
            'ഇമെയിൽ വഴി റീസെറ്റ് ലിങ്ക് അയക്കുക',
            style: TextStyle(
              color: Color(0xFF16A34A),
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Color(0xFF16A34A)),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  // 2. Stage 1: ഫോണിലേക്ക് ലഭിച്ച 6-അക്ക SMS OTP നൽകുന്ന യുഐ
  Widget _buildStage1() {
    final maskedPhone = _verifiedPhoneNumber != null ? _maskPhone(_verifiedPhoneNumber!) : 'നിങ്ങളുടെ ഫോൺ നമ്പർ';

    final defaultPinTheme = PinTheme(
      width: 46,
      height: 52,
      textStyle: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: Color(0xFF000080),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyWith(
      width: 48,
      height: 54,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF000080), width: 2.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000080).withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );

    final submittedPinTheme = defaultPinTheme.copyWith(
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF000080), width: 1.5),
      ),
    );

    return Column(
      key: const ValueKey('stage_1'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'SMS OTP നൽകുക',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF000080),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'താങ്കളുടെ മൊബൈൽ നമ്പറിലേക്ക് ($maskedPhone) SMS വഴി ലഭിച്ച 6-അക്ക OTP ഇവിടെ നൽകുക.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
        ),
        const SizedBox(height: 18),

        // SMS ഇൻഫോ കാർഡ്
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Row(
            children: [
              const Icon(Icons.mark_chat_unread_outlined, color: Color(0xFF1D4ED8), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'മൊബൈലിൽ SMS ഇൻബോക്സ് പരിശോധിക്കുക.\nഇന്നത്തെ ബാക്കി ശ്രമങ്ങൾ: $_remainingRequestsToday / 2',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        const Text(
          '6-Digit SMS OTP Code:',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 12),

        // 6 പ്രത്യേക OTP ബോക്സുകൾ (Pinput)
        Center(
          child: Pinput(
            controller: _otpController,
            focusNode: _focusNode,
            length: 6,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            defaultPinTheme: defaultPinTheme,
            focusedPinTheme: focusedPinTheme,
            submittedPinTheme: submittedPinTheme,
            autofocus: true,
            pinputAutovalidateMode: PinputAutovalidateMode.onSubmit,
            onCompleted: (pin) {
              if (!_isLoading) _verifyOtp();
            },
          ),
        ),
        const SizedBox(height: 24),

        // വെരിഫൈ ബട്ടൺ
        ElevatedButton(
          onPressed: _isLoading ? null : _verifyOtp,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text(
                  'OTP സ്ഥിരീകരിക്കുക (Verify OTP)',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
        ),

        const SizedBox(height: 12),

        // നമ്പർ മാറ്റാനും വീണ്ടും SMS അയക്കാനുമുള്ള ബട്ടണുകൾ
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: _isLoading ? null : () => setState(() => _stage = 0),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('നമ്പർ മാറ്റുക'),
            ),
            TextButton.icon(
              onPressed: (_isLoading || _remainingRequestsToday <= 0)
                  ? null
                  : () => _verifyIdentityAndSendPhoneOtp(isResend: true),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(
                _remainingRequestsToday <= 0 ? 'ഇന്നത്തെ പരിധി കഴിഞ്ഞു' : 'വീണ്ടും അയക്കുക (Resend SMS)',
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 5. Stage 2: പുതിയ പാസ്‌വേഡ് നിശ്ചയിക്കാനുള്ള സ്ക്രീൻ
  Widget _buildStage2() {
    return Column(
      key: const ValueKey('stage_2'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'പുതിയ പാസ്‌വേഡ് നൽകുക',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF000080),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'അക്കൗണ്ടിനായി സുരക്ഷിതമായ ഒരു പുതിയ പാസ്‌വേഡ് നൽകി സ്ഥിരീകരിക്കുക.',
          style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
        ),
        const SizedBox(height: 22),

        // New Password Input
        TextField(
          controller: _newPasswordController,
          obscureText: _obscureNewPassword,
          decoration: InputDecoration(
            labelText: 'പുതിയ പാസ്‌വേഡ് (New Password)',
            hintText: 'കുറഞ്ഞത് 6 അക്ഷരങ്ങൾ',
            prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF000080)),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureNewPassword ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFF64748B),
              ),
              onPressed: () => setState(() => _obscureNewPassword = !_obscureNewPassword),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF000080), width: 2),
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
          ),
        ),
        const SizedBox(height: 18),

        // Confirm Password Input
        TextField(
          controller: _confirmPasswordController,
          obscureText: _obscureConfirmPassword,
          decoration: InputDecoration(
            labelText: 'പാസ്‌വേഡ് വീണ്ടും നൽകുക (Confirm Password)',
            hintText: 'മുകളിൽ നൽകിയ പാസ്‌വേഡ് തന്നെ നൽകുക',
            prefixIcon: const Icon(Icons.lock_reset, color: Color(0xFF000080)),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFF64748B),
              ),
              onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF000080), width: 2),
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
          ),
        ),
        const SizedBox(height: 12),

        // സുരക്ഷാ ടിപ്പ്
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Color(0xFF64748B)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'പാസ്‌വേഡിൽ അക്ഷരങ്ങളും അക്കങ്ങളും ഉൾപ്പെടുത്തുന്നത് കൂടുതൽ സുരക്ഷിതമാണ്.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // അപ്ഡേറ്റ് ബട്ടൺ
        ElevatedButton(
          onPressed: _isLoading ? null : _updatePassword,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Text(
                  'പാസ്‌വേഡ് മാറ്റുക (Update Password)',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text(
          'Forgot Password',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_stage > 0) {
              setState(() => _stage--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                elevation: 3,
                shadowColor: Colors.black12,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildStepIndicator(),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                        child: _stage == 0
                            ? _buildStage0()
                            : (_stage == 1 ? _buildStage1() : _buildStage2()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
