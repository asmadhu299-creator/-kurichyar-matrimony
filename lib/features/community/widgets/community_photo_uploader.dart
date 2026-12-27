import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Picks optional photos and uploads them to Firebase Storage `community_posts/`.
class CommunityPhotoUploader {
  CommunityPhotoUploader._();

  static Future<List<XFile>> pickPhotos() async {
    try {
      return await ImagePicker().pickMultiImage(
        imageQuality: 78,
        maxWidth: 1400,
      );
    } catch (_) {
      return const [];
    }
  }

  static Future<List<String>> uploadPhotos(
    String postId,
    List<XFile> files,
  ) async {
    final urls = <String>[];
    for (var i = 0; i < files.length; i++) {
      final bytes = await files[i].readAsBytes();
      final ref = FirebaseStorage.instance
          .ref()
          .child('community_posts')
          .child(postId)
          .child('$i.jpg');
      await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      urls.add(await ref.getDownloadURL());
    }
    return urls;
  }
}
