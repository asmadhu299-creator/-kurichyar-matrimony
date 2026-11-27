import 'package:flutter/material.dart';

/// OTP Verification Card for User Family Tree Registration
class UserFamilyTreeOtpCard extends StatelessWidget {
  final bool isPhoneVerified;
  final TextEditingController phoneController;
  final TextEditingController otpController;
  final bool isSendingOtp;
  final bool isOtpSent;
  final bool isVerifyingOtp;
  final VoidCallback onSendOtp;
  final VoidCallback onVerifyOtp;

  const UserFamilyTreeOtpCard({
    super.key,
    required this.isPhoneVerified,
    required this.phoneController,
    required this.otpController,
    required this.isSendingOtp,
    required this.isOtpSent,
    required this.isVerifyingOtp,
    required this.onSendOtp,
    required this.onVerifyOtp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPhoneVerified
            ? const Color(0xFFF0FDF4)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPhoneVerified
              ? const Color(0xFF86EFAC)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isPhoneVerified
                    ? Icons.check_circle_rounded
                    : Icons.phone_android_rounded,
                color: isPhoneVerified
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF0F1E36),
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                isPhoneVerified
                    ? 'ഫോൺ വെരിഫിക്കേഷൻ വിജയിച്ചു'
                    : '1. ഫോൺ നമ്പർ & ഒടിപി വെരിഫിക്കേഷൻ',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: isPhoneVerified
                      ? const Color(0xFF15803D)
                      : const Color(0xFF0F1E36),
                ),
              ),
            ],
          ),
          if (!isPhoneVerified) ...[
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: '10 അക്ക മൊബൈൽ നമ്പർ',
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                foregroundColor: Colors.white,
              ),
              onPressed: isSendingOtp ? null : onSendOtp,
              child: isSendingOtp
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : Text(isOtpSent
                      ? 'ഒടിപി വീണ്ടും അയക്കുക (Resend)'
                      : 'ഒടിപി അയക്കുക (Send OTP)'),
            ),
            if (isOtpSent) ...[
              const SizedBox(height: 14),
              TextField(
                controller: otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'ലഭിച്ച ഒടിപി നൽകുക (ഉദാ: 123456)',
                  prefixIcon: Icon(Icons.pin_outlined),
                  counterText: '',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: isVerifyingOtp ? null : onVerifyOtp,
                child: isVerifyingOtp
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('വെരിഫൈ ചെയ്യുക (Verify OTP)'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

