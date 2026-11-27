import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Reusable profile avatar photo selector with badge in Family Registration
class FamilyAvatarPicker extends StatelessWidget {
  final VoidCallback onTap;
  final Uint8List? imageBytes;
  final String? networkPhotoUrl;

  const FamilyAvatarPicker({
    super.key,
    required this.onTap,
    this.imageBytes,
    this.networkPhotoUrl,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasPhoto = imageBytes != null ||
        (networkPhotoUrl != null && networkPhotoUrl!.isNotEmpty);

    return Column(
      children: [
        Center(
          child: GestureDetector(
            onTap: onTap,
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasPhoto ? RegistrationTheme.goldGradient : null,
                    color: hasPhoto ? null : Colors.transparent,
                    border: hasPhoto
                        ? null
                        : Border.all(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.7),
                            width: 2.2,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: (hasPhoto ? RegistrationTheme.goldPrimary : const Color(0xFFDC2626))
                            .withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 46,
                    backgroundColor: const Color(0xFFF1F5F9),
                    backgroundImage: imageBytes != null
                        ? MemoryImage(imageBytes!)
                        : (networkPhotoUrl != null && networkPhotoUrl!.isNotEmpty
                            ? NetworkImage(networkPhotoUrl!) as ImageProvider
                            : null),
                    child: !hasPhoto
                        ? const Icon(
                            Icons.add_a_photo_outlined,
                            size: 32,
                            color: Color(0xFFDC2626),
                          )
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: hasPhoto
                          ? RegistrationTheme.navyGradient
                          : const LinearGradient(
                              colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                            ),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hasPhoto ? RegistrationTheme.goldPrimary : Colors.white,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(
                      hasPhoto ? Icons.edit_rounded : Icons.add_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: RegistrationTheme.primaryNavy,
              ),
              children: [
                const TextSpan(text: 'പ്രൊഫൈൽ ഫോട്ടോ ചേർക്കുക '),
                TextSpan(
                  text: hasPhoto ? '✓' : '* (നിർബന്ധം / Mandatory)',
                  style: TextStyle(
                    color: hasPhoto ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

