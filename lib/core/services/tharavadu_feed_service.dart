import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Service managing Tharavadu Feed posts across Supabase and Firebase Firestore,
/// including 7-day TTL auto-deletion, rich media metadata, smart sorting, and like syncing.
class TharavaduFeedService {
  static final TharavaduFeedService instance = TharavaduFeedService._internal();
  factory TharavaduFeedService() => instance;
  TharavaduFeedService._internal();

  String get _supabaseUrl =>
      (dotenv.env['SUPABASE_URL'] ?? 'https://noidreeslytswkmsnmcn.supabase.co')
          .trim()
          .replaceAll(RegExp(r'/+$'), '');

  String get _anonKey =>
      (dotenv.env['SUPABASE_ANON_KEY'] ??
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5vaWRyZWVzbHl0c3drbXNubWNuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODM5NTA2ODksImV4cCI6MjA5OTUyNjY4OX0.VnpX0xjRNi89efECRAzMiu79trSQlblpRjfWZLkjMo4')
          .trim();

  static const String _kAuthTokenKey = 'supabase_feed_jwt_token';
  String? _cachedToken;

  /// Retrieves or provisions an authenticated Supabase session for RLS.
  Future<String> _getSupabaseToken() async {
    if (_cachedToken != null) return _cachedToken!;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_kAuthTokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        _cachedToken = savedToken;
        return savedToken;
      }
    } catch (_) {}

    // Sign in using standard story/feed user
    final authUrl = '$_supabaseUrl/auth/v1/token?grant_type=password';
    try {
      final loginRes = await http.post(
        Uri.parse(authUrl),
        headers: {
          'apikey': _anonKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': 'story_user@kurichiyarmatrimony.in',
          'password': 'Kurichiyar@2026',
        }),
      ).timeout(const Duration(seconds: 10));

      if (loginRes.statusCode == 200) {
        final data = jsonDecode(loginRes.body);
        final token = data['access_token']?.toString() ?? '';
        if (token.isNotEmpty) {
          _cachedToken = token;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kAuthTokenKey, token);
          return token;
        }
      }
    } catch (e) {
      debugPrint('[TharavaduFeedService] Supabase auth login attempt note: $e');
    }

    return _anonKey;
  }

  /// Creates and posts a feed item with 7-day TTL and dual-writes to Supabase & Firestore.
  Future<bool> createFeedPost({
    required String authorId,
    required String authorName,
    String? authorPhoto,
    required String tharavaduTag,
    required int clanId,
    required String moiety,
    required String content,
    String? mediaUrl,
    String mediaType = 'text', // 'photo', 'video', 'text'
    bool isVideo = false,
    int? videoDurationSeconds,
    String visibility = 'public', // 'public', 'panthi', 'bandhu', 'guest_hub'
  }) async {
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(days: 7)); // 7-day TTL
    final postId = const Uuid().v4();

    // 1. Dual-write to Supabase `tharavadu_posts` table
    try {
      final token = await _getSupabaseToken();
      final supabasePayload = {
        'id': postId,
        'author_id': authorId,
        'tharavadu_id': clanId,
        'content': content.trim(),
        'media_url': mediaUrl,
        'media_type': mediaType,
        'likes_count': 0,
        'created_at': now.toIso8601String(),
      };

      final insertUrl = '$_supabaseUrl/rest/v1/tharavadu_posts';
      final res = await http.post(
        Uri.parse(insertUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Prefer': 'return=minimal',
        },
        body: jsonEncode(supabasePayload),
      ).timeout(const Duration(seconds: 12));

      debugPrint('[TharavaduFeedService] Supabase insert response (${res.statusCode}): ${res.body}');
    } catch (se) {
      debugPrint('[TharavaduFeedService] Supabase post insert note: $se');
    }

    // 2. Dual-write to Firebase Firestore `tharavadu_posts` collection
    try {
      final firestorePayload = {
        'id': postId,
        'author_id': authorId,
        'user_id': authorId,
        'sender_name': authorName,
        'sender_photo': authorPhoto ?? '',
        'tharavadu_tag': tharavaduTag,
        'tharavadu_name': tharavaduTag,
        'clan_id': clanId,
        'tharavadu_id': clanId.toString(),
        'moiety': moiety.toLowerCase(),
        'text': content.trim(),
        'content': content.trim(),
        'media_url': mediaUrl,
        'media_type': mediaType,
        'is_video': isVideo,
        'video_duration_seconds': videoDurationSeconds,
        'visibility': visibility.toLowerCase(),
        'privacy_level': visibility.toUpperCase(),
        'likes_count': 0,
        'likes': <String>[],
        'created_at': now.toIso8601String(),
        'created_at_timestamp': FieldValue.serverTimestamp(),
        'expires_at': expiresAt.toIso8601String(), // 7-day TTL
        'expires_at_timestamp': Timestamp.fromDate(expiresAt), // native Firestore TTL
      };

      await FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .doc(postId)
          .set(firestorePayload);

      debugPrint('[TharavaduFeedService] Firestore post saved: $postId (TTL: $expiresAt)');
      return true;
    } catch (fe) {
      debugPrint('[TharavaduFeedService] Firestore post write error: $fe');
      return false;
    }
  }

  /// 7-day auto-deletion (TTL) mechanism.
  /// Automatically purges posts and chat messages older than 7 days from Firestore,
  /// cleans up any attached media from Firebase Storage, and purges Supabase.
  Future<int> purgeExpiredPosts() async {
    int purgedCount = 0;
    final now = DateTime.now();
    final cutoff7Days = now.subtract(const Duration(days: 7));
    final cutoffIso = cutoff7Days.toIso8601String();

    // 1. Purge from Supabase Database
    try {
      final token = await _getSupabaseToken();
      final deleteUrl = '$_supabaseUrl/rest/v1/tharavadu_posts?created_at=lt.$cutoffIso';
      final res = await http.delete(
        Uri.parse(deleteUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      debugPrint('[TharavaduFeedService] Supabase TTL purge response: ${res.statusCode}');
    } catch (se) {
      debugPrint('[TharavaduFeedService] Supabase TTL purge note: $se');
    }

    // 2. Purge from Cloud Firestore (tharavadu_posts and tharavad_chat_messages) and delete Firebase Storage media
    try {
      final postsSnap = await FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .get();

      final batch = FirebaseFirestore.instance.batch();
      for (final doc in postsSnap.docs) {
        final data = doc.data();
        bool isExpired = false;

        final expStr = data['expires_at']?.toString();
        if (expStr != null && expStr.isNotEmpty) {
          final expDt = DateTime.tryParse(expStr);
          if (expDt != null && now.isAfter(expDt)) isExpired = true;
        }

        if (!isExpired) {
          final expTs = data['expires_at_timestamp'];
          if (expTs is Timestamp && now.isAfter(expTs.toDate())) {
            isExpired = true;
          }
        }

        if (!isExpired) {
          final createdStr = data['created_at']?.toString();
          if (createdStr != null && createdStr.isNotEmpty) {
            final crDt = DateTime.tryParse(createdStr);
            if (crDt != null && crDt.isBefore(cutoff7Days)) isExpired = true;
          }
        }

        if (isExpired) {
          final mediaUrl = data['media_url']?.toString();
          if (mediaUrl != null && mediaUrl.contains('firebasestorage.googleapis.com')) {
            try {
              FirebaseStorage.instance.refFromURL(mediaUrl).delete().catchError((_) {});
            } catch (_) {}
          }
          batch.delete(doc.reference);
          purgedCount++;
        }
      }

      // Purge tharavad_chat_messages older than 7 days
      final chatSnap = await FirebaseFirestore.instance
          .collection('tharavad_chat_messages')
          .get();

      for (final doc in chatSnap.docs) {
        final data = doc.data();
        bool isExpired = false;

        final expStr = data['expires_at']?.toString();
        if (expStr != null && expStr.isNotEmpty) {
          final expDt = DateTime.tryParse(expStr);
          if (expDt != null && now.isAfter(expDt)) isExpired = true;
        }

        if (!isExpired) {
          final expTs = data['expires_at_timestamp'];
          if (expTs is Timestamp && now.isAfter(expTs.toDate())) {
            isExpired = true;
          }
        }

        if (!isExpired) {
          final created = data['created_at'];
          DateTime? crDt;
          if (created is Timestamp) {
            crDt = created.toDate();
          } else if (created != null) {
            crDt = DateTime.tryParse(created.toString());
          }

          if (crDt != null && crDt.isBefore(cutoff7Days)) {
            isExpired = true;
          }
        }

        if (isExpired) {
          final mediaUrl = data['media_url']?.toString();
          if (mediaUrl != null && mediaUrl.contains('firebasestorage.googleapis.com')) {
            try {
              FirebaseStorage.instance.refFromURL(mediaUrl).delete().catchError((_) {});
            } catch (_) {}
          }
          batch.delete(doc.reference);
          purgedCount++;
        }
      }

      if (purgedCount > 0) {
        await batch.commit();
        debugPrint('[TharavaduFeedService] Cloud Firestore purged $purgedCount expired items (> 7 days).');
      }
    } catch (fe) {
      debugPrint('[TharavaduFeedService] Firestore TTL purge error: $fe');
    }

    return purgedCount;
  }

  /// Updates like count in Firestore and Supabase for smart sorting accuracy
  Future<void> updatePostLikeCount(String postId, int newLikeCount) async {
    if (postId.isEmpty) return;

    // Firestore
    try {
      await FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .doc(postId)
          .update({'likes_count': newLikeCount});
    } catch (_) {}

    // Supabase
    try {
      final token = await _getSupabaseToken();
      final patchUrl = '$_supabaseUrl/rest/v1/tharavadu_posts?id=eq.$postId';
      await http.patch(
        Uri.parse(patchUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'likes_count': newLikeCount}),
      ).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }
}
