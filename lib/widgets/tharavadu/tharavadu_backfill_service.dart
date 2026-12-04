import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/kurichiyar_clan_engine.dart';

class TharavaduBackfillService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─── Static in-memory profile cache (10-min TTL) ─────────────────────────
  static List<UserProfile>? _profileCache;
  static DateTime? _cacheTime;
  static const _cacheTtl = Duration(minutes: 10);

  /// Invalidate the cache (call when a profile is approved/updated).
  static void invalidateCache() {
    _profileCache = null;
    _cacheTime = null;
  }

  /// Returns true if a profile row belongs to an admin / system / anonymous user
  /// that must never appear as a matrimony profile card in chat feeds.
  static bool _isAdminOrAnonymous(Map<String, dynamic> r) {
    final name = (r['full_name'] ?? r['name'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final role = (r['role'] ?? '').toString().trim().toLowerCase();

    if (role == 'admin' || role == 'moderator' || role == 'superadmin') {
      return true;
    }
    if (name.isEmpty ||
        name == 'anonymous' ||
        name == 'admin' ||
        name == 'system') {
      return true;
    }
    return false;
  }

  static Future<List<UserProfile>> fetchApprovedProfiles() async {
    // Return cached result if still fresh
    if (_profileCache != null &&
        _cacheTime != null &&
        DateTime.now().difference(_cacheTime!) < _cacheTtl) {
      return List.unmodifiable(_profileCache!);
    }
    final List<UserProfile> list = [];
    try {
      final snapshot = await _firestore
          .collection('kurichiyar_profiles')
          .limit(100)
          .get(const GetOptions(source: Source.serverAndCache));

      for (final doc in snapshot.docs) {
        final r = doc.data();
        // Exclude admin / anonymous users
        if (_isAdminOrAnonymous(r)) continue;

        final isApp =
            r['account_status'].toString().toLowerCase() == 'approved' ||
            r['status'].toString().toLowerCase() == 'approved' ||
            r['account_status'].toString().toLowerCase() == 'active';

        if (isApp) {
          list.add(
            UserProfile(
              id: doc.id,
              name: r['full_name'] ?? r['name'] ?? '',
              age: (r['age'] as num?)?.toInt() ?? 24,
              gender: (r['gender'] == 'MALE' || r['gender'] == 'male')
                  ? Gender.male
                  : Gender.female,
              photoUrl: r['photo_url'] ?? '',
              email: '',
              fatherClanId: (r['father_clan_id'] as num?)?.toInt() ?? 0,
              motherClanId: (r['mother_clan_id'] as num?)?.toInt() ?? 0,
              fatherTharavadu: r['father_tharavadu'] ?? 'Kurichiyar',
              motherTharavadu: r['mother_tharavadu'] ?? 'Kurichiyar',
              maritalStatus: MaritalStatus.first,
              isOutOfCaste: false,
            ),
          );
        }
      }
    } catch (_) {}
    // Save to cache
    _profileCache = list;
    _cacheTime = DateTime.now();
    return list;
  }

  static Future<bool> checkTharavadCompatibility(
    int candidateTharavadId,
    int targetTharavadId,
  ) async {
    try {
      return KurichiyarClanEngine.canMarry(candidateTharavadId, targetTharavadId);
    } catch (_) {
      return (candidateTharavadId != targetTharavadId);
    }
  }
}
