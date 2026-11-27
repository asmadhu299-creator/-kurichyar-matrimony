import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../models/status_category.dart';
import '../kurichiyar_clan_engine.dart';
import '../utils/mock_data.dart';
import '../../features/clan_feed/tharavadu_list.dart';
import 'matching_service.dart';
import 'supabase_story_service.dart';
import '../models/tharavadu_story_model.dart';

export '../models/tharavadu_story_model.dart';

/// Service managing Tharavadu Stories with 24-hour expiry and viewed state tracking.
class TharavaduStoriesService extends ChangeNotifier {
  static final TharavaduStoriesService _instance =
      TharavaduStoriesService._internal();
  static TharavaduStoriesService get instance => _instance;

  TharavaduStoriesService._internal() {
    _loadViewedStories();
  }

  static const String _kViewedStoriesKey = 'viewed_tharavadu_story_ids';
  final Set<String> _viewedStoryIds = {};
  bool _isInitialized = false;

  final Map<int, List<TharavaduStoryItem>> _storiesByClan = {};
  List<TharavaduStoryGroup> _cachedGroups = [];

  Set<String> get viewedStoryIds => Set.unmodifiable(_viewedStoryIds);
  bool get isInitialized => _isInitialized;
  List<TharavaduStoryGroup> get cachedGroups => _cachedGroups;

  List<TharavaduStoryItem> getStoriesForClan(int clanId) => _storiesByClan[clanId] ?? [];
  bool hasActiveStoriesForClan(int clanId) => (_storiesByClan[clanId]?.isNotEmpty ?? false);

  TharavaduStoryGroup? getGroupForClan(int clanId) {
    try {
      return _cachedGroups.firstWhere((g) => g.clanId == clanId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadViewedStories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kViewedStoriesKey);
      if (list != null) {
        _viewedStoryIds.addAll(list);
      }
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading viewed story IDs: $e');
    }
  }

  bool isStoryViewed(String storyId) => _viewedStoryIds.contains(storyId);

  bool isGroupAllViewed(List<TharavaduStoryItem> stories) {
    if (stories.isEmpty) return true;
    return stories.every((s) => _viewedStoryIds.contains(s.id));
  }

  Future<void> markStoryViewed(String storyId) async {
    if (storyId.isEmpty || _viewedStoryIds.contains(storyId)) return;
    _viewedStoryIds.add(storyId);
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kViewedStoriesKey, _viewedStoryIds.toList());
    } catch (e) {
      debugPrint('Error saving viewed story ID: $e');
    }
  }

  /// Uploads a story via SupabaseStoryService and immediately refreshes active stories.
  Future<bool> uploadStory({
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
    final success = await SupabaseStoryService.instance.postStory(
      authorId: authorId,
      authorName: authorName,
      clanId: clanId,
      clanName: clanName,
      content: content,
      mediaUrl: mediaUrl,
      mediaUrls: mediaUrls,
      category: category,
      textGradientIndex: textGradientIndex,
      moiety: moiety,
    );

    if (success) {
      await fetchActiveStories();
      notifyListeners();
    }
    return success;
  }

  /// Determines if a story should be visible to the user based on Kurichiyar moiety rules.
  static bool isStoryVisibleToUser(TharavaduStoryItem story, UserProfile? user) {
    if (user == null) return true;

    // 1. Author ALWAYS sees their own status (to view own updates and views counter)
    String currentUserId = user.id;
    try {
      if (Firebase.apps.isNotEmpty) {
        currentUserId = FirebaseAuth.instance.currentUser?.uid ?? user.id;
      }
    } catch (_) {}
    if (story.authorId.isNotEmpty && (story.authorId == currentUserId || story.authorId == user.id)) {
      return true;
    }

    // 2. Stories from the user's own maternal Tharavadu are always visible (clan notices/celebrations)
    if (user.motherClanId > 0 && story.clanId == user.motherClanId) {
      return true;
    }
    final userMotherTharavad = (user.motherTharavadu ?? user.mothersTarawad ?? user.tharavaduName).trim().toLowerCase();
    if (userMotherTharavad.isNotEmpty &&
        (story.clanName.trim().toLowerCase().contains(userMotherTharavad) ||
         userMotherTharavad.contains(story.clanName.trim().toLowerCase()))) {
      return true;
    }

    // 3. User's moiety resolution ('PANTHI' or 'BANDHU')
    final userMoiety = MatchingService.resolveUserMoiety(user).toUpperCase();
    if (userMoiety != 'PANTHI' && userMoiety != 'BANDHU') {
      return true; // No restriction if user has unassigned moiety / guest
    }

    // 4. Story's moiety resolution
    String storyMoiety = (story.moiety ?? '').toUpperCase();
    if (storyMoiety != 'PANTHI' && storyMoiety != 'BANDHU') {
      final clan = getClanById(story.clanId);
      if (clan != null) {
        storyMoiety = clan.isBandhu ? 'BANDHU' : 'PANTHI';
      } else {
        storyMoiety = KurichiyarClanEngine.getMoiety(story.clanName);
      }
    }

    // Traditional Kurichiyar matrimonial & community exogamy rule:
    // Panthi members see Bandhu stories, Bandhu members see Panthi stories
    return storyMoiety != userMoiety;
  }

  /// Fetches active stories created within the last 24 hours.
  DocumentSnapshot? _lastStoryDocument;
  DocumentSnapshot? get lastStoryDocument => _lastStoryDocument;

  /// Fetches active stories created strictly within the last 24 hours from Supabase & Firestore,
  /// automatically filtered according to Kurichiyar moiety and community rules.
  Future<List<TharavaduStoryGroup>> fetchActiveStories({
    UserProfile? currentUser,
    DocumentSnapshot? lastDocument,
    int limit = 20,
  }) async {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    final Map<String, TharavaduStoryItem> storiesMap = {};

    // 1. Fetch from Supabase REST Database
    try {
      final supabaseItems = await SupabaseStoryService.instance.fetchSupabaseActiveStories();
      for (final item in supabaseItems) {
        if (!item.isExpired) {
          final clan = getClanById(item.clanId);
          final resolvedMoiety = item.moiety ??
              (clan != null ? (clan.isBandhu ? 'BANDHU' : 'PANTHI') : null);

          storiesMap[item.id] = TharavaduStoryItem(
            id: item.id,
            authorId: item.authorId,
            clanId: item.clanId,
            clanName: clan?.displayName ?? item.clanName,
            clanImageUrl: clan?.imageUrl,
            content: item.content,
            mediaUrl: item.mediaUrl,
            isVideo: item.isVideo,
            createdAt: item.createdAt,
            category: item.category,
            creatorName: item.creatorName,
            moiety: resolvedMoiety,
            viewCount: item.viewCount,
          );
        }
      }
    } catch (se) {
      debugPrint('[TharavaduStoriesService] Supabase story fetch note: $se');
    }

    // 2. Fetch from Firestore 'stories' collection with 24-hr cutoff and pagination
    try {
      Query firestoreQuery = FirebaseFirestore.instance
          .collection('stories')
          .where('created_at', isGreaterThanOrEqualTo: Timestamp.fromDate(cutoff))
          .orderBy('created_at', descending: true)
          .limit(limit);

      if (lastDocument != null) {
        firestoreQuery = firestoreQuery.startAfterDocument(lastDocument);
      }

      final snap = await firestoreQuery.get(
        const GetOptions(source: Source.serverAndCache),
      );

      if (snap.docs.isNotEmpty) {
        _lastStoryDocument = snap.docs.last;
        for (final doc in snap.docs) {
          final data = Map<String, dynamic>.from(doc.data() as Map);
          final id = doc.id;
          final clanId = (data['clan_id'] as int?) ?? 1;
          final clan = getClanById(clanId);
          final text = (data['text'] ?? data['content'] ?? data['caption'] ?? '').toString();
          final mediaUrl = data['media_url'] as String?;
          final isVideo = data['is_video'] == true;
          final createdAt = data['created_at'] is Timestamp
              ? (data['created_at'] as Timestamp).toDate()
              : (DateTime.tryParse(data['created_at']?.toString() ?? '') ?? DateTime.now());
          final categoryRaw = data['category'] ?? data['post_type'];
          final cat = StatusCategory.fromString(categoryRaw?.toString()) ?? StatusCategory.fromString(text);
          final rawMoiety = data['moiety']?.toString() ??
              (clan != null ? (clan.isBandhu ? 'BANDHU' : 'PANTHI') : null);
          final viewCount = (data['view_count'] as int?) ??
              (data['viewers'] is List ? (data['viewers'] as List).length : 0);

          if (createdAt.isAfter(cutoff)) {
            final authorId = (data['author_id'] ??
                    data['creator_id'] ??
                    data['user_id'] ??
                    data['sender_id'] ??
                    '')
                .toString();
            storiesMap[id] = TharavaduStoryItem(
              id: id,
              authorId: authorId,
              clanId: clanId,
              clanName: clan?.displayName ?? 'തറവാട്',
              clanImageUrl: clan?.imageUrl,
              content: text,
              mediaUrl: mediaUrl,
              isVideo: isVideo,
              createdAt: createdAt,
              category: cat,
              creatorName: data['sender_name']?.toString() ?? 'അംഗം',
              moiety: rawMoiety,
              viewCount: viewCount,
            );
          }
        }
      }
    } catch (fe) {
      debugPrint('Firestore active stories query notice: $fe');
    }

    final List<TharavaduStoryItem> fetchedItems = storiesMap.values.toList();

    // Strictly rely on real stories; no demo fallbacks

    // Filter stories strictly matching user's moiety/community rules
    final resolvedUser = currentUser ?? MockData().currentUser;
    final List<TharavaduStoryItem> visibleItems = fetchedItems
        .where((item) => isStoryVisibleToUser(item, resolvedUser))
        .toList();

    // Group filtered stories by clanId
    _storiesByClan.clear();
    for (final item in visibleItems) {
      _storiesByClan.putIfAbsent(item.clanId, () => []).add(item);
    }

    final List<TharavaduStoryGroup> groups = [];
    for (final entry in _storiesByClan.entries) {
      final clan = getClanById(entry.key) ??
          Clan(
            id: entry.key,
            name: entry.value.first.clanName,
            nameMl: entry.value.first.clanName,
            nameEn: 'Tharavadu ${entry.key}',
            type: 'pandi',
            location: 'Wayanad',
          );
      final hasUnviewed = !isGroupAllViewed(entry.value);
      groups.add(
        TharavaduStoryGroup(
          clanId: entry.key,
          clan: clan,
          stories: entry.value,
          hasUnviewed: hasUnviewed,
        ),
      );
    }

    // Sort so Tharavadus with unviewed stories appear first
    groups.sort((a, b) {
      if (a.hasUnviewed && !b.hasUnviewed) return -1;
      if (!a.hasUnviewed && b.hasUnviewed) return 1;
      return a.clan.displayName.compareTo(b.clan.displayName);
    });

    _cachedGroups = groups;
    return groups;
  }

}
