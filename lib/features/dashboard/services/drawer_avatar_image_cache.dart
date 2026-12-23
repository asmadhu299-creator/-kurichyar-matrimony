import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/photo_helper.dart';

/// In-memory ImageProvider cache for the Drawer avatar (HTTPS + base64 data URIs).
class DrawerAvatarImageCache {
  DrawerAvatarImageCache._();
  static final DrawerAvatarImageCache instance = DrawerAvatarImageCache._();

  final Map<String, ImageProvider> _providers = {};

  ImageProvider? providerFor(String url) {
    final clean = url.trim();
    if (clean.startsWith('http')) {
      return _providers.putIfAbsent(clean, () => CachedNetworkImageProvider(clean));
    }
    if (!clean.startsWith('data:image')) return null;
    final cached = _providers[clean];
    if (cached != null) return cached;
    final bytes = tryDecodeBase64(clean);
    return bytes == null ? null : (_providers[clean] = MemoryImage(bytes));
  }

  void precache(String url, BuildContext? context) {
    final provider = providerFor(url);
    if (provider != null && context != null && context.mounted) {
      precacheImage(provider, context, onError: (_, __) {});
    }
  }

  void clear() => _providers.clear();
}
