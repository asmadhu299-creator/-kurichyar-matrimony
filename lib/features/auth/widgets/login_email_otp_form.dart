import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';

/// Modular Email verification code form for LoginPage with strict zero-mix text.
class LoginEmailOtpForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController otpController;
  final bool isSendingOtp;
  final bool isOtpSent;
  final bool isLoading;
  final VoidCallback onSendOtp;
  final ValueChanged<String> onVerifyOtp;
  final VoidCallback onChangeEmail;

  const LoginEmailOtpForm({
    super.key,
    required this.emailController,
    required this.otpController,
    required this.isSendingOtp,
    required this.isOtpSent,
    required this.isLoading,
    required this.onSendOtp,
    required this.onVerifyOtp,
    required this.onChangeEmail,
  });

  @override
  Widget build(BuildContext context) {
    final btnStyle = ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
        controller: emailController,
        enabled: !isOtpSent && !isSendingOtp && !isLoading,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: AppStrings.of(context, 'emailAddress'),
          hintText: 'example@gmail.com',
          prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF000080)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return AppStrings.of(context, 'enterEmail');
          if (!v.contains('@') || !v.contains('.')) return AppStrings.of(context, 'enterValidEmail');
          return null;
        },
      ),
      const SizedBox(height: 12),
      if (!isOtpSent)
        ElevatedButton.icon(
          onPressed: (isSendingOtp || isLoading) ? null : onSendOtp,
          icon: isSendingOtp
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded),
          label: Text(AppStrings.of(context, isSendingOtp ? 'sendingCode' : 'sendCode')),
          style: btnStyle,
        )
      else ...[
        TextFormField(
          controller: otpController, enabled: !isLoading,
          keyboardType: TextInputType.number, maxLength: 6, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, letterSpacing: 6, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            labelText: AppStrings.of(context, 'codeLabel'),
            prefixIcon: const Icon(Icons.pin, color: Color(0xFF000080)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            counterText: '',
          ),
          onChanged: (val) { if (val.trim().length == 6) onVerifyOtp(val.trim()); },
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: isLoading ? null : () => onVerifyOtp(otpController.text.trim()),
          style: btnStyle,
          child: Text(AppStrings.of(context, isLoading ? 'verifyingCode' : 'verifyCode')),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8, runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: (isSendingOtp || isLoading) ? null : onSendOtp,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(AppStrings.of(context, 'resendCode')),
            ),
            TextButton.icon(
              onPressed: isLoading ? null : onChangeEmail,
              icon: const Icon(Icons.edit_rounded, size: 16),
              label: Text(AppStrings.of(context, 'changeEmail')),
            ),
          ],
        ),
      ],
    ]);
  }
}
