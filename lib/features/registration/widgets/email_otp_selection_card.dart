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
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: emailController,
      builder: (context, emailValue, _) {
        final cleanEmail = (authenticatedEmail ?? emailValue.text).trim().toLowerCase();
        final hasValidEmail = cleanEmail.isNotEmpty &&
            cleanEmail.contains('@') &&
            cleanEmail.contains('.') &&
            !cleanEmail.endsWith('@auth.kurichiyar.com');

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
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A1128),
                  ),
                ),
                const SizedBox(height: 12),

                // 1. Email input text field (shown if email is not pre-authenticated)
                if (authenticatedEmail == null || authenticatedEmail!.isEmpty) ...[
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: RegistrationLocalizer.emailLabel(context),
                      hintText: "ഉദാ: yourname@gmail.com",
                      prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF0A1128)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // 2. Selected email banner (if valid email present)
                if (hasValidEmail && (authenticatedEmail != null && authenticatedEmail!.isNotEmpty)) ...[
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E40AF),
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // 3. Primary Button: "ഈ ഇമെയിലിലേക്ക് ... ഒടിപി അയക്കുക" (Send OTP)
                ElevatedButton.icon(
                  onPressed: (isVerifyingOtp || isLoadingGoogle || !hasValidEmail)
                      ? null
                      : () => onSendOtp(cleanEmail),
                  icon: isVerifyingOtp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Flexible(
                    child: Text(
                      isVerifyingOtp
                          ? "ഒടിപി അയക്കുന്നു..."
                          : RegistrationLocalizer.sendOtpTo(context, hasValidEmail ? cleanEmail : '...'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A1128),
                    disabledBackgroundColor: const Color(0xFF94A3B8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 4. Google Sign-In Option
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: (isLoadingGoogle || isVerifyingOtp) ? null : onGoogleSignIn,
                        icon: isLoadingGoogle
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.account_circle, color: Color(0xFF0A1128)),
                        label: Text(
                          RegistrationLocalizer.selectViaGoogle(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    if (hasValidEmail && (authenticatedEmail != null && authenticatedEmail!.isNotEmpty)) ...[
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: onChangeEmail,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(RegistrationLocalizer.changeEdit(context)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        }

        // =====================================================================
        // OTP SENT STATE (Reveals 6-digit Pinput OTP boxes)
        // =====================================================================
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.mark_email_read, color: Color(0xFF16A34A), size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      RegistrationLocalizer.otpSentTo(context, authenticatedEmail ?? cleanEmail),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: onChangeEmail,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      RegistrationLocalizer.change(context),
                      style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                RegistrationLocalizer.enterReceivedOtpMsg(context),
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF166534)),
              ),
              const SizedBox(height: 14),

              // 6-digit Pinput OTP Boxes (FittedBox ensures 100% responsive scale on narrow screens)
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Pinput(
                    length: 6,
                    controller: otpController,
                    keyboardType: TextInputType.text,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z]')),
                    ],
                    onCompleted: (_) => onVerifyOtp(),
                    defaultPinTheme: PinTheme(
                      width: 44,
                      height: 48,
                      textStyle: const TextStyle(
                        fontSize: 19,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Verify OTP Button
              ElevatedButton(
                onPressed: isVerifyingOtp ? null : onVerifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  disabledBackgroundColor: const Color(0xFF86EFAC),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isVerifyingOtp
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            "പരിശോധിക്കുന്നു...",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      )
                    : Text(
                        RegistrationLocalizer.verifyOtp(context),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
              const SizedBox(height: 8),

              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: isVerifyingOtp
                        ? null
                        : () => onSendOtp(authenticatedEmail ?? cleanEmail),
                    icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF15803D)),
                    label: Text(
                      RegistrationLocalizer.resend(context),
                      style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onChangeEmail,
                    icon: const Icon(Icons.edit_rounded, size: 16, color: Color(0xFF15803D)),
                    label: Text(
                      RegistrationLocalizer.change(context),
                      style: const TextStyle(
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
