import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Helper function to upload video files directly as File objects without loading full bytes into RAM.
/// Prevents memory choke and connection abort errors.
Future<String?> uploadLivenessVideo(String videoPath, String userId) async {
  final file = File(videoPath);
  if (!await file.exists()) {
    throw Exception("വീഡിയോ ഫയൽ ലഭ്യമായില്ല (Video file not found)");
  }

  final fileName =
      'liveness_${userId}_${DateTime.now().millisecondsSinceEpoch}.mp4';

  try {
    final ref = FirebaseStorage.instance
        .ref()
        .child('liveness_videos')
        .child(fileName);
    await ref.putFile(
      file,
      SettableMetadata(contentType: 'video/mp4'),
    );
    return await ref.getDownloadURL();
  } catch (storageErr) {
    debugPrint(
      '[STORAGE] liveness_videos upload error: $storageErr. Retrying verifications folder...',
    );
    final ref = FirebaseStorage.instance
        .ref()
        .child('verifications')
        .child(fileName);
    await ref.putFile(
      file,
      SettableMetadata(contentType: 'video/mp4'),
    );
    return await ref.getDownloadURL();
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
