import 'package:flutter/material.dart';
import 'models/community_post.dart';
import 'widgets/community_info_sections.dart';
import 'widgets/community_moiety_card.dart';
import 'widgets/community_posts_section.dart';
import 'widgets/community_share_install_card.dart';
import 'widgets/community_submission_card.dart';

/// Clean, high-contrast light-UI mobile "സമുദായം" tab (NO 57-tharavadu directory or TTS).
class CommunityTabScreen extends StatelessWidget {
  const CommunityTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF8FAFC),
      child: StreamBuilder<List<CommunityPost>>(
        stream: CommunityPost.watchAll(activeOnly: true),
        builder: (context, snapshot) {
          final posts = snapshot.data ?? const <CommunityPost>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
            children: [
              // Live approved & unexpired community feed (NO private phone numbers)
              CommunityPostsSection(
                icon: Icons.campaign_outlined,
                titleKey: 'commSec1Title',
                category: 'all',
                emptyKey: 'commFeedEmpty',
                posts: posts,
              ),
              const CommunitySubmissionCard(),
              const CommunityMoietyCard(),
              CommunityPostsSection(
                icon: Icons.menu_book_outlined,
                titleKey: 'commSec4Title',
                category: 'cultural_ceremony',
                emptyKey: 'commSec4Fallback',
                posts: posts,
              ),
              const CommunityTextSection(
                icon: Icons.checklist_rounded,
                titleKey: 'commSec5Title',
                bodyKey: 'commSec5Body',
              ),
              CommunityPostsSection(
                icon: Icons.event_outlined,
                titleKey: 'commSec6Title',
                category: 'community_events',
                emptyKey: 'commSec6Empty',
                posts: posts,
              ),
              CommunityPostsSection(
                icon: Icons.groups_outlined,
                titleKey: 'commSec7Title',
                category: 'general_meeting',
                emptyKey: 'commSec7Fallback',
                posts: posts,
                footer: const CommunityHelplineBox(),
              ),
              const CommunityTextSection(
                icon: Icons.verified_user_outlined,
                titleKey: 'commSec8Title',
                bodyKey: 'commSec8Body',
              ),
              const CommunityShareInstallCard(),
            ],
          );
        },
      ),
    );
  }
}
