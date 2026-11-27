import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'profile_deletion_service.dart';

class AdminUserDeleteService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  /// അഡ്മിൻ പാനലിൽ നിന്ന് യൂസറെ പൂർണ്ണമായി ഡിലീറ്റ് ചെയ്യുമ്പോൾ ഫോട്ടോകളും ഡാറ്റയും കളക്ഷനുകളും നീക്കം ചെയ്യുന്നു
  static Future<bool> deleteUserCompletelyAndPhotos(String userId) async {
    try {
      if (userId.isEmpty) return false;
      debugPrint('[AdminUserDeleteService] Starting complete purge for: $userId');

      // 1. യൂസർ പബ്ലിക് ഹബ്ബിൽ അല്ലെങ്കിൽ പ്രൊഫൈലിൽ അപ്ലോഡ് ചെയ്ത ഫോട്ടോകളുടെ റെക്കോർഡുകൾ ഫയർസ്റ്റോറിൽ നിന്ന് ഡിലീറ്റ് ചെയ്യുക
      // 'posts', 'clan_feed_posts', 'tharavadu_stories' തുടങ്ങിയ കളക്ഷനുകൾ
      final postCollections = ['posts', 'clan_feed_posts', 'tharavadu_stories'];
      for (final col in postCollections) {
        try {
          // Check both 'userId' and 'user_id'
          final postsSnapshot1 = await _firestore
              .collection(col)
              .where('userId', isEqualTo: userId)
              .get();
          final postsSnapshot2 = await _firestore
              .collection(col)
              .where('user_id', isEqualTo: userId)
              .get();

          final allDocs = {...postsSnapshot1.docs, ...postsSnapshot2.docs};

          for (var doc in allDocs) {
            final data = doc.data();
            String? imageUrl = data['imageUrl'] ?? data['image_url'] ?? data['media_url'];
            if (imageUrl != null && imageUrl.isNotEmpty && imageUrl.startsWith('http')) {
              try {
                Reference photoRef = _storage.refFromURL(imageUrl);
                await photoRef.delete();
              } catch (e) {
                debugPrint('Error deleting image from storage: $e');
              }
            }
            await doc.reference.delete();
          }
        } catch (e) {
          debugPrint('Error deleting posts for $col: $e');
        }
      }

      // 2. മറ്റ് എല്ലാ യൂസർ കളക്ഷനുകളും ഡിലീറ്റ് ചെയ്യുക
      final List<String> collections = [
        'users',
        'profiles',
        'kurichiyar_profiles',
        'family_registrations',
        'agent_registrations',
        'ft_members',
        'admin_verifications',
        'registration_leads',
      ];

      for (String collectionName in collections) {
        try {
          final docRef = _firestore.collection(collectionName).doc(userId);
          final docSnap = await docRef.get();
          if (docSnap.exists) {
            final data = docSnap.data();
            // പ്രൊഫൈൽ ഫോട്ടോ സ്റ്റോറേജിൽ ഉണ്ടെങ്കിൽ അതും ഡിലീറ്റ് ചെയ്യാം
            final photoUrls = [
              data?['profileImage'],
              data?['photoUrl'],
              data?['photo_url'],
              data?['id_document_url'],
            ];

            for (final photoUrl in photoUrls) {
              if (photoUrl is String && photoUrl.isNotEmpty && photoUrl.startsWith('http')) {
                try {
                  Reference photoRef = _storage.refFromURL(photoUrl);
                  await photoRef.delete();
                } catch (_) {}
              }
            }

            await docRef.delete();
          }
        } catch (colErr) {
          debugPrint('Error deleting doc in $collectionName: $colErr');
        }
      }

      // 3. ഫയർബേസ് സ്റ്റോറേജ് ഡയറക്ടറി ക്ലീനപ്പ് (profile_photos / user documents)
      try {
        final profilePhotosRef = _storage.ref().child('profile_photos').child(userId);
        final listResult = await profilePhotosRef.listAll();
        for (final item in listResult.items) {
          await item.delete();
        }
      } catch (_) {}

      // 4. മെമ്മറി, ലോക്കൽ കാഷെ, ടൂംബ്സ്റ്റോൺ എന്നിവ ക്ലിയർ ചെയ്യുന്നു
      try {
        await ProfileDeletionService.instance.deleteProfilePermanently(userId);
      } catch (pErr) {
        debugPrint('[AdminUserDeleteService] ProfileDeletionService call warning: $pErr');
      }

      debugPrint('User $userId and all associated photos deleted successfully.');
      return true;
    } catch (e) {
      debugPrint('Error in complete deletion: $e');
      return false;
    }
  }
}
