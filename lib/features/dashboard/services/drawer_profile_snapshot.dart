import '../../../core/backend/canonical_identity.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/email_helper.dart';
import '../../../core/utils/photo_helper.dart';

/// Immutable cached Drawer header snapshot scoped to canonicalEmailUid.
class DrawerProfileSnapshot {
  final String canonicalEmailUid;
  final String displayName;
  final String subtitle;
  final String photoUrl;

  const DrawerProfileSnapshot({
    required this.canonicalEmailUid,
    required this.displayName,
    required this.subtitle,
    required this.photoUrl,
  });

  static final _rawIdRegex = RegExp(r'^[a-zA-Z0-9_-]{20,}$');

  static bool isRawId(String raw, {String? ownerUid, String? profileId, Map<String, dynamic>? rawData}) {
    final s = raw.trim();
    if (s.isEmpty) return true;
    final lower = s.toLowerCase();
    if (const {'അംഗം', 'unknown', 'null', 'undefined'}.contains(lower)) return true;
    for (final id in [ownerUid, profileId, rawData?['auth_uid']?.toString(), rawData?['uid']?.toString()]) {
      if (id != null && id.trim().isNotEmpty && lower == id.trim().toLowerCase()) return true;
    }
    return !s.contains(' ') && !s.contains('@') && _rawIdRegex.hasMatch(s);
  }

  static String resolveOwnerUid(UserProfile user) => CanonicalIdentity.resolveEmailUid(
        email: user.email,
        fallbackUid: user.id,
        rawData: user.rawProfileData,
      ).toLowerCase().trim();

  static String resolvePhoto(UserProfile user) =>
      getSafePhotoUrl(user, rawProfileData: user.rawProfileData).trim();

  static String resolveSubtitle(UserProfile user, {required String ownerUid}) {
    final email = getSafeEmail(user.email);
    final phone = (user.guardianPhone ?? user.publicDisplayNumber ?? '').trim();
    final raw = email.isNotEmpty
        ? email
        : (phone.isNotEmpty ? (phone.startsWith('+91') ? phone : '+91 $phone') : '');
    return isRawId(raw, ownerUid: ownerUid, profileId: user.id, rawData: user.rawProfileData) ? '' : raw;
  }

  bool sameAs(DrawerProfileSnapshot? other) =>
      other != null &&
      canonicalEmailUid == other.canonicalEmailUid &&
      displayName == other.displayName &&
      subtitle == other.subtitle &&
      photoUrl == other.photoUrl;

  DrawerProfileSnapshot mergeProfile(UserProfile user, String owner) {
    final name = isRawId(user.name, ownerUid: owner, profileId: user.id, rawData: user.rawProfileData) ? '' : user.name.trim();
    final sub = resolveSubtitle(user, ownerUid: owner);
    final photo = resolvePhoto(user);
    return DrawerProfileSnapshot(
      canonicalEmailUid: owner,
      displayName: name.isNotEmpty ? name : displayName,
      subtitle: sub.isNotEmpty ? sub : subtitle,
      photoUrl: photo.isNotEmpty ? photo : photoUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'canonicalEmailUid': canonicalEmailUid,
        'displayName': displayName,
        'subtitle': subtitle,
        'photoUrl': photoUrl,
      };

  factory DrawerProfileSnapshot.fromJson(Map<String, dynamic> map) => DrawerProfileSnapshot(
        canonicalEmailUid: (map['canonicalEmailUid'] ?? '').toString(),
        displayName: (map['displayName'] ?? '').toString(),
        subtitle: (map['subtitle'] ?? '').toString(),
        photoUrl: (map['photoUrl'] ?? '').toString(),
      );

  static DrawerProfileSnapshot empty(String owner) => DrawerProfileSnapshot(
        canonicalEmailUid: owner,
        displayName: '',
        subtitle: '',
        photoUrl: '',
      );
}
