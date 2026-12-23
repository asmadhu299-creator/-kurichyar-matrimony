import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/services/firebase_auth_service.dart';

/// Email/Phone + Password form section for LoginPage with strict zero-mix text.
class LoginPasswordForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool isLoading;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;

  const LoginPasswordForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.isLoading,
    required this.onToggleObscure,
    required this.onSubmit,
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
            labelText: AppStrings.of(context, 'phoneOrEmail'),
            hintText: AppStrings.of(context, 'phoneOrEmailHint'),
            prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF000080)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? AppStrings.of(context, 'enterPhoneOrEmail')
              : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: passwordController,
          obscureText: obscurePassword,
          decoration: InputDecoration(
            labelText: AppStrings.of(context, 'passwordLabel'),
            prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF000080)),
            suffixIcon: IconButton(
              icon: Icon(obscurePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: onToggleObscure,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          validator: (v) => (v == null || v.isEmpty)
              ? AppStrings.of(context, 'enterPassword')
              : null,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => FirebaseAuthService.showPasswordResetOptions(
              context,
              initialInput: emailController.text.trim(),
            ),
            icon: const Icon(Icons.lock_reset, size: 16),
            label: Text(AppStrings.of(context, 'forgotPassword')),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: isLoading ? null : onSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: isLoading
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(AppStrings.of(context, 'logInAction'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
