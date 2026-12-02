import 'package:flutter/material.dart';
import '../../../core/widgets/sponsored_banner_card.dart';
import 'public_profile_card.dart';

class PublicHubProfilesList extends StatelessWidget {
  final List<Map<String, dynamic>> profiles;
  final bool isLoading;
  final bool isLoadingMore;

  const PublicHubProfilesList({
    super.key,
    required this.profiles,
    required this.isLoading,
    required this.isLoadingMore,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading && profiles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (!isLoading && profiles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text(
            'അപ്രൂവ് ചെയ്ത പ്രൊഫൈലുകൾ ലഭ്യമല്ല',
            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w500),
          ),
        ),
      );
    }
    final bannerCount = profiles.length ~/ 4;
    final totalCount = profiles.length + bannerCount + (isLoadingMore ? 1 : 0);

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCount,
      itemBuilder: (context, index) {
        if (isLoadingMore && index == totalCount - 1) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        if ((index + 1) % 5 == 0) {
          return SponsoredBannerCard(
            itemIndex: index,
            margin: const EdgeInsets.symmetric(vertical: 8),
          );
        }
        final profileIndex = index - ((index + 1) ~/ 5);
        if (profileIndex >= profiles.length) return const SizedBox.shrink();
        return PublicProfileCard(profile: profiles[profileIndex]);
      },
    );
  }
}
