import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../clan_feed/group_chat/tharavadu_group_card.dart';

/// Keeps the existing profile-detail integration while showing one clan card.
class MarriageCompatibilityCardWidget extends StatelessWidget {
  const MarriageCompatibilityCardWidget({
    super.key,
    required this.profile,
    this.me,
  });

  final UserProfile profile;
  final UserProfile? me;

  @override
  Widget build(BuildContext context) => TharavaduGroupCard(
        profile: profile,
        currentUser: me,
      );
}
