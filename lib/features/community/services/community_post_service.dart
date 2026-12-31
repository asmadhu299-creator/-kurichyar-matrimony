import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/public_contact_sanitizer.dart';
import '../models/community_post.dart';
import '../widgets/community_photo_uploader.dart';

/// Shared submission path for guest and signed-in Community screens.
class CommunityPostService {
  const CommunityPostService();

  Future<void> submit({
    required String category,
    required String title,
    required String body,
    required String venue,
    required String phone,
    required DateTime startAt,
    required DateTime endAt,
    required List<XFile> photos,
    String? tharavad,
  }) async {
    final posts = CommunityPost.collectionRef;
    final private = CommunityPost.privateRef;
    if (posts == null || private == null) {
      throw StateError('Firebase is not initialized');
    }
    final obituary = category == 'obituary';
    final doc = posts.doc();
    // Storage requires authentication. Guest sessions may use anonymous auth.
    if (obituary && photos.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
    final urls = photos.isEmpty
        ? <String>[]
        : await CommunityPhotoUploader.uploadPhotos(doc.id, photos);
    final safeTitle = PublicContactSanitizer.redact(title);
    final safeBody = PublicContactSanitizer.redact(body);
    final safeVenue = PublicContactSanitizer.redact(venue);
    final batch = FirebaseFirestore.instance.batch();
    batch.set(doc, {
      'category': category,
      'title': safeTitle,
      'body': safeBody,
      'venue': safeVenue,
      'photo_url': urls.isNotEmpty ? urls.first : '',
      'photo_urls': urls,
      'start_at': Timestamp.fromDate(startAt),
      'end_at': Timestamp.fromDate(endAt),
      if (obituary) 'tharavad': tharavad,
      'status': obituary ? 'approved' : 'pending',
      'is_pinned': false,
      'is_active': obituary,
      'created_at': FieldValue.serverTimestamp(),
    });
    batch.set(private.doc(doc.id), {
      'submitter_phone': phone,
      'created_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}
