import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'notification_manager.dart';

/// Dispatches FCM push notifications via Supabase Edge Function (`send-fcm`)
/// when local client `service-account.json` is not packaged in assets.
class FcmEdgeDispatcher {
  static const String _defaultSupabaseUrl =
      'https://noidreeslytswkmsnmcn.supabase.co';
  static const String _defaultAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5vaWRyZWVzbHl0c3drbXNubWNuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODM5NTA2ODksImV4cCI6MjA5OTUyNjY4OX0.VnpX0xjRNi89efECRAzMiu79trSQlblpRjfWZLkjMo4';

  static String get _supabaseUrl {
    final raw = dotenv.env['SUPABASE_URL'] ?? _defaultSupabaseUrl;
    return raw.trim().replaceAll(RegExp(r'/+$'), '');
  }

  static String get _anonKey {
    final raw = dotenv.env['SUPABASE_ANON_KEY'] ?? _defaultAnonKey;
    return raw.trim();
  }

  /// Sends multicast push notifications via `send-fcm` Edge Function.
  static Future<Map<String, dynamic>> sendMulticastViaEdge({
    required List<String> tokens,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    if (tokens.isEmpty) {
      return {'successCount': 0, 'failureCount': 0, 'staleTokens': <String>[]};
    }

    try {
      final typeVal = data['type']?.toString().toLowerCase() ?? '';
      final channelId = NotificationManager.resolveDispatchChannelId(
        typeVal,
        data['channel_id']?.toString(),
      );
      final isMatch = channelId == 'kym_ch_match_ready';
      final cleanSound = isMatch ? 'match_found' : 'default';
      final imageUrl =
          data['image_url']?.toString() ?? data['image']?.toString();

      final updatedData = Map<String, dynamic>.from(data);
      updatedData['channel_id'] = channelId;
      updatedData['sound'] = cleanSound;
      updatedData['sound_name'] = cleanSound;

      final payload = {
        'targetTokens': tokens,
        'title': title,
        'body': body,
        'sound': cleanSound,
        if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
        'data': updatedData.map((k, v) => MapEntry(k, v.toString())),
      };

      final url = Uri.parse('$_supabaseUrl/functions/v1/send-fcm');
      final res = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_anonKey',
              'apikey': _anonKey,
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          final success = (decoded['success'] as num?)?.toInt() ?? 0;
          final failed = (decoded['failed'] as num?)?.toInt() ?? 0;
          debugPrint(
            'FCM_EDGE_SUCCESS: Sent to ${tokens.length} tokens (Success: $success, Failed: $failed)',
          );
          return {
            'successCount': success,
            'failureCount': failed,
            'staleTokens': <String>[],
          };
        }
      }
      debugPrint(
        'FCM_EDGE_ERROR: Status ${res.statusCode} | Body: ${res.body}',
      );
    } catch (e) {
      debugPrint('FCM_EDGE_EXCEPTION: $e');
    }

    return {
      'successCount': 0,
      'failureCount': tokens.length,
      'staleTokens': <String>[],
    };
  }

  /// Broadcasts notification to a topic via `send-fcm` Edge Function.
  static Future<String?> sendTopicViaEdge({
    required String topic,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      final topicData = Map<String, dynamic>.from(data);
      topicData['channel_id'] = NotificationManager.resolveDispatchChannelId(
        data['type']?.toString(),
        data['channel_id']?.toString(),
      );
      final payload = {
        'targetTokens': ['/topics/$topic'],
        'title': title,
        'body': body,
        'data': topicData.map((k, v) => MapEntry(k, v.toString())),
      };

      final url = Uri.parse('$_supabaseUrl/functions/v1/send-fcm');
      final res = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_anonKey',
              'apikey': _anonKey,
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        debugPrint('FCM_EDGE_TOPIC_SUCCESS: Sent to topic $topic');
        return null;
      }
      return 'HTTP ${res.statusCode}: ${res.body}';
    } catch (e) {
      debugPrint('FCM_EDGE_TOPIC_EXCEPTION: $e');
      return 'Exception: $e';
    }
  }
}
