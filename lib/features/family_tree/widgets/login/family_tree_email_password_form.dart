import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';

/// Form component for Email & Password login option
class FamilyTreeEmailPasswordForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool isLoading;
  final VoidCallback onToggleObscure;
  final VoidCallback onLogin;

  const FamilyTreeEmailPasswordForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.isLoading,
    required this.onToggleObscure,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: 'ഇമെയിൽ വിലാസം (Email Address)',
            prefixIcon:
                const Icon(Icons.email_outlined, color: Color(0xFF000080)),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.grey.shade50,
          ),
          validator: (v) => (v == null || v.trim().isEmpty || !v.contains('@'))
              ? 'സാധുവായ ഇമെയിൽ നൽകുക'
              : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: passwordController,
          obscureText: obscurePassword,
          decoration: InputDecoration(
            labelText: 'പാസ്‌വേഡ് (Password)',
            prefixIcon: const Icon(Icons.lock_outline_rounded,
                color: Color(0xFF000080)),
            suffixIcon: IconButton(
              icon: Icon(
                  obscurePassword ? Icons.visibility_off : Icons.visibility,
                  size: 20),
              onPressed: onToggleObscure,
            ),
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.grey.shade50,
          ),
          validator: (v) => v == null || v.isEmpty ? 'പാസ്‌വേഡ് നൽകുക' : null,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => FirebaseAuthService.showPasswordResetOptions(
              context,
              initialInput: emailController.text.trim(),
            ),
            child: const Text(
              'പാസ്‌വേഡ് മറന്നുപോയോ?',
              style: TextStyle(color: Color(0xFF000080), fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: isLoading ? null : onLogin,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('ലോഗിൻ ചെയ്യുക',
                  style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
