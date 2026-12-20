import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis_auth/auth_io.dart';
import 'fcm_edge_dispatcher.dart';
import 'notification_manager.dart';

Future<String?> _loadServiceAccountJson() async {
  final candidatePaths = [
    'assets/service-account.json',
    'assets/kurichya-matrimony-firebase-adminsdk-fbsvc-236bc744a5.json',
  ];

  for (final path in candidatePaths) {
    try {
      final raw = await rootBundle.loadString(path);
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && trimmed != '{}') {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic> &&
            decoded.containsKey('project_id') &&
            decoded.containsKey('private_key') &&
            decoded.containsKey('client_email')) {
          return trimmed;
        }
      }
    } catch (_) {}
  }
  return null;
}

/// Sends push notification via FCM HTTP v1 or Supabase Edge Function fallback.
Future<Map<String, dynamic>> sendFcmViaHttp(
  List<String> tokens,
  String title,
  String body,
  Map<String, dynamic> data,
) async {
  if (tokens.isEmpty) {
    return {'successCount': 0, 'failureCount': 0, 'staleTokens': <String>[]};
  }

  final serviceAccountJson = await _loadServiceAccountJson();
  if (serviceAccountJson == null) {
    debugPrint(
      'FCM_HTTP_V1: service-account.json not present in assets. Using Supabase send-fcm Edge Function backend...',
    );
    return await FcmEdgeDispatcher.sendMulticastViaEdge(
      tokens: tokens,
      title: title,
      body: body,
      data: data,
    );
  }

  try {
    final Map<String, dynamic> serviceAccountData =
        jsonDecode(serviceAccountJson);
    final projectId = serviceAccountData['project_id'];
    final accountCredentials =
        ServiceAccountCredentials.fromJson(serviceAccountJson);
    final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
    final client = await clientViaServiceAccount(accountCredentials, scopes);
    final url =
        'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

    List<String> staleTokens = [];
    int successCount = 0;
    int failureCount = 0;

    const int chunkSize = 50;
    for (int i = 0; i < tokens.length; i += chunkSize) {
      final end =
          (i + chunkSize < tokens.length) ? i + chunkSize : tokens.length;
      final tokenChunk = tokens.sublist(i, end);

      final futures = tokenChunk.map((token) async {
        final typeVal = data['type']?.toString().toLowerCase() ?? '';
        final channelId = NotificationManager.resolveDispatchChannelId(
          typeVal,
          data['channel_id']?.toString(),
        );
        final notificationData = <String, dynamic>{
          ...data,
          'channel_id': channelId
        };
        final isMatch = channelId == 'kym_ch_match_ready';
        final cleanSound = isMatch ? 'match_found' : 'default';
        final iconVal = data['icon']?.toString() ?? 'ic_launcher';
        final imageUrl =
            data['image_url']?.toString() ?? data['image']?.toString();

        final payload = {
          'message': {
            'token': token,
            'notification': {
              'title': title,
              'body': body,
              if (imageUrl != null && imageUrl.isNotEmpty) 'image': imageUrl,
            },
            'data': notificationData
                .map((key, value) => MapEntry(key, value.toString())),
            'android': {
              'priority': 'HIGH',
              'notification': {
                'title': title,
                'body': body,
                'sound': cleanSound,
                'channel_id': channelId,
                'default_sound': !isMatch,
                'default_vibrate_timings': true,
                'notification_priority': 'PRIORITY_MAX',
                'visibility': 'PUBLIC',
                'icon': iconVal,
                if (imageUrl != null && imageUrl.isNotEmpty) 'image': imageUrl,
              },
            },
            'apns': {
              'payload': {
                'aps': {
                  'sound': isMatch ? 'match_found.wav' : 'default',
                  'content-available': 1,
                  'alert': {'title': title, 'body': body},
                },
              },
            },
          },
        };

        try {
          final response = await client.post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          );

          if (response.statusCode != 200) {
            if (response.statusCode == 404 ||
                response.statusCode == 400 ||
                response.statusCode == 403) {
              return {'status': 'stale', 'token': token};
            }
            return {'status': 'error', 'token': token};
          } else {
            return {'status': 'success', 'token': token};
          }
        } catch (e) {
          return {'status': 'error', 'token': token};
        }
      });

      final results = await Future.wait(futures);
      for (var res in results) {
        if (res['status'] == 'success') {
          successCount++;
        } else {
          failureCount++;
          if (res['status'] == 'stale') staleTokens.add(res['token'] as String);
        }
      }
    }

    client.close();
    return {
      'successCount': successCount,
      'failureCount': failureCount,
      'staleTokens': staleTokens
    };
  } catch (e) {
    debugPrint(
        'FCM_HTTP_V1_EXCEPTION: $e. Falling back to Supabase send-fcm Edge Function...');
    return await FcmEdgeDispatcher.sendMulticastViaEdge(
      tokens: tokens,
      title: title,
      body: body,
      data: data,
    );
  }
}

/// Sends push notification to a topic via FCM HTTP v1 or Supabase Edge Function fallback.
Future<String?> sendFcmTopicViaHttp(
  String topic,
  String title,
  String body,
  Map<String, dynamic> data,
) async {
  final serviceAccountJson = await _loadServiceAccountJson();
  if (serviceAccountJson == null) {
    return await FcmEdgeDispatcher.sendTopicViaEdge(
      topic: topic,
      title: title,
      body: body,
      data: data,
    );
  }

  try {
    final Map<String, dynamic> serviceAccountData =
        jsonDecode(serviceAccountJson);
    final projectId = serviceAccountData['project_id'];
    final accountCredentials =
        ServiceAccountCredentials.fromJson(serviceAccountJson);
    final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
    final client = await clientViaServiceAccount(accountCredentials, scopes);
    final url =
        'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

    final payload = {
      'message': {
        'topic': topic,
        'notification': {'title': title, 'body': body},
        'android': {
          'priority': 'HIGH',
          'notification': {
            'channel_id': NotificationManager.resolveDispatchChannelId(
              data['type']?.toString(),
              data['channel_id']?.toString(),
            ),
            'sound': 'default',
            'default_sound': true,
            'default_vibrate_timings': true,
            'notification_priority': 'PRIORITY_MAX',
            'visibility': 'PUBLIC',
          },
        },
        'data': {
          ...data.map((key, value) => MapEntry(key, value.toString())),
          'channel_id': NotificationManager.resolveDispatchChannelId(
            data['type']?.toString(),
            data['channel_id']?.toString(),
          ),
        },
      },
    };

    final response = await client.post(
      Uri.parse(url),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    client.close();
    if (response.statusCode != 200) {
      return 'HTTP ${response.statusCode}: ${response.body}';
    }
    return null;
  } catch (e) {
    return await FcmEdgeDispatcher.sendTopicViaEdge(
      topic: topic,
      title: title,
      body: body,
      data: data,
    );
  }
}
