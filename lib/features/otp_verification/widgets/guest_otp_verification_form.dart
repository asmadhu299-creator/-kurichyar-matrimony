import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pinput/pinput.dart';
import '../../../core/services/main_screen_access_guard.dart';
import '../services/otp_service.dart';

class GuestOtpVerificationForm extends StatefulWidget {
  const GuestOtpVerificationForm({super.key});

  @override
  State<GuestOtpVerificationForm> createState() =>
      _GuestOtpVerificationFormState();
}

class _GuestOtpVerificationFormState extends State<GuestOtpVerificationForm> {
  final _otpController = TextEditingController();
  bool _isVerifyingOtp = false;

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter the OTP.')));
      return;
    }

    setState(() => _isVerifyingOtp = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      String? userId = user?.uid;

      if (userId == null) {
        final prefs = await SharedPreferences.getInstance();
        userId = prefs.getString('pending_user_id');
      }

      await OtpService.instance.verifyOtpWithLookup(
        userId,
        otp,
        setLiveStatus: true,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('registration_submitted', false);

      final decision = await MainScreenAccessGuard.verifyAccess();
      if (!mounted) return;

      if (decision.isAllowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profile Verified Successfully! Transitioning to Home Screen...',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'OTP സ്ഥിരീകരിച്ചു. അഡ്മിൻ അപ്രൂവലിനും സമ്മത കാർഡിനും ശേഷം മെയിൻ സ്ക്രീൻ തുറക്കും.',
            ),
            backgroundColor: Colors.blue,
          ),
        );
        await MainScreenAccessGuard.redirectForDecision(
          context,
          decision.status,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Verification Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isVerifyingOtp = false);
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade700, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: Color(0xFFE65100),
                size: 22,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Account Pending Verification / അക്കൗണ്ട് പരിശോധനയിൽ',
                  style: TextStyle(
                    color: Color(0xFFE65100),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'നിങ്ങളുടെ അക്കൗണ്ട് അൺലോക്ക് ചെയ്യാൻ വാട്ട്‌സ്ആപ്പിൽ ലഭിച്ച OTP ടൈപ്പ് ചെയ്യുക.\nEnter the OTP provided by the agent/admin to unlock and transition to home screen.',
            style: TextStyle(
              color: Color(0xFF5D4037),
              fontSize: 12,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Pinput(
              controller: _otpController,
              length: 6,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z]')),
              ],
              defaultPinTheme: PinTheme(
                width: 44,
                height: 48,
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade700),
                ),
              ),
              focusedPinTheme: PinTheme(
                width: 46,
                height: 50,
                textStyle: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE65100), width: 2),
                ),
              ),
              onCompleted: (pin) {
                if (!_isVerifyingOtp) _verifyOtp();
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: _isVerifyingOtp ? null : _verifyOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE65100),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _isVerifyingOtp
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Verify OTP',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
