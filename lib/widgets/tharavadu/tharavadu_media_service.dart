import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:video_player/video_player.dart';
import '../../core/services/image_compression_service.dart';
import '../../core/services/app_image_picker.dart';

class TharavaduMediaService {
  static final TharavaduMediaService instance =
      TharavaduMediaService._internal();
  TharavaduMediaService._internal();

  final _picker = ImagePicker();
  final _storage = FirebaseStorage.instance;

  /// Pick an image from gallery
  Future<File?> pickImage() async {
    try {
      final picked = await AppImagePicker.pickFromGallery();
      if (picked != null) {
        return File(picked.path);
      }
    } catch (e) {
      debugPrint('[TharavaduMediaService] Error picking image: $e');
    }
    return null;
  }

  /// Pick a video from gallery with max 30-min validation
  Future<({File file, String durationStr})?> pickVideo({
    required BuildContext context,
  }) async {
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery);
      if (picked == null) return null;

      final file = File(picked.path);

      // Validate video length (max 30 seconds)
      try {
        final videoCtrl = VideoPlayerController.file(file);
        await videoCtrl.initialize();
        final dur = videoCtrl.value.duration;
        await videoCtrl.dispose();

        if (dur > const Duration(seconds: 30)) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'വീഡിയോ ദൈർഘ്യം പരമാവധി 30 സെക്കൻഡ് ആയിരിക്കണം (${dur.inSeconds} സെക്കൻഡ് കണ്ടെത്തി).',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return null;
        }

        final durStr = '${dur.inSeconds}s (Max 30s)';
        return (file: file, durationStr: durStr);
      } catch (e) {
        debugPrint('[TharavaduMediaService] Video duration init error: $e');
        return (file: file, durationStr: 'Video');
      }
    } catch (e) {
      debugPrint('[TharavaduMediaService] Error picking video: $e');
      return null;
    }
  }

  /// Upload bytes directly to Firebase Storage (feed_media / chat_media / status_media)
  Future<String?> uploadMediaBytes({
    required Uint8List bytes,
    required String fileExt,
    required String userId,
    String? bucket,
  }) async {
    try {
      final isImage = ['jpg', 'jpeg', 'png', 'webp', 'heic'].contains(fileExt.toLowerCase());
      final targetExt = isImage ? 'jpg' : fileExt;
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_$userId.$targetExt';
      Uint8List compressed = bytes;
      if (isImage) {
        compressed = await ImageCompressionService.compressImageBytes(bytes);
      }

      final folder = bucket ?? 'feed_media';
      final ref = _storage.ref().child('$folder/$fileName');
      final metadata = SettableMetadata(
        contentType: isImage ? 'image/jpeg' : (fileExt == 'mp4' ? 'video/mp4' : 'application/octet-stream'),
        cacheControl: 'public, max-age=3600',
      );

      final uploadTask = await ref.putData(compressed, metadata);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      debugPrint('[TharavaduMediaService] Overall upload error: $e');
      return null;
    }
  }

  /// Upload file to Firebase Storage (feed_media / chat_media / status_media)
  Future<String?> uploadMediaFile({
    required File file,
    required String userId,
    String? bucket,
  }) async {
    try {
      final fileExt = file.path.split('.').last.toLowerCase();
      final bytes = await file.readAsBytes();
      final url = await uploadMediaBytes(
        bytes: bytes,
        fileExt: fileExt,
        userId: userId,
        bucket: bucket,
      );
      return url ?? file.path;
    } catch (e) {
      debugPrint('[TharavaduMediaService] Overall upload error: $e');
      return file.path;
    }
  }
}
