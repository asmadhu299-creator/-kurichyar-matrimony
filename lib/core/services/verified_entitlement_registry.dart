import '../backend/canonical_identity.dart';
import '../models/models.dart';

/// In-memory entitlement results populated only after a server-source read.
/// It is deliberately not persisted to preferences, Hive, or local storage.
class VerifiedEntitlementRegistry {
  VerifiedEntitlementRegistry._();

  static final Map<String, DateTime> _activeUntil = {};

  static void setVerifiedActive(String emailUid, DateTime expiresAt) {
    final uid = CanonicalIdentity.normalizeEmail(emailUid);
    if (uid.isEmpty || !expiresAt.isAfter(DateTime.now())) {
      _activeUntil.remove(uid);
      return;
    }
    _activeUntil[uid] = expiresAt;
  }

  static void clear(String? emailUid) {
    final uid = CanonicalIdentity.normalizeEmail(emailUid);
    if (uid.isNotEmpty) _activeUntil.remove(uid);
  }

  static void clearAll() => _activeUntil.clear();

  static bool isActiveFor(UserProfile user) {
    final emailUid = CanonicalIdentity.normalizeEmail(user.email);
    final expiry = _activeUntil[emailUid];
    return expiry != null && expiry.isAfter(DateTime.now());
  }
}
