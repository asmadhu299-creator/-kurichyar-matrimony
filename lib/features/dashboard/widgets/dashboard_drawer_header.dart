import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../services/drawer_profile_cache.dart';
import 'dashboard_drawer_avatar.dart';

/// Header banner inside DashboardDrawer backed by DrawerProfileCache (no raw UID flash).
class DashboardDrawerHeader extends StatelessWidget {
  final UserProfile user;
  const DashboardDrawerHeader({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final ownerUid = DrawerProfileSnapshot.resolveOwnerUid(user);
    return ValueListenableBuilder<DrawerProfileSnapshot?>(
      valueListenable: DrawerProfileCache.instance.snapshotNotifier,
      builder: (_, snap, __) {
        final match = snap != null && snap.canonicalEmailUid == ownerUid ? snap : null;
        final fallbackName = DrawerProfileSnapshot.isRawId(
          user.name,
          ownerUid: ownerUid,
          profileId: user.id,
          rawData: user.rawProfileData,
        )
            ? ''
            : user.name.trim();
        final displayName = (match?.displayName.isNotEmpty == true)
            ? match!.displayName
            : fallbackName;
        final fallbackSub = DrawerProfileSnapshot.resolveSubtitle(
          user,
          ownerUid: ownerUid,
        );
        final subtitle = (match?.subtitle.isNotEmpty == true)
            ? match!.subtitle
            : fallbackSub;
        final photoUrl = (match?.photoUrl.isNotEmpty == true)
            ? match!.photoUrl
            : DrawerProfileSnapshot.resolvePhoto(user);

        return UserAccountsDrawerHeader(
          decoration: const BoxDecoration(color: Color(0xFF000080)),
          accountName: displayName.isNotEmpty
              ? Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                )
              : Container(
                  width: 112,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
          accountEmail: subtitle.isNotEmpty
              ? Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : const SizedBox.shrink(),
          currentAccountPicture: DashboardDrawerAvatar(photoUrl: photoUrl),
        );
      },
    );
  }
}
