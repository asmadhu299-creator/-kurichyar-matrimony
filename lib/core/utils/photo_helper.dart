import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../backend/canonical_identity.dart';
import '../models/user_profile.dart';
import 'failed_image_cache_helper.dart';

/// Strips enclosing quotes (single, double, or escaped) from a string.
String _cleanQuotes(String s) {
  String res = s.trim();
  while (res.startsWith('"') || res.startsWith("'")) {
    res = res.substring(1).trim();
  }
  while (res.endsWith('"') || res.endsWith("'")) {
    res = res.substring(0, res.length - 1).trim();
  }
  return res;
}

/// Placeholder community portraits list (kept empty to prevent displaying fake stock photos)
const List<String> kFemaleCommunityPortraits = [];
const List<String> kMaleCommunityPortraits = [];

String getCommunityPortraitFallback({Gender? gender, String? id}) {
  return '';
}

/// Safely resolves or generates an authentic photo URL for any profile, map, or model object.
String getOrCreatePhotoUrl(
  dynamic input, {
  Map<String, dynamic>? rawProfileData,
  String? id,
  Gender? gender,
  String fallback = '',
}) {
  final resolved = getSafePhotoUrl(input, rawProfileData: rawProfileData, fallback: fallback);
  if (resolved.isNotEmpty) return resolved;
  return fallback;
}

/// Converts a Firebase Storage `gs://` URL or relative storage path into a public HTTPS download URL.
/// Handles query string isolation, prevents double-encoding, ensures alt=media, and upgrades http to https.
String resolveGsUrl(String url) {
  String trimmed = _cleanQuotes(url);
  if (trimmed.isEmpty || FailedImageCacheHelper.isUrlFailed(trimmed)) return '';
  if (trimmed.startsWith('//')) return 'https:$trimmed';

  // Upgrade non-local http to https to prevent browser mixed-content and Android cleartext rejections
  if (trimmed.toLowerCase().startsWith('http://') &&
      !trimmed.toLowerCase().startsWith('http://localhost') &&
      !trimmed.toLowerCase().startsWith('http://127.0.0.1') &&
      !trimmed.toLowerCase().startsWith('http://10.0.2.2')) {
    trimmed = 'https://${trimmed.substring(7)}';
  }

  // Repair previously double-encoded Firebase Storage paths (%252F -> %2F)
  if (trimmed.contains('%252F') || trimmed.contains('%252f')) {
    trimmed = trimmed.replaceAll('%252F', '%2F').replaceAll('%252f', '%2F');
  }
  // Strip erroneously encoded query parameters (%3Falt%3Dmedia)
  if (trimmed.contains('%3Falt%3Dmedia') || trimmed.contains('%3falt%3dmedia')) {
    trimmed = trimmed.replaceAll('%3Falt%3Dmedia', '').replaceAll('%3falt%3dmedia', '');
  }

  // Ensure all existing Firebase Storage download URLs have ?alt=media
  if (trimmed.contains('firebasestorage.googleapis.com/v0/b/')) {
    if (!trimmed.contains('alt=media')) {
      final sep = trimmed.contains('?') ? '&' : '?';
      trimmed = '$trimmed${sep}alt=media';
    }
    return trimmed;
  }

  // Handle Firebase Storage gs:// URIs
  if (trimmed.toLowerCase().startsWith('gs://')) {
    final withoutPrefix = trimmed.substring(5);
    final slashIdx = withoutPrefix.indexOf('/');
    if (slashIdx == -1) return trimmed;
    final bucket = withoutPrefix.substring(0, slashIdx);
    String fullPath = withoutPrefix.substring(slashIdx + 1);
    String queryParams = '';
    final qIdx = fullPath.indexOf('?');
    if (qIdx != -1) {
      queryParams = fullPath.substring(qIdx + 1);
      fullPath = fullPath.substring(0, qIdx);
    }
    try {
      fullPath = Uri.decodeFull(fullPath);
    } catch (_) {}
    final encodedPath = Uri.encodeComponent(fullPath);
    final query = queryParams.isNotEmpty
        ? (queryParams.contains('alt=media') ? queryParams : '$queryParams&alt=media')
        : 'alt=media';
    return 'https://firebasestorage.googleapis.com/v0/b/$bucket/o/$encodedPath?$query';
  }

  // Handle relative storage paths written by Admin panel or Cloud Storage
  String cleanRelative = trimmed;
  while (cleanRelative.startsWith('/')) {
    cleanRelative = cleanRelative.substring(1).trim();
  }
  final lowerRel = cleanRelative.toLowerCase();

  const folderPrefixes = [
    'profiles/',
    'profile_photos/',
    'feed_photos/',
    'tharavadu_photos/',
    'user_identity_documents/',
    'users/',
    'members/',
    'uploads/',
    'photos/',
    'images/',
    'avatar/',
    'avatars/',
    'user_photos/',
    'status_photos/',
    'stories/',
    'documents/',
    'identity_docs/',
    'community/',
    'posts/',
  ];

  final hasFolderPrefix = folderPrefixes.any((p) => lowerRel.startsWith(p));
  final hasImageExtension = RegExp(r'\.(jpe?g|png|webp|gif|bmp|heic)(\?.*)?$', caseSensitive: false)
      .hasMatch(cleanRelative);

  if (!trimmed.startsWith('https://') &&
      !trimmed.startsWith('data:') &&
      !trimmed.startsWith('blob:') &&
      !trimmed.startsWith('assets/') &&
      (hasFolderPrefix || hasImageExtension)) {
    const bucket = 'kurichya-matrimony.firebasestorage.app';
    String path = cleanRelative;
    String queryParams = '';
    final qIdx = path.indexOf('?');
    if (qIdx != -1) {
      queryParams = path.substring(qIdx + 1);
      path = path.substring(0, qIdx);
    }
    try {
      path = Uri.decodeFull(path);
    } catch (_) {}
    final encodedPath = Uri.encodeComponent(path);
    final query = queryParams.isNotEmpty
        ? (queryParams.contains('alt=media') ? queryParams : '$queryParams&alt=media')
        : 'alt=media';
    return 'https://firebasestorage.googleapis.com/v0/b/$bucket/o/$encodedPath?$query';
  }

  return trimmed;
}

/// Safely attempts to decode any Base64 string (including data URIs, unpadded, or multiline Base64).
Uint8List? tryDecodeBase64(dynamic value) {
  if (value == null) return null;
  if (value is Uint8List) return value;
  if (value is List<int>) return Uint8List.fromList(value);

  // Check if it's a Firestore Blob or similar object with .bytes
  try {
    final dynamic dyn = value;
    if (dyn.bytes != null && dyn.bytes is Uint8List) {
      return dyn.bytes as Uint8List;
    }
  } catch (_) {}

  final str = value.toString().trim();
  if (str.isEmpty) return null;
  final lower = str.toLowerCase();
  if (lower == 'null' || lower == 'undefined' || lower == 'none') return null;

  // Fast return null for standard URLs or assets to skip useless regex decoding
  if (lower.startsWith('http://') ||
      lower.startsWith('https://') ||
      lower.startsWith('gs://') ||
      lower.startsWith('assets/')) {
    return null;
  }

  String clean = str;
  if (clean.contains(',')) {
    clean = clean.split(',').last;
  }
  // Strip all whitespace, newlines, carriage returns, tabs, quotes, and escapes
  clean = clean.replaceAll(RegExp(r'[\s\r\n\t"\\]+'), '');
  if (clean.length < 20) return null;

  // Add standard base64 padding if missing
  final padNeeded = (4 - (clean.length % 4)) % 4;
  if (padNeeded > 0) {
    clean += '=' * padNeeded;
  }

  try {
    return base64Decode(clean);
  } catch (_) {
    try {
      return base64Url.decode(clean);
    } catch (_) {
      return null;
    }
  }
}

/// Helper utility to safely extract raw memory bytes (Uint8List) from any source
/// (UserProfile objects, Firestore document Maps, Base64 strings, binary lists, or custom models).
Uint8List? getSafePhotoBytes(
  dynamic input, {
  Map<String, dynamic>? rawProfileData,
}) {
  if (input == null) return null;
  if (input is Uint8List) return input;
  if (input is List<int>) return Uint8List.fromList(input);
  if (input is UserProfile) {
    if (input.imageBytes != null && input.imageBytes!.isNotEmpty) {
      return input.imageBytes;
    }
    if (input.photoUrl.isNotEmpty) {
      final decoded = tryDecodeBase64(input.photoUrl);
      if (decoded != null && decoded.isNotEmpty) return decoded;
    }
  }

  final Map? map = (input is Map)
      ? input
      : (rawProfileData ?? (input is UserProfile ? input.rawProfileData : null));

  if (map != null) {
    // 1. Direct binary fields
    const byteKeys = [
      'image_bytes',
      'imageBytes',
      'photo_bytes',
      'photoBytes',
      'bytes',
    ];
    for (final k in byteKeys) {
      final val = map[k];
      if (val is Uint8List) return val;
      if (val is List<int>) return Uint8List.fromList(val);
      try {
        final dynamic dyn = val;
        if (dyn?.bytes != null && dyn.bytes is Uint8List) return dyn.bytes as Uint8List;
      } catch (_) {}
    }

    // 2. Base64 keys & photo candidate fields that might store Base64
    const base64CandidateKeys = [
      'photoBase64',
      'photo_base64',
      'imageBase64',
      'image_base64',
      'base64',
      'photo_data',
      'photoData',
      'image_data',
      'imageData',
      'photo_url',
      'photoUrl',
      'image_url',
      'imageUrl',
      'profile_photo',
      'profilePhoto',
      'profile_image',
      'profileImage',
      'profile_picture',
      'profilePicture',
      'profile_photo_url',
      'profilePhotoUrl',
      'profile_image_url',
      'profileImageUrl',
      'user_avatar',
      'userAvatar',
      'user_photo',
      'userPhoto',
      'user_image',
      'userImage',
      'creator_photo_url',
      'creatorPhotoUrl',
      'creator_photo',
      'creatorPhoto',
      'author_avatar',
      'authorAvatar',
      'dp',
      'display_picture',
      'displayPicture',
      'media_url',
      'mediaUrl',
      'url',
      'URL',
      'download_url',
      'downloadUrl',
      'file_url',
      'fileUrl',
      'storage_url',
      'storageUrl',
      'img_url',
      'imgUrl',
      'img',
      'IMG',
      'post_photo',
      'postPhoto',
      'post_image',
      'postImage',
      'sender_photo',
      'senderPhoto',
      'visitor_photo_url',
      'visitorPhotoUrl',
      'vouched_by_avatar',
      'feed_photo_url',
      'feedPhotoUrl',
      'avatar',
      'avatar_url',
      'avatarUrl',
      'image',
      'photo',
    ];

    for (final k in base64CandidateKeys) {
      final val = map[k];
      if (val != null) {
        final decoded = tryDecodeBase64(val);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    }

    // 3. Nested objects (including admin panel nested envelopes)
    for (final nestedKey in [
      'profile',
      'user',
      'member',
      'data',
      'media',
      'family_details',
      'lineage_details',
    ]) {
      if (map[nestedKey] is Map) {
        final m = map[nestedKey] as Map;
        for (final k in base64CandidateKeys) {
          final val = m[k];
          if (val != null) {
            final decoded = tryDecodeBase64(val);
            if (decoded != null && decoded.isNotEmpty) return decoded;
          }
        }
      }
    }
  }

  // 4. Duck-typing for any model or custom class with imageBytes, photoBytes, photoUrl, or imageUrl
  try {
    final dynamic dyn = input;
    try {
      if (dyn.imageBytes != null) {
        final b = dyn.imageBytes;
        if (b is Uint8List && b.isNotEmpty) return b;
        if (b is List<int> && b.isNotEmpty) return Uint8List.fromList(b);
      }
    } catch (_) {}
    try {
      if (dyn.photoBytes != null) {
        final b = dyn.photoBytes;
        if (b is Uint8List && b.isNotEmpty) return b;
        if (b is List<int> && b.isNotEmpty) return Uint8List.fromList(b);
      }
    } catch (_) {}
    try {
      if (dyn.photoUrl != null) {
        final decoded = tryDecodeBase64(dyn.photoUrl);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}
    try {
      if (dyn.imageUrl != null) {
        final decoded = tryDecodeBase64(dyn.imageUrl);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}
    try {
      if (dyn.feedPhotoUrl != null) {
        final decoded = tryDecodeBase64(dyn.feedPhotoUrl);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}
    try {
      if (dyn.photo != null) {
        final decoded = tryDecodeBase64(dyn.photo);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}
    try {
      if (dyn.extraData != null && dyn.extraData is Map) {
        final decoded = getSafePhotoBytes(dyn.extraData);
        if (decoded != null && decoded.isNotEmpty) return decoded;
      }
    } catch (_) {}
  } catch (_) {}

  if (input is String) {
    final decoded = tryDecodeBase64(input);
    if (decoded != null && decoded.isNotEmpty) return decoded;
  }

  return null;
}

/// Helper utility to safely extract and validate profile photo URLs from any source
/// (UserProfile objects, Firestore document Maps, nested fields, model instances, or direct URL strings).
String getSafePhotoUrl(
  dynamic input, {
  Map<String, dynamic>? rawProfileData,
  String fallback = '',
}) {
  if (input == null && rawProfileData == null) return fallback;

  // 1. Direct String input
  if (input is String) {
    if (_isValidPhotoString(input)) return resolveGsUrl(input.trim());
  }

  // 2. UserProfile instance
  if (input is UserProfile) {
    if (_isValidPhotoString(input.photoUrl)) {
      return resolveGsUrl(input.photoUrl.trim());
    }
    if (_isValidPhotoString(input.fullLengthPhotoUrl)) {
      return resolveGsUrl(input.fullLengthPhotoUrl!.trim());
    }
    for (final extra in input.additionalPhotos) {
      if (_isValidPhotoString(extra)) {
        return resolveGsUrl(extra.trim());
      }
    }
    if (input.rawProfileData != null) {
      final fromRaw = getSafePhotoUrl(input.rawProfileData, fallback: '');
      if (fromRaw.isNotEmpty) return fromRaw;
    }
  }

  // 3. Map (Firestore document, raw map, or rawProfileData)
  final Map? map = (input is Map) ? input : rawProfileData;
  if (map != null) {
    const candidateKeys = [
      'photo_url',
      'photoUrl',
      'profile_photo_url',
      'profilePhotoUrl',
      'image_url',
      'imageUrl',
      'profile_image',
      'profileImage',
      'profile_image_url',
      'profileImageUrl',
      'profile_picture',
      'profilePicture',
      'profile_picture_url',
      'profilePictureUrl',
      'profile_photo',
      'profilePhoto',
      'photo',
      'user_photo',
      'userPhoto',
      'user_image',
      'userImage',
      'user_avatar',
      'userAvatar',
      'creator_photo_url',
      'creatorPhotoUrl',
      'creator_photo',
      'creatorPhoto',
      'author_avatar',
      'authorAvatar',
      'author_photo_url',
      'authorPhotoUrl',
      'photo_path',
      'photoPath',
      'image_path',
      'imagePath',
      'profile_image_path',
      'profileImagePath',
      'dp',
      'display_picture',
      'displayPicture',
      'photoBase64',
      'photo_base64',
      'imageBase64',
      'image_base64',
      'base64',
      'photo_data',
      'photoData',
      'image_data',
      'imageData',
      'media_url',
      'mediaUrl',
      'url',
      'URL',
      'download_url',
      'downloadUrl',
      'file_url',
      'fileUrl',
      'storage_url',
      'storageUrl',
      'img_url',
      'imgUrl',
      'img',
      'IMG',
      'post_image_url',
      'postImageUrl',
      'post_photo',
      'postPhoto',
      'post_image',
      'postImage',
      'feed_photo_url',
      'feedPhotoUrl',
      'sender_photo',
      'senderPhoto',
      'visitor_photo_url',
      'visitorPhotoUrl',
      'vouched_by_avatar',
      'avatar_url',
      'avatarUrl',
      'avatar',
      'picture',
      'pic',
      'image',
      'IMAGE',
      'full_length_photo_url',
      'fullLengthPhotoUrl',
      'full_size_photo_url',
      'fullSizePhotoUrl',
      'confidential_photo_url',
      'confidentialPhotoUrl',
    ];

    for (final key in candidateKeys) {
      final val = map[key];
      if (_isValidPhotoString(val)) {
        return resolveGsUrl(val.toString().trim());
      }
    }

    // Check list fields: 'photos', 'photo_urls', 'additional_photos', 'additionalPhotos'
    const listKeys = [
      'photos',
      'photo_urls',
      'photoUrls',
      'additional_photos',
      'additionalPhotos',
      'images',
      'image_urls',
      'user_photos',
      'photoList',
      'photo_list',
    ];

    for (final lk in listKeys) {
      final listVal = map[lk];
      if (listVal is List && listVal.isNotEmpty) {
        for (final item in listVal) {
          if (_isValidPhotoString(item)) {
            return resolveGsUrl(item.toString().trim());
          }
        }
      }
    }

    // Check nested objects (family_details, lineage_details, media, profile, user, member, data)
    for (final nestedKey in [
      'profile',
      'user',
      'member',
      'data',
      'family_details',
      'lineage_details',
      'media',
    ]) {
      if (map[nestedKey] is Map) {
        final nestedMap = map[nestedKey] as Map;
        for (final key in candidateKeys) {
          final val = nestedMap[key];
          if (_isValidPhotoString(val)) return resolveGsUrl(val.toString().trim());
        }
      }
    }
  }

  // 4. Duck-typing for custom model classes (e.g. PersonModel, StatusPost, StatusItem)
  try {
    final dynamic dyn = input;
    try {
      if (dyn.photoUrl != null && _isValidPhotoString(dyn.photoUrl.toString())) {
        return resolveGsUrl(dyn.photoUrl.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.imageUrl != null && _isValidPhotoString(dyn.imageUrl.toString())) {
        return resolveGsUrl(dyn.imageUrl.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.feedPhotoUrl != null && _isValidPhotoString(dyn.feedPhotoUrl.toString())) {
        return resolveGsUrl(dyn.feedPhotoUrl.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.creatorPhotoUrl != null && _isValidPhotoString(dyn.creatorPhotoUrl.toString())) {
        return resolveGsUrl(dyn.creatorPhotoUrl.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.photo != null && _isValidPhotoString(dyn.photo.toString())) {
        return resolveGsUrl(dyn.photo.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.image != null && _isValidPhotoString(dyn.image.toString())) {
        return resolveGsUrl(dyn.image.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.avatar != null && _isValidPhotoString(dyn.avatar.toString())) {
        return resolveGsUrl(dyn.avatar.toString().trim());
      }
    } catch (_) {}
    try {
      if (dyn.extraData != null && dyn.extraData is Map) {
        final fromExtra = getSafePhotoUrl(dyn.extraData, fallback: '');
        if (fromExtra.isNotEmpty) return fromExtra;
      }
    } catch (_) {}
  } catch (_) {}

  // 5. Secondary check: if input was UserProfile and rawProfileData was also supplied
  if (input is UserProfile && rawProfileData != null) {
    return getSafePhotoUrl(rawProfileData, fallback: fallback);
  }

  return fallback;
}

bool _isValidPhotoString(dynamic value) {
  if (value == null) return false;
  if (value is Uint8List || value is List<int>) return true;
  final str = _cleanQuotes(value.toString());
  if (str.isEmpty) return false;
  final lower = str.toLowerCase();
  if (lower == 'null' ||
      lower == 'undefined' ||
      lower == 'none' ||
      lower == 'nil' ||
      lower == 'false' ||
      lower == 'placeholder' ||
      lower == 'n/a' ||
      lower == '0' ||
      lower.contains('placeholder') ||
      lower.contains('default_avatar') ||
      lower.contains('no_photo') ||
      lower.contains('no_image')) {
    return false;
  }

  // Reject local device file paths that cannot be resolved across devices
  if (lower.startsWith('file://') ||
      lower.startsWith('file:/') ||
      lower.startsWith('/data/') ||
      lower.startsWith('/storage/emulated/') ||
      lower.startsWith('/private/var/') ||
      (lower.startsWith('/users/') && (lower.contains('/documents/') || lower.contains('/library/') || lower.contains('/desktop/'))) ||
      lower.startsWith('c:\\') ||
      lower.startsWith('d:\\') ||
      RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(str)) {
    return false;
  }

  // Must be a valid network URL, cloud storage ref, data URI, base64, or flutter asset
  if (lower.startsWith('http://') ||
      lower.startsWith('https://') ||
      lower.startsWith('//') ||
      lower.startsWith('gs://') ||
      lower.startsWith('data:image') ||
      lower.startsWith('data:application') ||
      lower.startsWith('blob:') ||
      lower.startsWith('assets/')) {
    return true;
  }

  // Accept valid Firebase Storage relative folder paths
  const validFolders = [
    'profiles/',
    'profile_photos/',
    'feed_photos/',
    'tharavadu_photos/',
    'user_identity_documents/',
    'users/',
    'members/',
    'uploads/',
    'photos/',
    'images/',
    'avatar/',
    'avatars/',
    'user_photos/',
    'status_photos/',
    'stories/',
    'documents/',
    'identity_docs/',
    'community/',
    'posts/',
  ];
  String cleanRel = lower;
  while (cleanRel.startsWith('/')) {
    cleanRel = cleanRel.substring(1).trim();
  }
  if (validFolders.any((f) => cleanRel.startsWith(f))) {
    return true;
  }

  // Accept relative paths with standard image extensions (.jpg, .png, .webp, etc.)
  if (RegExp(r'\.(jpe?g|png|webp|gif|bmp|heic)(\?.*)?$', caseSensitive: false).hasMatch(str)) {
    return true;
  }

  // Fallback: if it contains http or https protocol
  if (lower.contains('http://') || lower.contains('https://')) {
    return true;
  }

  // Base64 string fallback (strips whitespace, checks length and valid chars)
  final clean = str.replaceAll(RegExp(r'[\s\r\n\t]+'), '');
  if (clean.length > 30 &&
      (clean.startsWith('/9j/') ||
          clean.startsWith('iVBOR') ||
          clean.startsWith('R0lGOD') ||
          clean.startsWith('UklGR') ||
          RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(clean))) {
    return true;
  }

  return false;
}

/// Helper utility to safely provide an ImageProvider with local disk caching
/// (for CircleAvatar, DecorationImage, etc.) that handles offline states cleanly without crashing.
ImageProvider? getSafeImageProvider(
  dynamic input, {
  Map<String, dynamic>? rawProfileData,
  ImageProvider? fallback,
}) {
  final bytes = getSafePhotoBytes(input, rawProfileData: rawProfileData);
  if (bytes != null && bytes.isNotEmpty) {
    return MemoryImage(bytes);
  }

  final url = getSafePhotoUrl(input, rawProfileData: rawProfileData);
  if (url.isEmpty || FailedImageCacheHelper.isUrlFailed(url)) return fallback;
  if (url.startsWith('assets/')) return AssetImage(url);
  try {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return CachedNetworkImageProvider(
        url,
        errorListener: (e) {
          FailedImageCacheHelper.markUrlFailed(url);
          debugPrint('[PhotoHelper] Offline/cached image load notice: $e');
        },
      );
    }
    return NetworkImage(url);
  } catch (_) {
    try {
      return NetworkImage(url);
    } catch (_) {
      return fallback;
    }
  }
}

/// Helper facade class providing photo permission utilities
class PhotoHelper {
  PhotoHelper._();

  static bool isPhotoAccessAllowed({
    required UserProfile? viewer,
    required UserProfile? targetProfile,
  }) =>
      phIsPhotoAccessAllowed(viewer: viewer, targetProfile: targetProfile);

  static bool isPhotoAccessAllowedForMap({
    required UserProfile? viewer,
    required Map<String, dynamic> targetMap,
  }) =>
      phIsPhotoAccessAllowedForMap(viewer: viewer, targetMap: targetMap);
}

/// Helper to parse string list from dynamic object
List<String> _parsePhotoAllowedList(dynamic l) {
  if (l is List) {
    return l
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return [];
}

/// Determines if viewer has permission to view targetProfile's clear photo.
/// When targetProfile.photoAllowedUids is non-empty, ONLY profile owner, admins,
/// and users listed in photoAllowedUids can view clear photos.
bool isPhotoAccessAllowed({
  required UserProfile? viewer,
  required UserProfile? targetProfile,
}) => phIsPhotoAccessAllowed(viewer: viewer, targetProfile: targetProfile);

bool phIsPhotoAccessAllowed({
  required UserProfile? viewer,
  required UserProfile? targetProfile,
}) {
  if (targetProfile == null) return true;
  final photoAllowed = targetProfile.photoAllowedUids.isNotEmpty
      ? targetProfile.photoAllowedUids
      : _parsePhotoAllowedList(
          targetProfile.rawProfileData?['photo_allowed_uids'] ??
              targetProfile.rawProfileData?['photoAllowedUids'] ??
              targetProfile.rawProfileData?['photo_allowed'],
        );

  if (photoAllowed.isEmpty) return true;
  if (viewer == null) return false;

  final viewerEmail = CanonicalIdentity.normalizeEmail(viewer.email);
  final viewerUid = CanonicalIdentity.resolveEmailUid(
    email: viewer.email,
    fallbackUid: viewer.id,
    rawData: viewer.rawProfileData,
  );

  final targetEmail = CanonicalIdentity.normalizeEmail(targetProfile.email);
  final targetUid = CanonicalIdentity.resolveEmailUid(
    email: targetProfile.email,
    fallbackUid: targetProfile.id,
    rawData: targetProfile.rawProfileData,
  );

  // 1. Profile Owner
  if (viewerUid.isNotEmpty &&
      viewerUid.toLowerCase() == targetUid.toLowerCase()) {
    return true;
  }
  if (viewerEmail.isNotEmpty &&
      viewerEmail.toLowerCase() == targetEmail.toLowerCase()) {
    return true;
  }

  // 2. Admin
  if (viewer.isAdmin ||
      viewer.role == 'admin' ||
      viewer.rawProfileData?['is_admin'] == true ||
      viewer.rawProfileData?['isAdmin'] == true) {
    return true;
  }

  // 3. Whitelisted Viewer
  final isWhitelisted = photoAllowed.any((rawUid) {
    final norm = CanonicalIdentity.normalizeEmail(rawUid);
    final target = norm.isNotEmpty ? norm : rawUid.trim().toLowerCase();
    return (viewerUid.isNotEmpty && viewerUid.toLowerCase() == target) ||
        (viewerEmail.isNotEmpty && viewerEmail.toLowerCase() == target) ||
        (viewer.id.isNotEmpty && viewer.id.toLowerCase() == target);
  });

  return isWhitelisted;
}

/// Determines if viewer has permission to view targetMap's clear photo.
bool isPhotoAccessAllowedForMap({
  required UserProfile? viewer,
  required Map<String, dynamic> targetMap,
}) => phIsPhotoAccessAllowedForMap(viewer: viewer, targetMap: targetMap);

bool phIsPhotoAccessAllowedForMap({
  required UserProfile? viewer,
  required Map<String, dynamic> targetMap,
}) {
  final photoAllowed = _parsePhotoAllowedList(
    targetMap['photo_allowed_uids'] ??
        targetMap['photoAllowedUids'] ??
        targetMap['photo_allowed'],
  );

  if (photoAllowed.isEmpty) return true;
  if (viewer == null) return false;

  final viewerEmail = CanonicalIdentity.normalizeEmail(viewer.email);
  final viewerUid = CanonicalIdentity.resolveEmailUid(
    email: viewer.email,
    fallbackUid: viewer.id,
    rawData: viewer.rawProfileData,
  );

  final targetEmail = CanonicalIdentity.normalizeEmail(
    targetMap['email']?.toString() ?? targetMap['email_uid']?.toString(),
  );
  final targetUid = CanonicalIdentity.resolveEmailUid(
    email: targetEmail,
    fallbackUid: (targetMap['id'] ?? targetMap['uid'] ?? '').toString(),
    rawData: targetMap,
  );

  if (viewerUid.isNotEmpty &&
      viewerUid.toLowerCase() == targetUid.toLowerCase()) {
    return true;
  }
  if (viewerEmail.isNotEmpty &&
      viewerEmail.toLowerCase() == targetEmail.toLowerCase()) {
    return true;
  }

  if (viewer.isAdmin ||
      viewer.role == 'admin' ||
      viewer.rawProfileData?['is_admin'] == true ||
      viewer.rawProfileData?['isAdmin'] == true) {
    return true;
  }

  final isWhitelisted = photoAllowed.any((rawUid) {
    final norm = CanonicalIdentity.normalizeEmail(rawUid);
    final target = norm.isNotEmpty ? norm : rawUid.trim().toLowerCase();
    return (viewerUid.isNotEmpty && viewerUid.toLowerCase() == target) ||
        (viewerEmail.isNotEmpty && viewerEmail.toLowerCase() == target) ||
        (viewer.id.isNotEmpty && viewer.id.toLowerCase() == target);
  });

  return isWhitelisted;
}
