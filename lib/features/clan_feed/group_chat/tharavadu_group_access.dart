import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../../../core/backend/canonical_identity.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/services/clan_matching_engine.dart';

class TharavaduGroupAccess {
  static String nameOf(UserProfile profile) =>
      (profile.motherTharavadu ??
              profile.motherTharavadName ??
              profile.mothersTarawad ??
              profile.tharavaduName)
          .trim();

  static String slug(String name) => name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[/\\]+'), '-')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'-+'), '-');

  static String groupType(UserProfile profile) {
    final moiety = ClanMatchingEngine.instance.getMoietyForClan(
      profile.tharavaduId != 0 ? profile.tharavaduId : nameOf(profile),
    );
    return moiety == 'PANDI' ? 'പന്തി' : 'ബന്ധു';
  }

  static bool canOpen(UserProfile? me, UserProfile target) {
    if (me == null) return false;
    try {
      if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) return false;
      final auth = FirebaseAuth.instance.currentUser!;
      final authOwner = CanonicalIdentity.resolveEmailUid(email: auth.email, fallbackUid: auth.uid);
      final profileOwner = CanonicalIdentity.resolveEmailUid(email: me.email, fallbackUid: me.id, rawData: me.rawProfileData);
      final rawAuthUid = me.rawProfileData?['auth_uid']?.toString();
      if (authOwner != profileOwner && rawAuthUid != auth.uid) return false;
    } catch (_) { return false; }
    if (me.isAdmin) return true;
    final raw = me.rawProfileData ?? const <String, dynamic>{};
    final blocked = _flag(raw['is_blocked']) ||
        _flag(raw['isBlocked']) ||
        _flag(raw['is_banned']) ||
        _flag(raw['isBanned']) ||
        (raw['live_screen'] ?? '').toString().toLowerCase() == 'blocked';
    final approved = me.isApproved || CanonicalIdentity.isApprovedMap(raw);
    if (!approved || blocked) return false;
    final targetId = target.tharavaduId;
    if (targetId > 0 && [me.tharavaduId, me.motherClanId, me.fatherClanId, me.ownIllamId, me.motherIllamId].contains(targetId)) return true;
    final ownName = _norm(nameOf(me));
    final targetName = _norm(nameOf(target));
    return ownName.isNotEmpty && ownName == targetName;
  }

  static String _norm(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'^(പന്തി|ബന്ധു)\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _flag(Object? value) => value == true || value.toString().toLowerCase() == 'true';
}
