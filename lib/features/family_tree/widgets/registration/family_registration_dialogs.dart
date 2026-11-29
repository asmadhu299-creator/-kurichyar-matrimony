import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Modal sheets and dialogs for Family Registration
class FamilyRegistrationDialogs {
  /// Category mismatch warning dialog (Moiety conflict)
  static void showCategoryMismatchDialog(
      BuildContext context, String errorMessage) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Expanded(
              child: Text('വിവാഹപൊരുത്ത വിലക്ക്'),
            ),
          ],
        ),
        content: Text(
          '$errorMessage\n\nകുറിച്ച്യർ ആചാരപ്രകാരം cross-combination (അച്ഛൻ ബന്ധുവും അമ്മ പന്തിയും, അല്ലെങ്കിൽ അച്ഛൻ പന്തിയും അമ്മ ബന്ധുവും) വിവാഹബന്ധം മാത്രമേ അനുവദനീയമായിട്ടുള്ളൂ. ഒരേ വിഭാഗത്തിൽപ്പെട്ടവർ തമ്മിലുള്ള വിവാഹം (ബന്ധു-ബന്ധു അല്ലെങ്കിൽ പന്തി-പന്തി) അനുവദനീയമല്ല. ദയവായി തറവാടുകൾ പുനഃപരിശോധിക്കുക.',
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ശരി',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Image source picker bottom sheet
  static void showImagePickerModal(
    BuildContext context, {
    ValueChanged<ImageSource>? onSelectSource,
    VoidCallback? onPickGallery,
    VoidCallback? onPickCamera,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Text(
                  'പ്രൊഫൈൽ ഫോട്ടോ തിരഞ്ഞെടുക്കുക',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: RegistrationTheme.primaryNavy,
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: RegistrationTheme.primaryNavy.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      color: RegistrationTheme.primaryNavy),
                ),
                title: const Text('ക്യാമറ (Camera)',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  if (onPickCamera != null) {
                    onPickCamera();
                  } else {
                    onSelectSource?.call(ImageSource.camera);
                  }
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: RegistrationTheme.goldPrimary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded,
                      color: RegistrationTheme.primaryNavy),
                ),
                title: const Text('ഗ്യാലറി (Gallery)',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  if (onPickGallery != null) {
                    onPickGallery();
                  } else {
                    onSelectSource?.call(ImageSource.gallery);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  /// Free tier exhaustion payment confirmation dialog
  static Future<bool> showDummyPaymentDialog(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.payments_outlined,
                    color: RegistrationTheme.primaryNavy),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'രജിസ്ട്രേഷൻ ഫീസ്',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: RegistrationTheme.primaryNavy,
                    ),
                  ),
                ),
              ],
            ),
            content: const Text(
              'ഈ മാസത്തെ സൗജന്യ ക്വാട്ട പൂർത്തിയായി. കുടുംബമാല രജിസ്ട്രേഷൻ പൂർത്തിയാക്കാൻ ₹59 അടക്കേണ്ടതുണ്ട്.',
              style: TextStyle(color: RegistrationTheme.textDark, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('റദ്ദാക്കുക',
                    style: TextStyle(color: RegistrationTheme.textMuted)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RegistrationTheme.primaryNavy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('₹59 അടയ്ക്കുക (UPI)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ) ??
        false;
  }
}

