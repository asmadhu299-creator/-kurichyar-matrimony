import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Helper function to upload video files safely across Web and Mobile.
Future<String?> uploadLivenessVideo(String videoPath, String userId) async {
  final cleanUserId = userId.trim().isNotEmpty ? userId.trim() : 'guest';
  final fileName =
      'liveness_${cleanUserId}_${DateTime.now().millisecondsSinceEpoch}.mp4';

  try {
    final ref = FirebaseStorage.instance
        .ref()
        .child('liveness_videos')
        .child(fileName);

    if (kIsWeb) {
      final bytes = await XFile(videoPath).readAsBytes();
      await ref.putData(bytes, SettableMetadata(contentType: 'video/mp4'));
    } else {
      final file = File(videoPath);
      if (await file.exists()) {
        await ref.putFile(file, SettableMetadata(contentType: 'video/mp4'));
      } else {
        final bytes = await XFile(videoPath).readAsBytes();
        await ref.putData(bytes, SettableMetadata(contentType: 'video/mp4'));
      }
    }
    return await ref.getDownloadURL();
  } catch (storageErr) {
    debugPrint(
      '[STORAGE] liveness_videos upload error: $storageErr. Retrying verifications folder...',
    );
    try {
      final ref = FirebaseStorage.instance
          .ref()
          .child('verifications')
          .child(fileName);

      if (kIsWeb) {
        final bytes = await XFile(videoPath).readAsBytes();
        await ref.putData(bytes, SettableMetadata(contentType: 'video/mp4'));
      } else {
        final file = File(videoPath);
        if (await file.exists()) {
          await ref.putFile(file, SettableMetadata(contentType: 'video/mp4'));
        } else {
          final bytes = await XFile(videoPath).readAsBytes();
          await ref.putData(bytes, SettableMetadata(contentType: 'video/mp4'));
        }
      }
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('[STORAGE] verifications retry error: $e');
      rethrow;
    }
  }
}

/// Helper function for flexible profile updates to Firestore.
Future<void> updateFlexibleProfile({
  required String table,
  required String userId,
  required Map<String, dynamic> payload,
  String idColumn = 'id',
}) async {
  if (userId.isEmpty || payload.isEmpty) return;

  try {
    await FirebaseFirestore.instance
        .collection(table)
        .doc(userId)
        .set(payload, SetOptions(merge: true));
  } catch (e) {
    debugPrint('[FIREBASE_FLEX] Error updating profile in $table: $e');
  }
}
