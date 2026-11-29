import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/photo_helper.dart';
import '../../profile_detail/profile_detail_page.dart';

/// Card displaying a merged member profile (old or new) in the Admin dashboard.
class AgentClientCard extends StatelessWidget {
  final UserProfile profile;
  const AgentClientCard({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final displayName = profile.name.trim().isNotEmpty ? profile.name.trim() : 'പേര് ലഭ്യമല്ല';
    final photo = getSafePhotoUrl(profile, rawProfileData: profile.rawProfileData);
    final hasPhoto = photo.startsWith('http');
    final isApproved = profile.isApproved;
    final statusLabel = isApproved ? 'അംഗീകരിച്ചു' : profile.accountStatus.name;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundImage: hasPhoto ? NetworkImage(photo) : null,
          child: hasPhoto ? null : const Icon(Icons.person),
        ),
        title: Text(displayName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          '${profile.email.isNotEmpty ? "${profile.email} • " : ""}$statusLabel',
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(
          isApproved ? Icons.check_circle : Icons.hourglass_top,
          color: isApproved ? Colors.green : Colors.orange,
          size: 20,
        ),
        onTap: () {
          if (profile.id.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ProfileDetailPage(profileId: profile.id)),
            );
          }
        },
      ),
    );
  }
}
