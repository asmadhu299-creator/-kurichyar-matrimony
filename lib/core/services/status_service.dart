import 'dart:async';
import 'package:flutter/painting.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/models.dart';
import '../utils/mock_data.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'local_cache_service.dart';
import 'profile_approval_filter_helper.dart';
import 'image_compression_service.dart';

class StatusService extends ChangeNotifier {
  static final StatusService instance = StatusService._();
  StatusService._();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseStorage get _storage => FirebaseStorage.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _statusSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _storiesSubscription;

  List<StatusPost> _activeStatuses = [];
  List<StatusPost> get activeStatuses => _activeStatuses;
  List<StatusPost> get cachedStatuses => _activeStatuses;

  String? lastFetchError;
  int rowsFetched = 0;
  List<String> mappingErrors = [];
  int storiesLoadedCount = 0;
  bool isFetching = false;

  void addStatusLocally(StatusPost newStory) {
    _activeStatuses.removeWhere((s) => s.id == newStory.id);
    _activeStatuses.insert(0, newStory);
    MockData().statusPosts.removeWhere((s) => s.id == newStory.id);
    MockData().statusPosts.insert(0, newStory);
    notifyListeners();
    debugPrint('[StatusService] Prepending new status locally: ${newStory.id}');
  }

  Future<List<Map<String, dynamic>>> fetchActiveTharavaduTray() async {
    try {
      final snap = await _firestore
          .collection('tharavadus')
          .limit(20)
          .get();
      return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    } catch (e) {
      debugPrint('Error fetching active tharavadu tray: $e');
      return [];
    }
  }

  Future<bool> uploadTharavaduStatus({
    required File file,
    required String userId,
    required String userName,
    required String tharavadName,
    String mediaType = 'image',
    String? caption,
  }) async {
    try {
      final extension = file.path.split('.').last;
      final fileName =
          'status_${userId}_${DateTime.now().millisecondsSinceEpoch}.$extension';

      final ref = _storage.ref().child('status_media').child(fileName);
      await ref.putFile(file);
      final mediaUrl = await ref.getDownloadURL();

      final docRef = await _firestore.collection('tharavadu_statuses').add({
        'user_id': userId,
        'user_name': userName,
        'tharavad_name': tharavadName,
        'media_url': mediaUrl,
        'media_type': mediaType,
        'caption': caption ?? '',
        'created_at': FieldValue.serverTimestamp(),
      });

      // Also mirror to statuses collection
      await _firestore.collection('statuses').doc(docRef.id).set({
        'creator_id': userId,
        'creator_name': userName,
        'creator_tharavadu': tharavadName,
        'media_url': mediaUrl,
        'feed_photo_url': mediaUrl,
        'post_type': mediaType,
        'status_type': mediaType,
        'content': caption ?? '',
        'text_content': caption ?? '',
        'created_at': FieldValue.serverTimestamp(),
        'likes': <String>[],
        'views': <Map<String, dynamic>>[],
      });

      await fetchStatuses();
      return true;
    } catch (e) {
      debugPrint('Error uploading tharavadu status: $e');
      return false;
    }
  }

  void subscribeToStatuses() {
    if (_statusSubscription != null) return;

    _statusSubscription = _firestore
        .collection('statuses')
        .orderBy('created_at', descending: true)
        .limit(30)
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.removed) {
          final deletedId = change.doc.id;
          _activeStatuses.removeWhere((s) => s.id == deletedId);
          MockData().removeStatusPost(deletedId);
          MockData().removeTharavadStory(deletedId);
          notifyListeners();
          debugPrint('[StatusService Realtime] Deleted status: $deletedId');
        } else if (change.type == DocumentChangeType.added) {
          try {
            final data = change.doc.data();
            if (data != null) {
              data['id'] = change.doc.id;
              final post = StatusPost.fromMap(data);
              addStatusLocally(post);
            }
          } catch (_) {}
        }
      }
    }, onError: (e) {
      debugPrint('[StatusService] statuses stream error: $e');
    });

    _storiesSubscription = _firestore
        .collection('stories')
        .orderBy('created_at', descending: true)
        .limit(30)
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.removed) {
          final deletedId = change.doc.id;
          _activeStatuses.removeWhere((s) => s.id == deletedId);
          MockData().removeStatusPost(deletedId);
          MockData().removeTharavadStory(deletedId);
          notifyListeners();
        }
      }
    }, onError: (e) {
      debugPrint('[StatusService] stories stream error: $e');
    });

    fetchStatuses();
  }

  void _logDiagnostic(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  Future<void> fetchStatuses() async {
    isFetching = true;
    lastFetchError = null;
    mappingErrors = [];
    notifyListeners();

    try {
      List<dynamic> rawRows = [];
      final existingIds = <String>{};

      void addRows(String collectionName, List<dynamic> rows) {
        if (kDebugMode) {
          debugPrint('DEBUG RAW STATUS COUNT ($collectionName): ${rows.length}');
        }
        for (final row in rows) {
          final id = row['id']?.toString();
          if (id != null && !existingIds.contains(id)) {
            existingIds.add(id);
            rawRows.add(row);
          } else if (id == null) {
            rawRows.add(row);
          }
        }
      }

      // 1. statuses collection
      try {
        final snap = await _firestore
            .collection('statuses')
            .orderBy('created_at', descending: true)
            .limit(25)
            .get();
        final rows = snap.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();
        addRows('statuses', rows);
      } catch (e) {
        _logDiagnostic('[DIAGNOSTIC] statuses query error: $e');
      }

      // 2. stories collection
      try {
        final snap = await _firestore
            .collection('stories')
            .orderBy('created_at', descending: true)
            .limit(25)
            .get();
        final rows = snap.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();
        addRows('stories', rows);
      } catch (e) {
        _logDiagnostic('[DIAGNOSTIC] stories query error: $e');
      }

      // 3. tharavad_stories collection
      try {
        final snap = await _firestore
            .collection('tharavad_stories')
            .orderBy('created_at', descending: true)
            .limit(20)
            .get();
        final rows = snap.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();
        addRows('tharavad_stories', rows);
      } catch (e) {
        _logDiagnostic('[DIAGNOSTIC] tharavad_stories query error: $e');
      }

      // 4. tharavadu_statuses collection
      try {
        final snap = await _firestore
            .collection('tharavadu_statuses')
            .orderBy('created_at', descending: true)
            .limit(20)
            .get();
        final rows = snap.docs.map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        }).toList();
        addRows('tharavadu_statuses', rows);
      } catch (e) {
        _logDiagnostic('[DIAGNOSTIC] tharavadu_statuses query error: $e');
      }

      rowsFetched = rawRows.length;
      if (kDebugMode) {
        debugPrint('DEBUG RAW STATUS COUNT (TOTAL COMBINED): $rowsFetched');
      }

      final list = <StatusPost>[];
      for (int i = 0; i < rawRows.length; i++) {
        try {
          final jsonMap = Map<String, dynamic>.from(rawRows[i]);
          final post = StatusPost.fromMap(jsonMap);
          list.add(post);
        } catch (e) {
          final errStr = "Error parsing field in item #$i: $e";
          _logDiagnostic('[DIAGNOSTIC] $errStr');
          mappingErrors.add(errStr);
        }
      }

      // Enrich from kurichiyar_profiles
      try {
        final creatorIds = list
            .where((p) => p.creatorId.isNotEmpty)
            .map((p) => p.creatorId)
            .toSet()
            .toList();

        if (creatorIds.isNotEmpty) {
          for (final chunk in _chunkList(creatorIds, 10)) {
            try {
              final kpSnap = await _firestore
                  .collection('kurichiyar_profiles')
                  .where(FieldPath.documentId, whereIn: chunk)
                  .get();

              final Map<String, Map<String, dynamic>> profileMap = {
                for (var doc in kpSnap.docs) doc.id: doc.data(),
              };

              for (int i = 0; i < list.length; i++) {
                final p = list[i];
                final prof = profileMap[p.creatorId];
                if (prof != null) {
                  final resolvedName = (prof['full_name'] != null &&
                          prof['full_name'].toString().isNotEmpty)
                      ? prof['full_name'].toString()
                      : p.creatorName;
                  final resolvedPhoto = (prof['photo_url'] != null &&
                          prof['photo_url'].toString().isNotEmpty)
                      ? prof['photo_url'].toString()
                      : p.creatorPhotoUrl;
                  final resolvedTharavadu =
                      prof['mother_tharavadu']?.toString() ??
                          p.creatorTharavadu;

                  list[i] = p.copyWith(
                    creatorName: resolvedName,
                    creatorPhotoUrl: resolvedPhoto,
                    creatorTharavadu: resolvedTharavadu,
                  );
                }
              }
            } catch (e) {
              _logDiagnostic('[DIAGNOSTIC] kurichiyar_profiles chunk error: $e');
            }
          }
        }
      } catch (e) {
        _logDiagnostic('[DIAGNOSTIC] Author profile enrichment batch error: $e');
      }

      // Anti-stale filtering against persistent deleted blacklist and unapproved authors
      final deletedIds = LocalCacheService.instance.getDeletedStatusIds();
      final activeList = list.where((p) {
        if (deletedIds.contains(p.id)) return false;
        if (p.creatorId.isNotEmpty && LocalCacheService.instance.isProfileDeleted(p.creatorId)) {
          return false;
        }
        return true;
      }).toList();

      _activeStatuses = activeList;
      storiesLoadedCount = activeList.length;
      if (kDebugMode) {
        debugPrint('DEBUG MAPPED STATUS POSTS COUNT: $storiesLoadedCount');
      }

      MockData().updateStatusPosts(activeList);

      // Update disk cache
      try {
        await LocalCacheService.instance.cacheStatuses(
          activeList.map((p) => p.toMap()).toList(),
        );
      } catch (e) {
        debugPrint('[StatusService] Error caching active statuses to disk: $e');
      }
    } catch (e) {
      lastFetchError = e.toString();
      _logDiagnostic('[DIAGNOSTIC] Error fetching active statuses: $e');
    } finally {
      isFetching = false;
      notifyListeners();
    }
  }

  List<List<T>> _chunkList<T>(List<T> list, int chunkSize) {
    List<List<T>> chunks = [];
    for (var i = 0; i < list.length; i += chunkSize) {
      chunks.add(list.sublist(
        i,
        i + chunkSize > list.length ? list.length : i + chunkSize,
      ));
    }
    return chunks;
  }

  Future<String?> _uploadFileIfNeeded(
    String? localPath,
    String bucket,
    String prefix,
  ) async {
    if (localPath == null || localPath.isEmpty) return null;
    if (localPath.startsWith('http')) return localPath;

    try {
      final file = File(localPath);
      if (!file.existsSync()) {
        return localPath;
      }

      final fileSizeInBytes = await file.length();
      final fileSizeInMb = fileSizeInBytes / (1024 * 1024);
      debugPrint(
        'Attempting to upload file to Firebase Storage "$bucket". Size: ${fileSizeInMb.toStringAsFixed(2)} MB',
      );

      final extension = localPath.split('.').last.toLowerCase();
      File uploadFile = file;
      if (['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        uploadFile = await ImageCompressionService.compressImageFile(file);
      }
      final fileName =
          '${prefix}_${DateTime.now().millisecondsSinceEpoch}.$extension';
      final ref = _storage.ref().child(bucket).child(fileName);
      await ref.putFile(uploadFile);
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('Failed to upload file to storage: $e');
      return localPath;
    }
  }

  Future<void> createStatus(StatusPost post) async {
    try {
      addStatusLocally(post);

      String? photoUrl = await _uploadFileIfNeeded(
        post.feedPhotoUrl,
        'status_media',
        'status_photo',
      );
      String? videoUrl = await _uploadFileIfNeeded(
        post.videoUrl,
        'status_media',
        'status_video',
      );
      String? audioUrl = await _uploadFileIfNeeded(
        post.feedAudioUrl,
        'status_media',
        'status_audio',
      );

      final updatedPost = post.copyWith(
        feedPhotoUrl: photoUrl,
        videoUrl: videoUrl,
        feedAudioUrl: audioUrl,
      );
      addStatusLocally(updatedPost);

      final data = {
        'id': updatedPost.id,
        'creator_id': updatedPost.creatorId,
        'clan_id': updatedPost.clanId,
        'creator_name': updatedPost.creatorName,
        'creator_photo_url': updatedPost.creatorPhotoUrl,
        'creator_tharavadu': updatedPost.creatorTharavadu,
        'text_content': updatedPost.content,
        'content': updatedPost.content,
        'media_url': updatedPost.postType == PostType.photo
            ? updatedPost.feedPhotoUrl
            : (updatedPost.postType == PostType.video
                ? updatedPost.videoUrl
                : updatedPost.feedAudioUrl),
        'feed_photo_url': updatedPost.feedPhotoUrl,
        'video_url': updatedPost.videoUrl,
        'feed_audio_url': updatedPost.feedAudioUrl,
        'video_duration': updatedPost.videoDuration,
        'status_type': updatedPost.postType.name,
        'post_type': updatedPost.postType.name,
        'text_color': updatedPost.textColor,
        'likes': updatedPost.likes,
        'views': updatedPost.views.map((v) => v.toMap()).toList(),
        'created_at': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('statuses').doc(updatedPost.id).set(data);
      await _firestore.collection('stories').doc(updatedPost.id).set(data);
      await _firestore.collection('tharavadu_statuses').doc(updatedPost.id).set(data);
    } catch (e) {
      debugPrint('Error creating status in Firebase: $e');
      rethrow;
    }
  }

  Future<void> toggleLike(
    String postId,
    String userId,
    List<String> currentLikes,
  ) async {
    try {
      final isLiked = currentLikes.contains(userId);
      final updateData = isLiked
          ? {'likes': FieldValue.arrayRemove([userId])}
          : {'likes': FieldValue.arrayUnion([userId])};

      await _firestore.collection('statuses').doc(postId).update(updateData);
      await _firestore.collection('stories').doc(postId).update(updateData).catchError((_) {});
    } catch (e) {
      debugPrint('Error toggling like: $e');
    }
  }

  Future<void> recordView(String postId, ViewRecord record) async {
    try {
      final viewMap = {
        'viewerIdHash': record.viewerIdHash,
        'viewerClanId': record.viewerClanId,
        'viewerGender': record.viewerGender.name,
        'viewerAge': record.viewerAge,
        'viewerRegion': record.viewerRegion,
        'viewedAt': record.viewedAt.toIso8601String(),
      };

      await _firestore.collection('statuses').doc(postId).update({
        'views': FieldValue.arrayUnion([viewMap]),
      }).catchError((_) {});

      await _firestore.collection('status_views').add({
        'status_id': postId,
        'viewer_id': record.viewerIdHash,
        'viewed_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error recording status view: $e');
    }
  }

  Future<void> deleteStatus(String statusId, {String? mediaUrl}) async {
    debugPrint('[StatusService] PURGE INITIATED for status: $statusId');

    final existingPost = MockData().statusPosts
        .where((p) => p.id == statusId)
        .firstOrNull;
    final existingStory = MockData().tharavadStories
        .where((s) => s.id == statusId)
        .firstOrNull;

    _activeStatuses.removeWhere((s) => s.id == statusId);
    MockData().removeStatusPost(statusId);
    MockData().removeTharavadStory(statusId);
    notifyListeners();

    try {
      await LocalCacheService.instance.markStatusDeleted(statusId);
      await LocalCacheService.instance.purgeStatusFromCache(statusId);
    } catch (e) {
      debugPrint('[StatusService] Local disk cache purge error: $e');
    }

    final urlsToEvict = <String>{};
    if (mediaUrl != null && mediaUrl.isNotEmpty) urlsToEvict.add(mediaUrl);
    if (existingPost?.feedPhotoUrl != null &&
        existingPost!.feedPhotoUrl!.isNotEmpty) {
      urlsToEvict.add(existingPost.feedPhotoUrl!);
    }
    if (existingStory?.mediaUrl != null && existingStory!.mediaUrl!.isNotEmpty) {
      urlsToEvict.add(existingStory.mediaUrl!);
    }

    for (final url in urlsToEvict) {
      if (url.startsWith('http')) {
        try {
          PaintingBinding.instance.imageCache.evict(NetworkImage(url));
          await CachedNetworkImage.evictFromCache(url);
          debugPrint('[StatusService] Evicted image from cache: $url');
        } catch (e) {
          debugPrint('[StatusService] ImageCache eviction error: $e');
        }
      } else if (File(url).existsSync()) {
        try {
          File(url).deleteSync();
          debugPrint('[StatusService] Unlinked local media file: $url');
        } catch (_) {}
      }
    }

    // Firestore and Storage purge
    try {
      await _firestore.collection('statuses').doc(statusId).delete();
    } catch (_) {}
    try {
      await _firestore.collection('stories').doc(statusId).delete();
    } catch (_) {}
    try {
      await _firestore.collection('tharavad_stories').doc(statusId).delete();
    } catch (_) {}
    try {
      await _firestore.collection('tharavadu_statuses').doc(statusId).delete();
    } catch (_) {}

    for (final url in urlsToEvict) {
      if (url.startsWith('http')) {
        try {
          final ref = _storage.refFromURL(url);
          await ref.delete();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    _storiesSubscription?.cancel();
    super.dispose();
  }
}
