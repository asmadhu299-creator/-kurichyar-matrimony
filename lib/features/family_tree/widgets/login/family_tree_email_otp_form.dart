import 'package:flutter/material.dart';

/// Form component for Email OTP request and verification
class FamilyTreeEmailOtpForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController otpController;
  final bool isSendingOtp, isOtpSent, isLoading;
  final VoidCallback onSendOtp, onVerifyOtp, onChangeEmail;

  const FamilyTreeEmailOtpForm({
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
    if (!isOtpSent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'ഇമെയിൽ വിലാസം (Email Address)',
              prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF000080)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
            validator: (v) => (v == null || v.trim().isEmpty || !v.contains('@')) ? 'സാധുവായ ഇമെയിൽ നൽകുക' : null,
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: isSendingOtp ? null : onSendOtp,
            icon: isSendingOtp
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(isSendingOtp ? 'അയക്കുന്നു...' : 'ഇമെയിൽ OTP അയക്കുക'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${emailController.text.trim()} ലേക്ക് അയച്ച 6 അക്ക ഒടിപി നൽകുക:',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextFormField(
          controller: otpController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8),
          decoration: InputDecoration(
            labelText: '6 അക്ക ഇമെയിൽ ഒടിപി',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: isLoading ? null : onVerifyOtp,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: isLoading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('ലോഗിൻ ചെയ്യുക', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(onPressed: onChangeEmail, child: const Text('ഇമെയിൽ മാറ്റുക')),
            TextButton(onPressed: isSendingOtp ? null : onSendOtp, child: const Text('വീണ്ടും അയക്കുക')),
          ],
        ),
      ],
    );
  }
}
