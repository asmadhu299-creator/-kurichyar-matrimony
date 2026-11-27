import 'models.dart';
import 'status_category.dart';

/// Single Story Item within a Tharavadu story group.
class TharavaduStoryItem {
  final String id;
  final String authorId;
  final int clanId;
  final String clanName;
  final String? clanImageUrl;
  final String content;
  final String? mediaUrl;
  final bool isVideo;
  final DateTime createdAt;
  final StatusCategory? category;
  final String creatorName;
  final String? moiety; // 'PANTHI' or 'BANDHU'
  final int viewCount;

  const TharavaduStoryItem({
    required this.id,
    this.authorId = '',
    required this.clanId,
    required this.clanName,
    this.clanImageUrl,
    required this.content,
    this.mediaUrl,
    this.isVideo = false,
    required this.createdAt,
    this.category,
    this.creatorName = 'തറവാട് അംഗം',
    this.moiety,
    this.viewCount = 0,
  });

  bool get isPanthi => moiety == 'PANTHI';
  bool get isBandhu => moiety == 'BANDHU';

  bool get isExpired =>
      DateTime.now().difference(createdAt).inHours >= 24;

  Duration get timeRemaining {
    final expiry = createdAt.add(const Duration(hours: 24));
    final diff = expiry.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}

/// A group of stories belonging to a single Tharavadu.
class TharavaduStoryGroup {
  final int clanId;
  final Clan clan;
  final List<TharavaduStoryItem> stories;
  final bool hasUnviewed;

  const TharavaduStoryGroup({
    required this.clanId,
    required this.clan,
    required this.stories,
    required this.hasUnviewed,
  });
}
