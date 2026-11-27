import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/status_category.dart';
import '../models/tharavadu_story_model.dart';

/// Service managing Tharavadu status uploads and storage in Supabase Storage and Database.
class SupabaseStoryService {
  static final SupabaseStoryService instance = SupabaseStoryService._internal();
  factory SupabaseStoryService() => instance;
  SupabaseStoryService._internal();

  String get _supabaseUrl =>
      (dotenv.env['SUPABASE_URL'] ?? 'https://noidreeslytswkmsnmcn.supabase.co')
          .trim()
          .replaceAll(RegExp(r'/+$'), '');

  String get _anonKey =>
      (dotenv.env['SUPABASE_ANON_KEY'] ??
              'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5vaWRyZWVzbHl0c3drbXNubWNuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODM5NTA2ODksImV4cCI6MjA5OTUyNjY4OX0.VnpX0xjRNi89efECRAzMiu79trSQlblpRjfWZLkjMo4')
          .trim();

  static const String _kAuthTokenKey = 'supabase_story_jwt_token';
  static const String _kAuthUserIdKey = 'supabase_story_user_id';
  String? _cachedToken;
  String? _cachedUserId;

  /// Retrieves or provisions an authenticated Supabase session for RLS inserts.
  Future<Map<String, String>> _getAuthenticatedSession() async {
    if (_cachedToken != null && _cachedUserId != null) {
      return {'token': _cachedToken!, 'userId': _cachedUserId!};
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_kAuthTokenKey);
      final savedUserId = prefs.getString(_kAuthUserIdKey);

      if (savedToken != null && savedUserId != null) {
        _cachedToken = savedToken;
        _cachedUserId = savedUserId;
        return {'token': savedToken, 'userId': savedUserId};
      }
    } catch (_) {}

    // Sign in or create session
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
        final userId = data['user']?['id']?.toString() ?? '';
        if (token.isNotEmpty && userId.isNotEmpty) {
          _cachedToken = token;
          _cachedUserId = userId;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kAuthTokenKey, token);
          await prefs.setString(_kAuthUserIdKey, userId);
          return {'token': token, 'userId': userId};
        }
      }
    } catch (e) {
      debugPrint('[SupabaseStoryService] Auth login attempt note: $e');
    }

    // Fallback: Signup dedicated story session
    final signupUrl = '$_supabaseUrl/auth/v1/signup';
    try {
      final signupRes = await http.post(
        Uri.parse(signupUrl),
        headers: {
          'apikey': _anonKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': 'story_user@kurichiyarmatrimony.in',
          'password': 'Kurichiyar@2026',
        }),
      ).timeout(const Duration(seconds: 10));

      if (signupRes.statusCode == 200 || signupRes.statusCode == 201) {
        final data = jsonDecode(signupRes.body);
        final token = data['access_token']?.toString() ?? _anonKey;
        final userId = data['user']?['id']?.toString() ?? const Uuid().v4();
        _cachedToken = token;
        _cachedUserId = userId;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kAuthTokenKey, token);
        await prefs.setString(_kAuthUserIdKey, userId);
        return {'token': token, 'userId': userId};
      }
    } catch (e) {
      debugPrint('[SupabaseStoryService] Signup attempt note: $e');
    }

    return {'token': _anonKey, 'userId': const Uuid().v4()};
  }

  /// Uploads media bytes to Supabase Storage bucket ('stories') and returns public URL.
  Future<String?> uploadMediaBytes({
    required Uint8List bytes,
    required String fileName,
    String contentType = 'image/jpeg',
  }) async {
    try {
      final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
      final uploadUrl = '$_supabaseUrl/storage/v1/object/stories/$cleanName';

      debugPrint('[SupabaseStoryService] Uploading media to: $uploadUrl');

      final response = await http.post(
        Uri.parse(uploadUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $_anonKey',
          'Content-Type': contentType,
          'x-upsert': 'true',
        },
        body: bytes,
      ).timeout(const Duration(seconds: 25));

      debugPrint('[SupabaseStoryService] Upload response (${response.statusCode}): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final publicUrl = '$_supabaseUrl/storage/v1/object/public/stories/$cleanName';
        debugPrint('[SupabaseStoryService] Public CDN URL: $publicUrl');
        return publicUrl;
      }
    } catch (e) {
      debugPrint('[SupabaseStoryService] Error uploading to Supabase Storage: $e');
    }
    return null;
  }

  /// Posts a 24-hour Tharavadu Story to Supabase Database (and mirrors to Firestore).
  Future<bool> postStory({
    required String authorId,
    required String authorName,
    required int clanId,
    required String clanName,
    required String content,
    String? mediaUrl,
    List<String> mediaUrls = const [],
    StatusCategory category = StatusCategory.general,
    int? textGradientIndex,
    String? moiety,
  }) async {
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(hours: 24));
    final resolvedMediaUrls = mediaUrls.isNotEmpty
        ? mediaUrls
        : (mediaUrl != null && mediaUrl.isNotEmpty ? [mediaUrl] : <String>[]);

    final categoryKey = category.name.toLowerCase();

    // 1. Post to Supabase Database (`stories` table)
    bool supabaseSuccess = false;
    try {
      final session = await _getAuthenticatedSession();
      final token = session['token'] ?? _anonKey;
      final sessionUserId = session['userId'] ?? const Uuid().v4();

      final storyPayload = {
        'user_id': sessionUserId,
        'story_type': 'standard',
        'media_urls': resolvedMediaUrls,
        'media_durations_ms': [5000],
        'caption': content.trim(),
        'privacy_type': 'public',
        'is_flagged': false,
        'is_sponsored': false,
        'created_at': now.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'metadata': {
          'author_id': authorId,
          'author_name': authorName,
          'clan_id': clanId,
          'clan_name': clanName,
          'moiety': moiety,
          'category': categoryKey,
          'text_gradient_index': textGradientIndex ?? 0,
        },
      };

      final insertUrl = '$_supabaseUrl/rest/v1/stories';
      final res = await http.post(
        Uri.parse(insertUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          'Prefer': 'return=representation',
        },
        body: jsonEncode(storyPayload),
      ).timeout(const Duration(seconds: 12));

      debugPrint('[SupabaseStoryService] Supabase insert (${res.statusCode}): ${res.body}');
      if (res.statusCode == 200 || res.statusCode == 201) {
        supabaseSuccess = true;
      }
    } catch (e) {
      debugPrint('[SupabaseStoryService] Supabase DB insert error: $e');
    }

    // 2. Dual-write to Firestore (`stories` and `tharavadu_statuses`) for real-time offline sync
    try {
      final firestoreDoc = FirebaseFirestore.instance.collection('stories').doc();
      await firestoreDoc.set({
        'author_id': authorId,
        'creator_id': authorId,
        'user_id': authorId,
        'sender_name': authorName,
        'clan_id': clanId,
        'clan_name': clanName,
        'moiety': moiety,
        'content': content.trim(),
        'text': content.trim(),
        'caption': content.trim(),
        'media_url': resolvedMediaUrls.isNotEmpty ? resolvedMediaUrls.first : null,
        'media_urls': resolvedMediaUrls,
        'category': categoryKey,
        'post_type': categoryKey,
        'is_video': false,
        'created_at': Timestamp.fromDate(now),
        'expires_at': Timestamp.fromDate(expiresAt),
        'supabase_synced': supabaseSuccess,
      });

      // Mirror to tharavadu_statuses
      await FirebaseFirestore.instance.collection('tharavadu_statuses').doc(firestoreDoc.id).set({
        'user_id': authorId,
        'user_name': authorName,
        'clan_id': clanId,
        'tharavad_name': clanName,
        'moiety': moiety,
        'media_url': resolvedMediaUrls.isNotEmpty ? resolvedMediaUrls.first : null,
        'media_type': resolvedMediaUrls.isNotEmpty ? 'photo' : 'text',
        'caption': content.trim(),
        'category': categoryKey,
        'created_at': Timestamp.fromDate(now),
      });

      debugPrint('[SupabaseStoryService] Firestore dual-write successful: ${firestoreDoc.id}');
    } catch (fe) {
      debugPrint('[SupabaseStoryService] Firestore mirror note: $fe');
    }

    return true;
  }

  /// Fetches active 24-hour stories from Supabase REST API.
  Future<List<TharavaduStoryItem>> fetchSupabaseActiveStories() async {
    final cutoffIso = DateTime.now().subtract(const Duration(hours: 24)).toIso8601String();
    final List<TharavaduStoryItem> items = [];

    try {
      final queryUrl = '$_supabaseUrl/rest/v1/stories?select=*&created_at=gte.$cutoffIso&order=created_at.desc';
      final response = await http.get(
        Uri.parse(queryUrl),
        headers: {
          'apikey': _anonKey,
          'Authorization': 'Bearer $_anonKey',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        for (final item in list) {
          if (item is Map) {
            final id = item['id']?.toString() ?? '';
            final meta = item['metadata'] is Map ? Map<String, dynamic>.from(item['metadata']) : <String, dynamic>{};
            final clanId = (meta['clan_id'] as int?) ?? int.tryParse(meta['clan_id']?.toString() ?? '') ?? 1;
            final clanName = meta['clan_name']?.toString() ?? 'തറവാട്';
            final authorId = meta['author_id']?.toString() ?? item['user_id']?.toString() ?? '';
            final creatorName = meta['author_name']?.toString() ?? 'അംഗം';
            final content = item['caption']?.toString() ?? '';
            final mediaUrls = (item['media_urls'] is List)
                ? List<String>.from(item['media_urls'])
                : <String>[];
            final mediaUrl = mediaUrls.isNotEmpty ? mediaUrls.first : null;
            final createdAt = DateTime.tryParse(item['created_at']?.toString() ?? '') ?? DateTime.now();
            final categoryStr = meta['category']?.toString();
            final category = StatusCategory.fromString(categoryStr) ?? StatusCategory.general;
            final moiety = meta['moiety']?.toString();
            final viewCount = (item['view_count'] as int?) ?? (meta['view_count'] as int?) ?? 0;

            items.add(
              TharavaduStoryItem(
                id: id,
                authorId: authorId,
                clanId: clanId,
                clanName: clanName,
                content: content,
                mediaUrl: mediaUrl,
                isVideo: false,
                createdAt: createdAt,
                category: category,
                creatorName: creatorName,
                moiety: moiety,
                viewCount: viewCount,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[SupabaseStoryService] Error fetching Supabase stories: $e');
    }

    return items;
  }
}
