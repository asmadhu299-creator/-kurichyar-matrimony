import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_storage_service.dart';

/// പ്രൊഫൈൽ ഫോട്ടോ മാറ്റാനും, പുതിയത് അപ്‌ലോഡ് ചെയ്യാനും,
/// നീക്കം ചെയ്യാനുമുള്ള ബോട്ടം ഷീറ്റ്
void showPhotoOptionsSheet(
  BuildContext context, {
  required VoidCallback onPhotoDeleted,
  Function(String photoUrl)? onPhotoUploaded,
  String? customUserId,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFFFDFBF7),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Wrap(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Text(
                'പ്രൊഫൈൽ ഫോട്ടോ മാറ്റുക',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F1E36),
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Color(0xFF0F1E36)),
              title: const Text('ഗ്യാലറിയിൽ നിന്ന് തിരഞ്ഞെടുക്കുക'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _pickAndUploadPhoto(
                  context,
                  source: ImageSource.gallery,
                  onPhotoUploaded: onPhotoUploaded,
                  customUserId: customUserId,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF0F1E36)),
              title: const Text('ക്യാമറ ഉപയോഗിച്ച് എടുക്കുക'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _pickAndUploadPhoto(
                  context,
                  source: ImageSource.camera,
                  onPhotoUploaded: onPhotoUploaded,
                  customUserId: customUserId,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text(
                'ഫോട്ടോ നീക്കം ചെയ്യുക (Delete)',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                onPhotoDeleted();
              },
            ),
          ],
        ),
      );
    },
  );
}

Future<void> _pickAndUploadPhoto(
  BuildContext context, {
  required ImageSource source,
  Function(String photoUrl)? onPhotoUploaded,
  String? customUserId,
}) async {
  try {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );

    if (picked == null) return;

    if (!context.mounted) return;

    // ലോഡിംഗ് ഇൻഡിക്കേറ്റർ
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => const Center(
        child: Card(
          color: Color(0xFFFDFBF7),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF0F1E36)),
                SizedBox(width: 16),
                Text(
                  'ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുന്നു...',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0F1E36)),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final userId = customUserId ??
        FirebaseAuth.instance.currentUser?.uid ??
        'user_${DateTime.now().millisecondsSinceEpoch}';

    String? uploadedUrl;
    final storageService = FirebaseStorageService();

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      uploadedUrl = await storageService.uploadProfilePhotoBytes(userId, bytes);
    } else {
      final file = File(picked.path);
      uploadedUrl = await storageService.uploadProfilePhoto(userId, file);
    }

    if (context.mounted) {
      Navigator.pop(context); // ലോഡിംഗ് ഡയലോഗ് ക്ലോസ് ചെയ്യുന്നു
    }

    final finalUrl = uploadedUrl ?? picked.path;
    onPhotoUploaded?.call(finalUrl);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('പ്രൊഫൈൽ ഫോട്ടോ വിജയകരമായി അപ്‌ഡേറ്റ് ചെയ്തു.'),
          backgroundColor: Color(0xFF0F1E36),
          duration: Duration(seconds: 2),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop(); // dismiss loading if open
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ഫോട്ടോ അപ്‌ലോഡ് പരാജയപ്പെട്ടു: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
