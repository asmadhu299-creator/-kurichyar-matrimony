import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class AdminSupportUploadService {
  static const int maxBytes = 5 * 1024 * 1024;

  static Future<File> compress(File input) async {
    final dir = await getTemporaryDirectory();
    final out = path.join(dir.path, 'admin_support_${DateTime.now().microsecondsSinceEpoch}.jpg');
    final result = await FlutterImageCompress.compressAndGetFile(
      input.path, out, minWidth: 1280, minHeight: 1280, quality: 82,
    );
    final file = result == null ? input : File(result.path);
    if (await file.length() > maxBytes) {
      throw StateError('supportImageTooLarge');
    }
    return file;
  }

  static Future<String> upload({
    required String uid,
    required String messageId,
    required File file,
    required void Function(double) onProgress,
  }) async {
    final ref = FirebaseStorage.instance.ref('admin_support_chats/$uid/${messageId}_image.jpg');
    final task = ref.putFile(file, SettableMetadata(contentType: 'image/jpeg'));
    final sub = task.snapshotEvents.listen((event) {
      if (event.totalBytes > 0) onProgress(event.bytesTransferred / event.totalBytes);
    });
    try {
      await task;
      return await ref.getDownloadURL();
    } finally {
      await sub.cancel();
    }
  }
}
