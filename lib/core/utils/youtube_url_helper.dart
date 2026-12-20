/// Safe parser and normalizer for YouTube watch, Shorts, embed, live, and `youtu.be` URLs.
class YouTubeUrlHelper {
  YouTubeUrlHelper._();

  static final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

  static const Set<String> _youtubeHosts = {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtu.be',
    'www.youtu.be',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  };

  /// Extracts a valid 11-character YouTube video ID from [rawUrl], or returns `null`.
  static String? extractVideoId(String? rawUrl) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty) return null;

    if (_videoIdPattern.hasMatch(trimmed)) {
      return trimmed;
    }

    final withScheme = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(withScheme);
    if (uri == null) return null;

    final host = uri.host.toLowerCase().trim();
    if (!_youtubeHosts.contains(host)) return null;

    String? candidate;
    if (host == 'youtu.be' || host == 'www.youtu.be') {
      if (uri.pathSegments.isNotEmpty) {
        candidate = uri.pathSegments.first.trim();
      }
    } else {
      final vParam = uri.queryParameters['v']?.trim();
      if (vParam != null && vParam.isNotEmpty) {
        candidate = vParam;
      } else if (uri.pathSegments.length >= 2) {
        final section = uri.pathSegments[0].toLowerCase().trim();
        if (section == 'shorts' ||
            section == 'embed' ||
            section == 'live' ||
            section == 'v') {
          candidate = uri.pathSegments[1].trim();
        }
      }
    }

    if (candidate == null || !_videoIdPattern.hasMatch(candidate)) {
      return null;
    }
    return candidate;
  }

  /// Returns `true` when [rawUrl] resolves to a valid YouTube video ID.
  static bool isValidYoutubeUrl(String? rawUrl) =>
      extractVideoId(rawUrl) != null;

  /// Returns canonical `https://www.youtube.com/watch?v=<id>` URL, or `null` if invalid.
  static String? normalizeWatchUrl(String? rawUrl) {
    final id = extractVideoId(rawUrl);
    if (id == null) return null;
    return 'https://www.youtube.com/watch?v=$id';
  }

  /// Returns the HTTPS YouTube HQ thumbnail URL for [rawUrl], or `null` if invalid.
  static String? thumbnailUrl(String? rawUrl) {
    final id = extractVideoId(rawUrl);
    if (id == null) return null;
    return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
  }
}
