import 'package:flutter/material.dart';
import '../../features/profile_detail/profile_detail_page.dart';

/// Dynamic route generator handling `/profile_detail` and `/profile/<id>` deep links.
Route<dynamic>? onGenerateAppRoute(RouteSettings settings) {
  final name = settings.name;
  if (name == null) return null;
  if (name == '/profile_detail') {
    return MaterialPageRoute(
      builder: (_) => ProfileDetailPage(profileId: settings.arguments as String),
      settings: settings,
    );
  }
  final uri = Uri.tryParse(name);
  if (uri != null &&
      uri.pathSegments.length >= 2 &&
      (uri.pathSegments[0] == 'profile' || uri.pathSegments[0] == 'p')) {
    final profileId = uri.pathSegments[1].replaceAll('km-2026-', '');
    return MaterialPageRoute(
      builder: (_) => ProfileDetailPage(profileId: profileId),
      settings: settings,
    );
  }
  return null;
}
