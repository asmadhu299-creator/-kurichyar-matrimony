import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/story_model.dart';
import '../services/notification_manager.dart';
import '../services/notification_recipient_guard.dart';
import '../services/public_contact_sanitizer.dart';

class EphemeralStoryService {
  static final EphemeralStoryService instance = EphemeralStoryService._();
  EphemeralStoryService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Fetch active story feed aggregated by author
  Future<List<AuthorStoryTray>> fetchStoryFeed() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null || userId.isEmpty) {
        return [];
      }

      final now = Timestamp.now();

      // കാലാവധി കഴിയാത്ത (Active) സ്റ്റോറികൾ മാത്രം എടുക്കുന്നു
      final snapshot = await _firestore
          .collection('stories')
          .where('expires_at', isGreaterThan: now)
          .orderBy('expires_at', descending: true)
          .get();

      final List<Map<String, dynamic>> rawStories = [];

      for (final doc in snapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;

        // പ്രൈവസി ഫിൽട്ടറിംഗ്
        final privacyType = data['privacy_type'] ?? 'public';
        final List<dynamic> whitelist = data['privacy_whitelist'] ?? [];
        final List<dynamic> blacklist = data['privacy_blacklist'] ?? [];

        if (privacyType == 'excluded' && blacklist.contains(userId)) {
          continue;
        }
        if (privacyType == 'close_circle' &&
            !whitelist.contains(userId) &&
            data['user_id'] != userId) {
          continue;
        }

        // Timestamp-നെ ISO String-ലേക്ക് മാറ്റുന്നു
        if (data['created_at'] is Timestamp) {
          data['created_at'] =
              (data['created_at'] as Timestamp).toDate().toIso8601String();
        }
        if (data['expires_at'] is Timestamp) {
          data['expires_at'] =
              (data['expires_at'] as Timestamp).toDate().toIso8601String();
        }

        rawStories.add(data);
      }

      // Author അടിസ്ഥാനത്തിൽ ഗ്രൂപ്പ് ചെയ്യുന്നു
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (final story in rawStories) {
        final authorId = story['user_id'] as String? ?? 'unknown';
        grouped.putIfAbsent(authorId, () => []).add(story);
      }

      final List<AuthorStoryTray> trays = [];
      for (final entry in grouped.entries) {
        // ഓതറുടെ പ്രൊഫൈൽ വിവരങ്ങൾ എടുക്കുന്നു
        final authorDoc = await _firestore
            .collection('kurichiyar_profiles')
            .doc(entry.key)
            .get();
        final authorData = authorDoc.data() ?? {};

        trays.add(
          AuthorStoryTray.fromMap({
            'author_id': entry.key,
            'author_name':
                authorData['name'] ?? authorData['full_name'] ?? 'അംഗം',
            'author_avatar':
                authorData['photo_url'] ?? authorData['avatar_url'] ?? '',
            'stories': entry.value,
          }),
        );
      }

      return trays;
    } catch (e) {
      debugPrint('[EphemeralStoryService] error fetching story feed: $e');
      return [];
    }
  }

  /// Record story view (idempotent)
  Future<void> recordStoryView(String storyId, {bool ghostMode = false}) async {
    final viewerId = _auth.currentUser?.uid;
    if (viewerId == null || viewerId.isEmpty) return;

    try {
      final docId = '${storyId}_$viewerId';
      await _firestore.collection('story_views').doc(docId).set({
        'story_id': storyId,
        'viewer_id': viewerId,
        'is_ghost_mode': ghostMode,
        'viewed_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[EphemeralStoryService] view log error: $e');
    }
  }

  /// Submit interaction (Poll vote, reaction, countdown RSVP, chain response)
  Future<void> submitInteraction({
    required String storyId,
    required String interactionType,
    required Map<String, dynamic> payload,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null || userId.isEmpty) return;

    try {
      await _firestore.collection('story_interactions').add({
        'story_id': storyId,
        'user_id': userId,
        'interaction_type': interactionType,
        'payload': payload,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[EphemeralStoryService] interaction submit error: $e');
    }
  }

  /// Immediately burn/purge view_once story upon completion or dismissal
  Future<void> burnViewOnceStory(String storyId) async {
    try {
      await _firestore.collection('stories').doc(storyId).delete();
      debugPrint('[EphemeralStoryService] burned view_once story: $storyId');
    } catch (e) {
      debugPrint('[EphemeralStoryService] burn story error: $e');
    }
  }

  /// Publish new story
  Future<bool> publishStory({
    required StoryType storyType,
    required List<String> mediaUrls,
    String? mediaType,
    List<int>? mediaDurationsMs,
    String? caption,
    Map<String, dynamic>? metadata,
    String? targetRoute,
    PrivacyType privacyType = PrivacyType.public,
    List<String>? privacyWhitelist,
    List<String>? privacyBlacklist,
    DateTime? expiresAt,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null || userId.isEmpty) {
      throw Exception(
        'User is not authenticated (userId is null). Please log in to publish.',
      );
    }

    try {
      String typeToStr(StoryType t) {
        switch (t) {
          case StoryType.beforeAfter:
            return 'before_after';
          case StoryType.countdown:
            return 'countdown';
          case StoryType.poll:
            return 'poll';
          case StoryType.chainRoot:
            return 'chain_root';
          case StoryType.viewOnce:
            return 'view_once';
          case StoryType.bioCard:
            return 'bio_card';
          case StoryType.audioWave:
            return 'audio_wave';
          default:
            return 'standard';
        }
      }

      String privacyToStr(PrivacyType p) {
        switch (p) {
          case PrivacyType.contactsOnly:
            return 'contacts_only';
          case PrivacyType.closeCircle:
            return 'close_circle';
          case PrivacyType.excluded:
            return 'excluded';
          case PrivacyType.geoFenced:
            return 'geo_fenced';
          default:
            return 'public';
        }
      }

      // Fetch user profile first to get maternal clan ID for insertion and FCM
      final profileDoc =
          await _firestore.collection('kurichiyar_profiles').doc(userId).get();
      final profileRes = profileDoc.data();
      final maternalClanId =
          profileRes != null ? profileRes['mother_tharavadu'] : null;

      final payloadMetadata = Map<String, dynamic>.from(metadata ?? {});
      payloadMetadata['media_type'] = mediaType ?? 'image';
      if (maternalClanId != null) {
        payloadMetadata['maternal_clan_id'] = maternalClanId;
      }

      final expirationDateTime =
          expiresAt ?? DateTime.now().add(const Duration(hours: 24));

      final payload = <String, dynamic>{
        'user_id': userId,
        'story_type': typeToStr(storyType),
        'media_urls': mediaUrls,
        'media_durations_ms': mediaDurationsMs ?? [5000],
        'metadata': payloadMetadata,
        'privacy_type': privacyToStr(privacyType),
        'created_at': FieldValue.serverTimestamp(),
        'expires_at': Timestamp.fromDate(expirationDateTime.toUtc()),
      };

      if (caption != null) payload['caption'] = PublicContactSanitizer.redact(caption);
      if (targetRoute != null) payload['target_route'] = targetRoute;
      if (privacyWhitelist != null) {
        payload['privacy_whitelist'] = privacyWhitelist;
      }
      if (privacyBlacklist != null) {
        payload['privacy_blacklist'] = privacyBlacklist;
      }

      debugPrint('SUBMITTED STORY PAYLOAD: $payload');

      // Insert story into Firestore
      await _firestore.collection('stories').add(payload);

      // Trigger FCM push notification to maternal Tharavadu members
      try {
        if (profileRes != null && maternalClanId != null) {
          final userName =
              profileRes['name'] ?? profileRes['full_name'] ?? 'അംഗം';

          final clanMembersSnapshot = await _firestore
              .collection('kurichiyar_profiles')
              .where('mother_tharavadu', isEqualTo: maternalClanId)
              .get();

          final tokens = <String>[];
          for (final doc in clanMembersSnapshot.docs) {
            if (await NotificationRecipientGuard.isSelfNotification(
              actorUid: userId,
              recipientUid: doc.id,
              recipientProfile: doc.data(),
            )) {
              continue;
            }
            final token = doc.data()['fcm_token']?.toString() ?? '';
            if (token.isNotEmpty) tokens.add(token);
          }

          if (tokens.isNotEmpty) {
            await NotificationManager.instance.sendPush(
              tokens: tokens,
              title: 'New Status',
              body: '$userName പുതിയൊരു സ്റ്റാറ്റസ് പങ്കുവെച്ചു!',
              data: const {
                'type': 'kym_ch_tharavadu_status',
                'channel_id': 'kym_ch_tharavadu_status',
              },
              actorUid: userId,
            );
          }
        }
      } catch (e) {
        debugPrint('FCM status trigger error: $e');
      }

      return true;
    } catch (e) {
      debugPrint('[EphemeralStoryService] publish story error: $e');
      rethrow;
    }
  }
}
