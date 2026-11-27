import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PostComment {
  final String id;
  final String postId;
  final String userId;
  final String userName;
  final String? userAvatar;
  final String content;
  final DateTime createdAt;

  PostComment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.userName,
    this.userAvatar,
    required this.content,
    required this.createdAt,
  });

  factory PostComment.fromJson(Map<String, dynamic> json, String docId) {
    return PostComment(
      id: docId,
      postId: json['post_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      userName: json['user_name']?.toString() ?? 'User',
      userAvatar: json['user_avatar']?.toString(),
      content: json['content']?.toString() ?? '',
      createdAt: json['created_at'] != null
          ? (json['created_at'] is Timestamp 
              ? (json['created_at'] as Timestamp).toDate() 
              : DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'post_id': postId,
    'user_id': userId,
    'user_name': userName,
    'user_avatar': userAvatar,
    'content': content,
    'created_at': FieldValue.serverTimestamp(),
    'type': 'comment',
  };
}

/// Unified Realtime Like & Comment Interaction Service using Cloud Firestore
class PostInteractionService extends ChangeNotifier {
  static final PostInteractionService instance = PostInteractionService._();
  PostInteractionService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Local Cache Maps for instant optimistic updates
  final Map<String, Set<String>> _postLikes = {}; // postId -> Set<userId>
  final Map<String, List<PostComment>> _postComments = {}; // postId -> List<PostComment>
  final Map<String, StreamSubscription?> _subscriptions = {}; // postId -> StreamSubscription

  /// Fetches and listens to interactions (likes & comments) for a specific post in real-time
  void fetchInteractions(String postId) {
    if (postId.isEmpty) return;
    if (_subscriptions.containsKey(postId)) return; // Already listening

    try {
      // ignore: cancel_subscriptions
      _subscriptions[postId] = _firestore
          .collection('post_interactions')
          .where('post_id', isEqualTo: postId)
          .snapshots()
          .listen((snapshot) {
        final likes = <String>{};
        final comments = <PostComment>[];

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final type = data['type']?.toString();
          if (type == 'like') {
            final uId = data['user_id']?.toString();
            if (uId != null) likes.add(uId);
          } else if (type == 'comment') {
            comments.add(PostComment.fromJson(data, doc.id));
          }
        }

        comments.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        _postLikes[postId] = likes;
        _postComments[postId] = comments;
        notifyListeners();
      }, onError: (e) {
        debugPrint('PostInteractionService snapshot error for post $postId: $e');
      });
    } catch (e) {
      debugPrint('PostInteractionService fetchInteractions error: $e');
    }
  }

  /// Check if a user has liked a post
  bool isLiked(String postId, String userId) {
    return _postLikes[postId]?.contains(userId) ?? false;
  }

  /// Get total like count for a post
  int getLikeCount(String postId) {
    return _postLikes[postId]?.length ?? 0;
  }

  /// Get comments for a post
  List<PostComment> getComments(String postId) {
    return _postComments[postId] ?? [];
  }

  /// Toggle Like on a post (Instant Optimistic + Cloud Firestore Sync)
  Future<bool> toggleLike(String postId, String userId) async {
    if (postId.isEmpty || userId.isEmpty) return false;

    final likes = _postLikes.putIfAbsent(postId, () => {});
    final wasLiked = likes.contains(userId);

    // 1. Optimistic local update
    if (wasLiked) {
      likes.remove(userId);
    } else {
      likes.add(userId);
    }
    notifyListeners();

    // 2. Sync to Cloud Firestore
    try {
      final docId = '${postId}_$userId';
      final likeRef = _firestore.collection('post_interactions').doc(docId);

      if (wasLiked) {
        await likeRef.delete();
      } else {
        await likeRef.set({
          'post_id': postId,
          'user_id': userId,
          'type': 'like',
          'created_at': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('Syncing like to post_interactions failed: $e');
      // Revert optimistic update on failure
      if (wasLiked) {
        likes.add(userId);
      } else {
        likes.remove(userId);
      }
      notifyListeners();
      return wasLiked;
    }

    return !wasLiked;
  }

  /// Add a comment to a post
  Future<void> addComment({
    required String postId,
    required String userId,
    required String userName,
    String? userAvatar,
    required String content,
  }) async {
    if (postId.isEmpty || content.trim().isEmpty) return;

    final commentId = 'c_${DateTime.now().millisecondsSinceEpoch}_$userId';
    final comment = PostComment(
      id: commentId,
      postId: postId,
      userId: userId,
      userName: userName,
      userAvatar: userAvatar,
      content: content.trim(),
      createdAt: DateTime.now(),
    );

    // 1. Optimistic UI update
    final list = _postComments.putIfAbsent(postId, () => []);
    list.insert(0, comment);
    notifyListeners();

    // 2. Save to Cloud Firestore
    try {
      await _firestore.collection('post_interactions').doc(commentId).set({
        'post_id': postId,
        'user_id': userId,
        'user_name': userName,
        'user_avatar': userAvatar,
        'content': content.trim(),
        'type': 'comment',
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('PostInteractionService addComment sync failed: $e');
    }
  }

  /// Delete a comment
  Future<void> deleteComment(String postId, String commentId) async {
    final list = _postComments[postId];
    if (list != null) {
      list.removeWhere((c) => c.id == commentId);
      notifyListeners();
    }

    try {
      await _firestore.collection('post_interactions').doc(commentId).delete();
    } catch (e) {
      debugPrint('PostInteractionService deleteComment failed: $e');
    }
  }

  @override
  void dispose() {
    for (var sub in _subscriptions.values) {
      sub?.cancel();
    }
    _subscriptions.clear();
    super.dispose();
  }
}
