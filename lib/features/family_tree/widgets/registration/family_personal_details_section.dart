import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'family_section_card.dart';
import 'family_avatar_picker.dart';
import 'family_gender_toggle.dart';

/// Section 1: Personal Details & Account Credentials
class FamilyPersonalDetailsSection extends StatelessWidget {
  final VoidCallback onPickImage;
  final Uint8List? imageBytes;
  final String? networkPhotoUrl;
  final TextEditingController nameController;
  final TextEditingController nicknameController;
  final String selectedGender;
  final ValueChanged<String> onGenderChanged;
  final TextEditingController phoneController;
  final TextEditingController emailController;
  final TextEditingController houseController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool obscurePassword;
  final VoidCallback onToggleObscurePassword;
  final bool obscureConfirmPassword;
  final VoidCallback onToggleObscureConfirmPassword;

  const FamilyPersonalDetailsSection({
    super.key,
    required this.onPickImage,
    this.imageBytes,
    this.networkPhotoUrl,
    required this.nameController,
    required this.nicknameController,
    required this.selectedGender,
    required this.onGenderChanged,
    required this.phoneController,
    required this.emailController,
    required this.houseController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.obscurePassword,
    required this.onToggleObscurePassword,
    required this.obscureConfirmPassword,
    required this.onToggleObscureConfirmPassword,
  });

  @override
  Widget build(BuildContext context) {
    return FamilySectionCard(
      icon: Icons.person_rounded,
      title: 'വ്യക്തിഗത വിവരങ്ങൾ',
      subtitle: 'Personal Details & Profile Info',
      children: [
        FamilyAvatarPicker(
          onTap: onPickImage,
          imageBytes: imageBytes,
          networkPhotoUrl: networkPhotoUrl,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'പൂർണ്ണ നാമം',
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'പേര് നൽകുക' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: nicknameController,
          decoration: const InputDecoration(
            labelText: 'വിളിപ്പേര് (Nickname)',
            hintText: 'കുടുംബത്തിൽ അറിയപ്പെടുന്ന വിളിപ്പേര് (ഐച്ഛികം)',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 12),
        FamilyGenderToggle(
          selectedGender: selectedGender,
          onChanged: onGenderChanged,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'ഫോൺ നമ്പർ',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'ഫോൺ നമ്പർ നൽകുക' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'ഇമെയിൽ (Email)',
            hintText: 'user@example.com (ഐച്ഛികം)',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: houseController,
          decoration: const InputDecoration(
            labelText: 'വീട്ടുപേര്',
            prefixIcon: Icon(Icons.home_outlined),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'വീട്ടുപേര് നൽകുക' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: passwordController,
          obscureText: obscurePassword,
          decoration: InputDecoration(
            labelText: 'പാസ്വേർഡ്',
            hintText: 'പാസ്വേർഡ് നൽകുക',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(obscurePassword
                  ? Icons.visibility_off
                  : Icons.visibility),
              onPressed: onToggleObscurePassword,
            ),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) return 'പാസ്വേർഡ് നൽകേണ്ടതാണ്';
            if (val.length < 6) return 'കുറഞ്ഞത് 6 അക്ഷരങ്ങൾ വേണം';
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: confirmPasswordController,
          obscureText: obscureConfirmPassword,
          decoration: InputDecoration(
            labelText: 'പാസ്വേർഡ് സ്ഥിരീകരിക്കുക',
            hintText: 'പാസ്വേർഡ് വീണ്ടും നൽകുക',
            prefixIcon: const Icon(Icons.lock),
            suffixIcon: IconButton(
              icon: Icon(obscureConfirmPassword
                  ? Icons.visibility_off
                  : Icons.visibility),
              onPressed: onToggleObscureConfirmPassword,
            ),
          ),
          validator: (val) {
            if (val == null || val.isEmpty) return 'പാസ്വേർഡ് വീണ്ടും നൽകേണ്ടതാണ്';
            if (val != passwordController.text) return 'പാസ്വേർഡുകൾ ഒരേപോലെയല്ല';
            return null;
          },
        ),
      ],
    );
  }
}
