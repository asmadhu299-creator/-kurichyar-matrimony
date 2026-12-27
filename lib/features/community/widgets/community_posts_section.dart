import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../models/community_post.dart';
import 'community_category_helper.dart';
import 'community_section_card.dart';

/// Live Firestore-backed post section filtered by category.
class CommunityPostsSection extends StatelessWidget {
  final IconData icon;
  final String titleKey;
  final String category;
  final String emptyKey;
  final List<CommunityPost> posts;
  final Widget? footer;

  const CommunityPostsSection({
    super.key,
    required this.icon,
    required this.titleKey,
    required this.category,
    required this.emptyKey,
    required this.posts,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final items = category == 'all'
        ? posts
        : posts.where((p) => p.category == category).toList();
    return CommunitySectionCard(
      icon: icon,
      title: AppStrings.of(context, titleKey),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty)
            Text(
              AppStrings.of(context, emptyKey),
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155)),
            )
          else
            for (final post in items) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: post.isPinned
                      ? const Color(0xFFFFFBEB)
                      : (post.category == 'obituary'
                          ? const Color(0xFFF1F5F9)
                          : const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: post.isPinned
                        ? const Color(0xFFF59E0B)
                        : (post.category == 'obituary'
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFFE2E8F0)),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(post.title,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A))),
                      ),
                      if (post.isPinned)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: const Color(0xFFB45309),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(AppStrings.of(context, 'commPinnedBadge'),
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ]),
                    if (post.body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(post.body,
                          style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF1E293B),
                              height: 1.4)),
                    ],
                    if (post.category == 'obituary' &&
                        post.tharavad.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          '${AppStrings.of(context, 'commTharavad')}: ${post.tharavad}',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF000080)),
                        ),
                      ),
                    ],
                    if (post.allPhotos.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 92,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: post.allPhotos.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (_, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(post.allPhotos[i],
                                width: 112,
                                height: 92,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink()),
                          ),
                        ),
                      ),
                    ],
                    if (post.eventDate.isNotEmpty ||
                        post.venue.isNotEmpty ||
                        post.startAt != null ||
                        post.endAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                          [
                            CommunityCategoryHelper.label(
                                context, post.category),
                            if (post.startAt != null)
                              post.category == 'obituary'
                                  ? CommunityCategoryHelper.formatDay(
                                      post.startAt!)
                                  : CommunityCategoryHelper.formatDate(
                                      post.startAt!),
                            if (post.category != 'obituary' &&
                                post.endAt != null)
                              CommunityCategoryHelper.formatDate(post.endAt!),
                            if (post.eventDate.isNotEmpty) post.eventDate,
                            if (post.venue.isNotEmpty) post.venue,
                          ].join(' • '),
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF000080))),
                    ],
                  ],
                ),
              ),
            ],
          if (footer != null) footer!,
        ],
      ),
    );
  }
}
