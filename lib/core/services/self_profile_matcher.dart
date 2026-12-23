import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../backend/canonical_identity.dart';
import '../models/user_profile.dart';

/// Matches a candidate against the signed-in profile across legacy UID shapes.
class SelfProfileMatcher {
  static bool isOwnProfile({
    UserProfile? candidate,
    Map<String, dynamic>? profileData,
    String? documentId,
    UserProfile? signedInProfile,
    User? authUser,
  }) {
    final auth = authUser ?? _currentAuthUser();
    if (auth == null && signedInProfile == null) return false;

    final ownerEmail = _email(auth?.email ?? signedInProfile?.email);
    final canonicalUid = CanonicalIdentity.resolveEmailUid(
      email: ownerEmail,
      fallbackUid: auth?.uid ?? signedInProfile?.id,
      rawData: signedInProfile?.rawProfileData,
    );
    final ownerIds = <String>{
      _id(canonicalUid),
      _id(auth?.uid),
      _id(signedInProfile?.id),
      ..._mapIds(signedInProfile?.rawProfileData),
    }..remove('');
    if (ownerEmail.isNotEmpty) ownerIds.add(ownerEmail);

    final data = <String, dynamic>{
      ...?candidate?.rawProfileData,
      ...?profileData,
    };
    final candidateIds = <String>{
      _id(documentId),
      _id(candidate?.id),
      ..._mapIds(data),
    }..remove('');
    if (candidateIds.any(ownerIds.contains)) return true;

    final candidateEmail = _email(candidate?.email ?? data['email']?.toString());
    return ownerEmail.isNotEmpty && candidateEmail == ownerEmail;
  }

  static Set<String> _mapIds(Map<String, dynamic>? data) {
    if (data == null) return const {};
    return {
      for (final key in const [
        'id', 'uid', 'user_id', 'userId', 'auth_uid', 'authUid',
        'email_uid', 'emailUid', 'canonicalEmailUid',
      ])
        _id(data[key]),
    };
  }

  static String _email(String? value) =>
      CanonicalIdentity.normalizeEmail(value ?? '');

  static String _id(Object? value) => value?.toString().trim().toLowerCase() ?? '';

  static User? _currentAuthUser() {
    try {
      if (Firebase.apps.isEmpty) return null;
      final user = FirebaseAuth.instance.currentUser;
      return user != null && !user.isAnonymous ? user : null;
    } catch (_) {
      return null;
    }
  }
}
