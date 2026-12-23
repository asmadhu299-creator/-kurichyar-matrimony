import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class TharavaduGroupUploadService {
  static const maxVideoBytes = 25 * 1024 * 1024;
  static const maxDocumentBytes = 10 * 1024 * 1024;

  static Future<File> compressImage(File source) async {
    final dir = await getTemporaryDirectory();
    final target = p.join(dir.path, 'group_${DateTime.now().microsecondsSinceEpoch}.jpg');
    final result = await FlutterImageCompress.compressAndGetFile(
      source.path, target, minWidth: 1280, minHeight: 1280, quality: 82,
    );
    return result == null ? source : File(result.path);
  }

  static Future<String> upload({
    required String slug,
    required String type,
    required String messageId,
    required File file,
    required void Function(double) onProgress,
    String? fileName,
    int? durationSec,
  }) async {
    final size = await file.length();
    if (type == 'video' && size > maxVideoBytes) {
      throw StateError('വീഡിയോ 25 MB-ൽ താഴെയായിരിക്കണം.');
    }
    if (type == 'document' && size > maxDocumentBytes) {
      throw StateError('രേഖ 10 MB-ൽ താഴെയായിരിക്കണം.');
    }
    if (type == 'audio' && (durationSec ?? 0) > 180) {
      throw StateError('വോയ്സ് നോട്ട് പരമാവധി 3 മിനിറ്റ് മാത്രമാണ്.');
    }
    final safeName = (fileName ?? p.basename(file.path))
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final ref = FirebaseStorage.instance.ref(
      'tharavadu_groups/$slug/$type/${messageId}_$safeName',
    );
    final task = ref.putFile(file);
    final subscription = task.snapshotEvents.listen((event) {
      if (event.totalBytes > 0) onProgress(event.bytesTransferred / event.totalBytes);
    });
    try { await task; } finally { await subscription.cancel(); }
    return ref.getDownloadURL();
  }
}
