import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';
import '../../../core/localization/app_strings.dart';
import '../services/login_otp_helper.dart';

/// Phone verification code sign-in form with strict zero-mix text.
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
            labelText: AppStrings.of(context, 'phoneNumberLabel'),
            prefixIcon: const Icon(Icons.phone_android, color: Color(0xFF000080)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          validator: (v) => LoginOtpHelper.normalizeIndianPhone(v ?? '') == null
              ? AppStrings.of(context, 'enterValidPhone10')
              : null,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: isSendingOtp ? null : onSendOtp,
            icon: const Icon(Icons.send_rounded, size: 16),
            label: Text(AppStrings.of(context, isSendingOtp ? 'sendingCode' : (isOtpSent ? 'resendCode' : 'sendCode'))),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white),
          ),
        ),
        if (isOtpSent) ...[
          const SizedBox(height: 16),
          Text(AppStrings.of(context, 'enterCodePrompt'), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Center(child: Pinput(length: 6, controller: otpController, onCompleted: onVerifyOtp)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: isLoading ? null : () => onVerifyOtp(otpController.text),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700, foregroundColor: Colors.white),
            child: Text(AppStrings.of(context, 'verifyAndLogin')),
          ),
        ],
      ],
    );
  }
}
