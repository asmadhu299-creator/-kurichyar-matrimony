import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/services/rewarded_ad_service.dart';
import '../../core/services/first_use_helper_service.dart';
import '../../core/widgets/one_time_malayalam_helper_card.dart';
import 'checker_widget.dart';
export 'checker_widget.dart';

class MoietyCheckerScreen extends StatefulWidget {
  final bool isGuest;
  const MoietyCheckerScreen({super.key, this.isGuest = false});

  @override
  State<MoietyCheckerScreen> createState() => _MoietyCheckerScreenState();
}

class _MoietyCheckerScreenState extends State<MoietyCheckerScreen> {
  int _expandedFaqIndex = -1;
  List<UserProfile> _allMemberProfiles = [];
  bool _isLoadingProfiles = true;
  int _bonusPoints = 0;

  final List<Map<String, String>> _recentChecks = [
    {'pairKey': 'recentPair1', 'resultKey': 'compatible', 'status': 'pass'},
    {'pairKey': 'recentPair2', 'resultKey': 'sameMoiety', 'status': 'fail'},
    {'pairKey': 'recentPair3', 'resultKey': 'compatible', 'status': 'pass'},
  ];

  @override
  void initState() {
    super.initState();
    _fetchMemberProfiles();
    RewardedAdService.instance.loadAd();
  }

  Future<void> _fetchMemberProfiles() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .where('is_profile_hidden', isEqualTo: false)
          .limit(100)
          .get();

      List<UserProfile> profiles = snap.docs.map((doc) {
        final data = Map<String, dynamic>.from(doc.data());
        data['id'] = doc.id;
        return UserProfile.fromMap(data);
      }).toList();

      if (profiles.isEmpty) {
        profiles = MockData().profiles;
      }

      if (mounted) {
        setState(() {
          _allMemberProfiles = profiles;
          _isLoadingProfiles = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _allMemberProfiles = MockData().profiles;
          _isLoadingProfiles = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            AppStrings.of(context, 'checkerTitle'),
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OneTimeMalayalamHelperCard(
                    featureKey: FirstUseHelperService.moietyCheckerIntro,
                    title: AppStrings.of(context, 'checkerGuideTitle'),
                    description: AppStrings.of(context, 'checkerGuideDesc'),
                    bulletPoints: [
                      AppStrings.of(context, 'checkerGuideB1'),
                      AppStrings.of(context, 'checkerGuideB2'),
                      AppStrings.of(context, 'checkerGuideB3'),
                    ],
                    icon: Icons.safety_check_outlined,
                    accentColor: const Color(0xFF000080),
                    margin: const EdgeInsets.only(bottom: 16),
                  ),
                  // A) Daily Family/Tharavadu Proverb Card
                  _buildDailyProverbCard(),
                  const SizedBox(height: 20),

                  // D) Community News / Announcement Banner Slider
                  _buildCommunityBannerSlider(),
                  const SizedBox(height: 20),

                  // Main interactive checker widget with All 4 Lineage Options
                  CheckerWidget(isGuest: widget.isGuest),
                  const SizedBox(height: 24),

                  // Collapsible User Profiles Section (Old & New Registered Profiles)
                  _buildCollapsibleProfilesSection(),
                  const SizedBox(height: 24),

                  // Google AdMob Video Ads Container (Fill empty space)
                  _buildVideoAdContainer(),
                  const SizedBox(height: 24),

                  // B) Trending / Recently Checked Matches Section
                  _buildRecentMatchesSection(),
                  const SizedBox(height: 24),

                  // C) Quick Guide & Interactive FAQ Accordion Box
                  _buildFaqAccordion(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsibleProfilesSection() {
    final profilesToDisplay = _allMemberProfiles.isEmpty
        ? MockData().profiles
        : _allMemberProfiles;
    final newProfiles = profilesToDisplay.take(3).toList();
    final oldProfiles = profilesToDisplay.skip(3).toList();

    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: Colors.amber,
          collapsedIconColor: Colors.white70,
          leading: const Icon(Icons.people_alt_outlined, color: Colors.amber),
          title: Text(
            AppStrings.of(context, 'memberProfiles'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            AppStrings.of(context, 'expandProfilesHint'),
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isLoadingProfiles)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.amber),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.fiber_new, color: Colors.greenAccent, size: 22),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppStrings.of(context, 'newRegisteredProfiles'),
                            style: const TextStyle(
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...newProfiles.map((p) => _buildProfileItem(p, isNew: true)),

                  const Divider(color: Colors.white24, height: 20),

                  // Old Member Profiles Section
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.verified, color: Colors.amber, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppStrings.of(context, 'establishedProfiles'),
                            style: const TextStyle(
                              color: Colors.amber,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...oldProfiles.map((p) => _buildProfileItem(p, isNew: false)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileItem(UserProfile profile, {required bool isNew}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundImage: profile.photoUrl.isNotEmpty
                ? NetworkImage(profile.photoUrl)
                : null,
            child: profile.photoUrl.isEmpty
                ? Text(
                    profile.name.isNotEmpty ? profile.name[0] : 'U',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${profile.name}, ${profile.age}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isNew
                            ? Colors.green.withValues(alpha: 0.2)
                            : Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isNew ? AppStrings.of(context, 'badgeNew') : AppStrings.of(context, 'badgeVerified'),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: isNew ? Colors.greenAccent : Colors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${AppStrings.of(context, 'genderLabel')}: ${profile.gender == Gender.female ? AppStrings.of(context, 'genderFemale') : AppStrings.of(context, 'genderMale')}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyProverbCard() {
    return ListenableBuilder(
      listenable: MockData(),
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF5C3E00), Color(0xFF8B6B1B)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.amber.withValues(alpha: 0.3),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.amber,
                radius: 22,
                child: Icon(
                  Icons.format_quote_rounded,
                  color: Color(0xFF5C3E00),
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.of(context, 'dailyProverbTitle'),
                      style: const TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      MockData().dailyProverb,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommunityBannerSlider() {
    return Container(
      height: 90,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: PageView(
        physics: const BouncingScrollPhysics(),
        children: [
          _buildBannerSlide(
            icon: Icons.campaign,
            title: AppStrings.of(context, 'communityNewsTitle'),
            subtitle: AppStrings.of(context, 'communityNewsBody'),
            badgeColor: Colors.amber,
          ),
          _buildBannerSlide(
            icon: Icons.stars,
            title: AppStrings.of(context, 'specialAnnouncementTitle'),
            subtitle: AppStrings.of(context, 'specialAnnouncementBody'),
            badgeColor: Colors.cyanAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildBannerSlide({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color badgeColor,
  }) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: badgeColor.withValues(alpha: 0.2),
            child: Icon(icon, color: badgeColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoAdContainer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  AppStrings.of(context, 'videoAdBadge'),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'sponsoredVideoAd'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.play_circle_fill,
                      color: Colors.pinkAccent,
                      size: 52,
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppStrings.of(context, 'loadingVideoAd')),
                          backgroundColor: Colors.pinkAccent,
                        ),
                      );
                      RewardedAdService.instance.showAdIfAvailable(
                        onRewardEarned: () {
                          if (mounted) {
                            setState(() {
                              _bonusPoints += 50;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context, 'rewardPointsGranted')),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        },
                        onAdFailed: () {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.of(context, 'adUnavailable')),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppStrings.of(context, 'watchAdForPoints', args: {'points': '$_bonusPoints'}),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentMatchesSection() {
    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up, color: Colors.greenAccent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'trendingChecksTitle'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._recentChecks.map((item) {
            final isPass = item['status'] == 'pass';
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    isPass ? Icons.check_circle : Icons.cancel,
                    color: isPass ? Colors.greenAccent : Colors.redAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      AppStrings.of(context, item['pairKey']!),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppStrings.of(context, item['resultKey']!),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isPass ? Colors.greenAccent : Colors.redAccent,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    ),
  );
}

  Widget _buildFaqAccordion() {
    final faqs = [
      {'q': AppStrings.of(context, 'faqQ1'), 'a': AppStrings.of(context, 'faqA1')},
      {'q': AppStrings.of(context, 'faqQ2'), 'a': AppStrings.of(context, 'faqA2')},
      {'q': AppStrings.of(context, 'faqQ3'), 'a': AppStrings.of(context, 'faqA3')},
    ];

    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.help_outline, color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppStrings.of(context, 'faqBoxTitle'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...faqs.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final isExpanded = _expandedFaqIndex == idx;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: Key('faq_$idx'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    initiallyExpanded: isExpanded,
                    onExpansionChanged: (exp) {
                      setState(() {
                        _expandedFaqIndex = exp ? idx : -1;
                      });
                    },
                    iconColor: Colors.amber,
                    collapsedIconColor: Colors.white70,
                    title: Text(
                      item['q']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(
                          item['a']!,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
