import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';
import '../services/login_otp_helper.dart';

/// Phone OTP sign-in form section for LoginPage.
class LoginPhoneOtpForm extends StatelessWidget {
  final TextEditingController phoneController;
  final TextEditingController otpController;
  final bool isSendingOtp;
  final bool isOtpSent;
  final bool isLoading;
  final VoidCallback onSendOtp;
  final ValueChanged<String> onVerifyOtp;

  const LoginPhoneOtpForm({
    super.key,
    required this.phoneController,
    required this.otpController,
    required this.isSendingOtp,
    required this.isOtpSent,
    required this.isLoading,
    required this.onSendOtp,
    required this.onVerifyOtp,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'Phone Number (+91)',
            prefixIcon: const Icon(Icons.phone_android, color: Color(0xFF000080)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          validator: (v) => LoginOtpHelper.normalizeIndianPhone(v ?? '') == null
              ? 'ശരിയായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക'
              : null,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: isSendingOtp ? null : onSendOtp,
            icon: const Icon(Icons.send_rounded, size: 16),
            label: Text(isSendingOtp ? 'അയക്കുന്നു...' : (isOtpSent ? 'വീണ്ടും അയക്കുക' : 'ഒടിപി അയക്കുക')),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white),
          ),
        ),
        if (isOtpSent) ...[
          const SizedBox(height: 16),
          const Text('6 അക്ക ഒടിപി ഇവിടെ നൽകുക:', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Center(child: Pinput(length: 6, controller: otpController, onCompleted: onVerifyOtp)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: isLoading ? null : () => onVerifyOtp(otpController.text),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
            child: const Text('ഒടിപി വെരിഫൈ ചെയ്തു ലോഗിൻ ചെയ്യുക'),
          ),
        ],
      ],
    );
  }
}
