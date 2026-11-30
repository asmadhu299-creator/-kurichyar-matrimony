import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pinput/pinput.dart';
import '../services/registration_localizer.dart';

/// Modular, interactive Email Selector & OTP Verification Card for Registration.
/// Pure single-language rendering across Malayalam & English.
class EmailOtpSelectionCard extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController otpController;
  final bool isEmailOtpSent;
  final bool isVerifyingOtp;
  final bool isLoadingGoogle;
  final String? authenticatedEmail;
  final ValueChanged<String> onSendOtp;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onChangeEmail;
  final VoidCallback onVerifyOtp;

  const EmailOtpSelectionCard({
    super.key,
    required this.emailController,
    required this.otpController,
    required this.isEmailOtpSent,
    required this.isVerifyingOtp,
    required this.isLoadingGoogle,
    required this.authenticatedEmail,
    required this.onSendOtp,
    required this.onGoogleSignIn,
    required this.onChangeEmail,
    required this.onVerifyOtp,
  });

  @override
  Widget build(BuildContext context) {
    final cleanEmail = emailController.text.trim().toLowerCase();
    final hasValidEmail = cleanEmail.isNotEmpty && cleanEmail.contains('@') && !cleanEmail.endsWith('@auth.kurichiyar.com');

    if (!isEmailOtpSent) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              RegistrationLocalizer.emailVerificationHeader(context),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0A1128)),
            ),
            const SizedBox(height: 10),
            if (hasValidEmail) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.email, color: Color(0xFF1D4ED8), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        RegistrationLocalizer.selectedEmail(context, cleanEmail),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E40AF), fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => onSendOtp(cleanEmail),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(RegistrationLocalizer.sendOtpTo(context, cleanEmail)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A1128),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isLoadingGoogle ? null : onGoogleSignIn,
                    icon: isLoadingGoogle
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.account_circle, color: Color(0xFF0A1128)),
                    label: Text(RegistrationLocalizer.selectViaGoogle(context)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                if (hasValidEmail) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: onChangeEmail,
                    child: Text(RegistrationLocalizer.changeEdit(context)),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.mark_email_read, color: Color(0xFF16A34A), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  RegistrationLocalizer.otpSentTo(context, authenticatedEmail ?? cleanEmail),
                  style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              TextButton(
                onPressed: onChangeEmail,
                child: Text(
                  RegistrationLocalizer.change(context),
                  style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            RegistrationLocalizer.enterReceivedOtpMsg(context),
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF166534)),
          ),
          const SizedBox(height: 12),
          Center(
            child: Pinput(
              length: 6,
              controller: otpController,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z]'))],
              onCompleted: (_) => onVerifyOtp(),
              defaultPinTheme: PinTheme(
                width: 48,
                height: 48,
                textStyle: const TextStyle(fontSize: 20, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: isVerifyingOtp ? null : onVerifyOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isVerifyingOtp
                  ? RegistrationLocalizer.verifyingProgress(context)
                  : RegistrationLocalizer.verifyOtp(context),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => onSendOtp(authenticatedEmail ?? cleanEmail),
                icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF15803D)),
                label: Text(
                  RegistrationLocalizer.resend(context),
                  style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: onChangeEmail,
                icon: const Icon(Icons.edit_rounded, size: 16, color: Color(0xFF15803D)),
                label: Text(
                  RegistrationLocalizer.change(context),
                  style: const TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
