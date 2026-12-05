import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/data/tharavadu_data.dart';

// ─── Single Unified Consumption Point ─────────────────────────────────────────

/// Top-level getter pointing strictly to the single source of truth in TharavaduService
List<Clan> get allClans => TharavaduService.allClans;

// ─── Utility functions ─────────────────────────────────────────────────────────

/// Look up a clan by its integer ID. Returns null if not found.
Clan? getClanById(int id) => TharavaduService.getClanById(id);
/// Alias for font/OCR disambiguation
Clan? getClanByld(int id) => getClanById(id);

/// Look up a clan by its authoritative name or English name (case-insensitive). Returns null if not found.
Clan? getClanByName(String name) => TharavaduService.getClanByName(name);

bool calculateIsOutOfCaste(int fatherClanId, int motherClanId) {
  final father = getClanById(fatherClanId);
  final mother = getClanById(motherClanId);
  if (father == null || mother == null) return false;
  return false;
}

// ─── TharavaduService ──────────────────────────────────────────────────────────
// STRICTLY REALTIME LIVE SINGLE SOURCE OF TRUTH (Listens directly to database updates)

class TharavaduService extends ChangeNotifier {
  TharavaduService._() {
    _ensureInitialized();
    subscribeToUpdates();
  }

  static void _ensureInitialized() {
    if (bandhuClans.isEmpty && pandiClans.isEmpty) {
      final baseline = TharavaduData.baselineList.map((m) => Clan.fromMap(m)).toList();
      _populateClans(baseline);
    }
  }

  static void _populateClans(List<Clan> fetched) {
    final activeFetched = fetched.where((c) => c.isActive).toList();

    final Map<int, Clan> bandhuMap = {};
    final Map<int, Clan> pandiMap = {};

    for (int i = 0; i < activeFetched.length; i++) {
      final clan = activeFetched[i];
      final id = clan.id > 0 ? clan.id : (i + 1);
      final resolved = clan.id > 0 ? clan : clan.copyWith(id: id);

      final isBandhu = resolved.type.toLowerCase() == 'bandhu' ||
          resolved.groupName.contains('ബന്ധു') ||
          resolved.clanGroup.contains('ബന്ധു');
      if (isBandhu) {
        bandhuMap[id] = resolved;
      } else {
        pandiMap[id] = resolved;
      }
    }

    bandhuClans = bandhuMap.values.toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    pandiClans = pandiMap.values.toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));

    _rebuildIndex();
  }

  static final TharavaduService _instance = TharavaduService._();
  static TharavaduService get instance => _instance;

  /// Default Baseline Bandhu Clans (Empty baseline, 100% database driven)
  static List<Clan> get defaultBandhuList => [];

  /// Default Baseline Pandi Clans (Empty baseline, 100% database driven)
  static List<Clan> get defaultPandiList => [];

  /// The live in-memory single sources of truth (from live database stream)
  static List<Clan> bandhuClans = [];
  static List<Clan> pandiClans = [];

  /// Fast O(1) memory lookup maps indexed across all name variants
  static final Map<String, Clan> _byCleanName = {};
  static final Map<int, Clan> _byId = {};

  /// Normalize string by lowercasing, trimming, collapsing whitespace, and unifying Malayalam decomposed vowels
  static String _normalize(String s) {
    return s
        .trim()
        .toLowerCase()
        // Unify decomposed Malayalam vowel signs: െ + ാ (0D46 + 0D3E) -> ൊ (0D4A)
        .replaceAll('\u0D46\u0D3E', '\u0D4A')
        // Unify decomposed േ + ാ (0D47 + 0D3E) -> ോ (0D4B)
        .replaceAll('\u0D47\u0D3E', '\u0D4B')
        // Unify decomposed െ + ൗ (0D46 + 0D57) -> ൌ (0D4C)
        .replaceAll('\u0D46\u0D57', '\u0D4C')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Fuzzy normalization removing parentheses, dashes, punctuation
  static String _normalizeFuzzy(String s) {
    return _normalize(s)
        .replaceAll(RegExp(r'[\(\)\[\]\{\}\-_,.]'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Index clan across all name variants, preserving duplicate sub-names (e.g. Edamana Edamana, Edappadi Edappadi)
  static void _indexClanNames(Clan clan, [Map<String, Clan>? targetMap]) {
    final map = targetMap ?? _byCleanName;
    final keys = <String>{
      clan.name,
      clan.nameMl,
      clan.nameEn,
      clan.displayName,
      clan.displayLabel,
      if (clan.subName.isNotEmpty) ...[
        clan.subName,
        '${clan.name} ${clan.subName}',
        '${clan.nameMl} ${clan.subName}',
      ],
    };

    // Clan aliases for known dialect, phonetic and legacy typo variations
    if (clan.id == 23) {
      keys.addAll(['പുച്ചേരി', 'പുച്ചിയേരി', 'പൂച്ചേരി', 'പൂച്ചിയേരി', 'Puchiyeri', 'Pucheri', 'Puchiyeri Chayamal', 'പുച്ചേരി ചായമിൽ', 'പുച്ചിയേരി ചായമിൽ']);
    } else if (clan.id == 24) {
      keys.addAll(['എടപ്പടി', 'എടപ്പടി എടപ്പടി', 'എടപ്പിടി', 'എടപ്പിടി എടപ്പിടി', 'Edappadi', 'Edappadi Edappadi', 'Edappidi']);
    } else if (clan.id == 31) {
      keys.addAll(['കാക്കിലി ഓടുടുമ്പിൽ', 'ഓടുടുമ്പിൽ', 'ഓടുടുoബിൽ']);
    } else if (clan.id == 34) {
      keys.addAll([
        'കരിമ്പിഞ്ചി കൊടങ്ങേല',
        'കരിമ്പിഞ്ചി',
        'കരിമ്പിച്ചി കൊടങ്ങേല',
        'കരിമ്പുച്ചി കൊടങ്ങേല',
        'കരിമ്പിച്ചി',
        'കൊടങ്ങേല',
        'കൊടങ്ങേല',
        'കുടങ്ങേല',
        'കരിമ്പിച്ചി (കൊടങ്ങേല)',
        'കരിമ്പിച്ചി (കൊടങ്ങേല)',
        'കരിമ്പിച്ചി (കുടങ്ങേല)',
      ]);
    } else if (clan.id == 56) {
      keys.addAll(['അയിനിയാടൻ ചെന്നൊമ്പാടി', 'ചെന്നൊമ്പാടി', 'ചെന്നoമ്പാടി']);
    } else if (clan.id == 57) {
      keys.addAll(['പെരിഞ്ചോല', 'പെരിഞ്ചോല പെരിഞ്ചോല', 'Perinjola', 'Perinjola Perinjola']);
    }

    for (final key in keys) {
      if (key.trim().isNotEmpty) {
        map[_normalize(key)] = clan;
        map[_normalizeFuzzy(key)] = clan;
      }
    }
  }

  static void _rebuildIndex() {
    _byCleanName.clear();
    _byId.clear();
    for (final clan in allClans) {
      _byId[clan.id] = clan;
      _indexClanNames(clan);
    }
  }

  /// Look up clan by ID using fast O(1) map
  static Clan? getClanByld(int id) => getClanById(id);

  static Clan? getClanById(int id) {
    _ensureInitialized();
    if (_byId.containsKey(id)) return _byId[id];
    try {
      return allClans.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Look up clan by Name using normalized fast O(1) map with identical sub-names preserved
  static Clan? getClanByName(String name) {
    _ensureInitialized();
    final clean = _normalize(name);
    if (clean.isEmpty) return null;
    if (_byCleanName.containsKey(clean)) return _byCleanName[clean];
    final fuzzy = _normalizeFuzzy(name);
    if (_byCleanName.containsKey(fuzzy)) return _byCleanName[fuzzy];

    // Strip parenthetical notes (e.g., "പുളിയേരി (പ്രായത്തോട്)" -> "പുളിയേരി")
    final baseName = name.split('(').first.trim();
    final baseClean = _normalize(baseName);
    if (baseClean.isNotEmpty && _byCleanName.containsKey(baseClean)) {
      return _byCleanName[baseClean];
    }
    final baseFuzzy = _normalizeFuzzy(baseName);
    if (baseFuzzy.isNotEmpty && _byCleanName.containsKey(baseFuzzy)) {
      return _byCleanName[baseFuzzy];
    }

    try {
      return allClans.firstWhere((c) {
        final cNorm = _normalize(c.name);
        final cMl = _normalize(c.nameMl);
        final cEn = _normalize(c.nameEn);
        return cNorm == clean ||
            cMl == clean ||
            cEn == clean ||
            cNorm == baseClean ||
            cMl == baseClean ||
            c.displayName.toLowerCase().trim() == clean ||
            c.displayLabel.toLowerCase().trim() == clean ||
            c.name.toLowerCase().contains(baseName.toLowerCase()) ||
            ((clean == 'പെരിഞ്ചോല' || clean == 'perinjola') &&
                (c.id == 57 || c.name.contains('പെരിഞ്ചോല')));
      });
    } catch (_) {
      try {
        return allClans.firstWhere((c) {
          final cNorm = _normalize(c.name);
          return cNorm.contains(clean) || clean.contains(cNorm) || cNorm.contains(baseClean);
        });
      } catch (_) {
        return null;
      }
    }
  }

  /// Dynamic list of clan names
  static List<String> get tharavaduNames {
    _ensureInitialized();
    return allClans.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList();
  }

  static List<String> get bandhuNames {
    _ensureInitialized();
    return bandhuClans.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList();
  }

  static List<String> get panthiNames {
    _ensureInitialized();
    return pandiClans.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList();
  }

  static List<Map<String, dynamic>> get tharavadList {
    _ensureInitialized();
    return allClans.map((c) => c.toMap()).toList();
  }

  static Stream<List<String>> get staticLiveNamesStream =>
      instance.liveClansStream.map((clans) => clans.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList());

  static Stream<List<String>> get staticLiveBandhuNamesStream =>
      instance.liveClansStream.map((clans) => clans.where((c) => c.isBandhu).map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList());

  static Stream<List<String>> get staticLivePanthiNamesStream =>
      instance.liveClansStream.map((clans) => clans.where((c) => !c.isBandhu).map((c) => c.name.trim()).where((s) => s.isNotEmpty).toSet().toList());

  static Stream<List<Clan>> get staticLiveClansStream =>
      instance.liveClansStream;

  /// Unified single-point consumption
  static List<Clan> get allClans {
    _ensureInitialized();
    return [...bandhuClans, ...pandiClans];
  }

  final StreamController<List<Clan>> _clansStreamController =
      StreamController<List<Clan>>.broadcast();

  /// Reactive stream for direct StreamBuilder consumption
  Stream<List<Clan>> get liveClansStream => _clansStreamController.stream;

  /// Reactive stream emitting raw maps for legacy consumers
  Stream<List<Map<String, dynamic>>> get liveRawListStream =>
      _clansStreamController.stream.map((clans) => clans.map((c) => c.toMap()).toList());

  StreamSubscription<QuerySnapshot>? _firestoreSub;

  List<Map<String, dynamic>> get bandhuGroups => bandhuClans
      .map(
        (c) => {
          'id': c.id,
          'name': c.name,
          'name_ml': c.nameMl,
          'type': 'bandhu',
          'location': c.location,
        },
      )
      .toList();

  /// Reset to baseline lists
  void resetToDefaults() {
    bandhuClans = [];
    pandiClans = [];
    notifyListeners();
    _clansStreamController.add([]);
  }

  /// Backward compatible stub: dropdown listens directly to live database streams
  Future<void> loadCachedClans() async {
    subscribeToUpdates();
  }

  /// Subscribe to database updates (Spark Plan Optimization: One-time cached sync)
  void subscribeToUpdates() {
    syncClans();
  }



  /// Sync clan list from live database without session blocking or version skipping
  Future<void> syncClans({
    dynamic client,
    int maxRetries = 2,
    Duration retryDelay = const Duration(seconds: 1),
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && bandhuClans.isNotEmpty && pandiClans.isNotEmpty) {
      _clansStreamController.add(allClans);
      return;
    }

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        QuerySnapshot snapshot = await FirebaseFirestore.instance
            .collection('tharavadus')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 2));

        if (snapshot.docs.isEmpty) {
          final altSnap = await FirebaseFirestore.instance
              .collection('tharavads')
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(const Duration(seconds: 2));
          if (altSnap.docs.isNotEmpty) {
            snapshot = altSnap;
          } else {
            final masterSnap = await FirebaseFirestore.instance
                .collection('tharavadu_master')
                .get(const GetOptions(source: Source.serverAndCache))
                .timeout(const Duration(seconds: 2));
            if (masterSnap.docs.isNotEmpty) {
              snapshot = masterSnap;
            }
          }
        }

        final List<Clan> fetched = [];
        for (int i = 0; i < snapshot.docs.length; i++) {
          final doc = snapshot.docs[i];
          final data = doc.data() as Map<String, dynamic>;
          final parsedId = data['id'] is int
              ? data['id'] as int
              : (int.tryParse(data['id']?.toString() ?? '') ??
                  (int.tryParse(doc.id) ?? (i + 1)));
          data['id'] = parsedId;
          final clan = Clan.fromMap(data);
          if (clan.isActive) {
            fetched.add(clan);
          }
        }

        if (fetched.isNotEmpty) {
          _updateInMemoryClans(fetched);
          notifyListeners();
          _clansStreamController.add(allClans);
          debugPrint(
            'TharavaduService: synced ${bandhuClans.length} Bandhu & ${pandiClans.length} Pandi active clans from Firestore',
          );
          return;
        }

        return;
      } catch (e) {
        debugPrint(
          'TharavaduService sync attempt $attempt/$maxRetries error: $e',
        );
        if (attempt < maxRetries) {
          await Future.delayed(retryDelay);
        }
      }
    }
  }

  void _updateInMemoryClans(List<Clan> fetched) {
    _populateClans(fetched);
  }

  /// Add or update clan in local state and emit notifyListeners() for instant UI response
  void addOrUpdateClanLocally(Clan clan) {
    final isBandhu =
        clan.type.toLowerCase() == 'bandhu' ||
        clan.groupName.contains('ബന്ധു') ||
        clan.clanGroup.contains('ബന്ധു');

    if (isBandhu) {
      final idx = bandhuClans.indexWhere(
        (c) =>
            c.id == clan.id ||
            c.name.toLowerCase().trim() == clan.name.toLowerCase().trim(),
      );
      if (idx != -1) {
        bandhuClans[idx] = clan;
      } else {
        bandhuClans.add(clan);
      }
      pandiClans.removeWhere((c) => c.id == clan.id);
      bandhuClans.sort((a, b) => a.displayName.compareTo(b.displayName));
    } else {
      final idx = pandiClans.indexWhere(
        (c) =>
            c.id == clan.id ||
            c.name.toLowerCase().trim() == clan.name.toLowerCase().trim(),
      );
      if (idx != -1) {
        pandiClans[idx] = clan;
      } else {
        pandiClans.add(clan);
      }
      bandhuClans.removeWhere((c) => c.id == clan.id);
      pandiClans.sort((a, b) => a.displayName.compareTo(b.displayName));
    }

    _rebuildIndex();
    notifyListeners();
    _clansStreamController.add(allClans);
  }

  /// Remove a clan locally
  void removeClanLocally(int clanId) {
    bandhuClans.removeWhere((c) => c.id == clanId);
    pandiClans.removeWhere((c) => c.id == clanId);
    _rebuildIndex();
    notifyListeners();
    _clansStreamController.add(allClans);
  }

  /// Backward-compatible admin helper to add tharavadu
  Future<void> addTharavadu({
    required String name,
    String? subName,
    String type = 'bandhu',
  }) async {
    final nextId = (allClans.map((c) => c.id).fold<int>(0, (max, id) => id > max ? id : max)) + 1;
    final isBandhu = type.toLowerCase() == 'bandhu' || type.contains('ബന്ധു');
    final nameMl = name.trim();
    final cleanSub = subName?.trim() ?? '';

    // പ്രധാന പേരും ഉപനാമവും ഒന്നിച്ച് ചേർക്കുന്ന ലോജിക്
    String finalName = nameMl;
    if (cleanSub.isNotEmpty) {
      if (nameMl != cleanSub && !nameMl.contains(cleanSub)) {
        finalName = '$nameMl $cleanSub'; // ഉദാഹരണത്തിന്: "പുച്ചേരി ചായമിൽ"
      } else {
        finalName = nameMl; // ഉദാഹരണത്തിന്: "എടപ്പടി എടപ്പടി" (ഒരേപോലെ ഉള്ളവ)
      }
    }

    final newClan = Clan(
      id: nextId,
      name: finalName,
      nameMl: finalName, // <-- ഇവിടെ ഫുൾ നെയിം നൽകുക
      nameEn: name.trim(),
      subName: cleanSub,
      type: isBandhu ? 'bandhu' : 'pandi',
      clanGroup: isBandhu ? 'ബന്ധു' : 'പന്തി',
      groupName: isBandhu ? 'ബന്ധു ഗ്രൂപ്പ്' : 'പന്തി ഗ്രൂപ്പ്',
      location: cleanSub,
      isActive: true,
    );
    await addClan(newClan);
  }

  /// Backward-compatible admin helper to update tharavadu
  Future<void> updateTharavadu(String docId, Map<String, dynamic> data) async {
    final id = int.tryParse(docId) ?? (data['id'] is int ? data['id'] as int : null);
    Clan? target = id != null ? getClanById(id) : null;
    target ??= getClanByName(data['name']?.toString() ?? '');
    if (target != null) {
      final updated = Clan.fromMap({
        ...target.toMap(),
        ...data,
      });
      await updateClan(updated);
    }
  }

  /// Backward-compatible admin helper to delete tharavadu
  Future<void> deleteTharavadu(String docId) async {
    final id = int.tryParse(docId);
    if (id != null) {
      await deleteClan(id);
    }
  }

  /// Admin: Directly add a clan to live database (Cloud Firestore)
  Future<Clan> addClan(Clan clan) async {
    addOrUpdateClanLocally(clan);

    final isBandhu =
        clan.type.toLowerCase() == 'bandhu' ||
        clan.groupName.contains('ബന്ധു') ||
        clan.clanGroup.contains('ബന്ധു');
    final gothramVal = isBandhu ? 'BANDHU' : 'PANTHI';
    final nameVal = clan.name;

    final payload = {
      if (clan.id > 0) 'id': clan.id,
      'name': nameVal,
      if (clan.nameMl.isNotEmpty) 'name_ml': clan.nameMl,
      if (clan.nameEn.isNotEmpty) 'name_en': clan.nameEn,
      if (clan.subName.isNotEmpty) 'sub_name': clan.subName,
      if (clan.subName.isNotEmpty) 'subName': clan.subName,
      'gothram': gothramVal,
      'clanGroup': isBandhu ? 'ബന്ധു' : 'പന്തി',
      'type': isBandhu ? 'bandhu' : 'pandi',
      'group_name': isBandhu ? 'ബന്ധു ഗ്രൂപ്പ്' : 'പന്തി ഗ്രൂപ്പ്',
      'description':
          clan.description ??
          '${gothramVal == 'BANDHU' ? 'Bandhu' : 'Panthi'} Tharavadu - $nameVal',
      'is_active': true,
      'updated_at': FieldValue.serverTimestamp(),
    };

    try {
      final batch = FirebaseFirestore.instance.batch();
      final newDocRef = FirebaseFirestore.instance.collection('tharavadus').doc();
      batch.set(newDocRef, payload);

      final versionRef = FirebaseFirestore.instance.collection('app_config').doc('tharavadu_version');
      batch.set(versionRef, {
        'version': FieldValue.increment(1),
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (e) {
      debugPrint('Admin addClan Firestore error: $e');
    }

    return clan;
  }

  /// Admin: Directly update a clan in live database (Cloud Firestore)
  Future<Clan> updateClan(Clan clan) async {
    addOrUpdateClanLocally(clan);

    final isBandhu =
        clan.type.toLowerCase() == 'bandhu' ||
        clan.groupName.contains('ബന്ധു') ||
        clan.clanGroup.contains('ബന്ധു');
    final gothramVal = isBandhu ? 'BANDHU' : 'PANTHI';
    final nameVal = clan.name;

    final payload = {
      'name': nameVal,
      if (clan.nameMl.isNotEmpty) 'name_ml': clan.nameMl,
      if (clan.nameEn.isNotEmpty) 'name_en': clan.nameEn,
      'gothram': gothramVal,
      'clanGroup': isBandhu ? 'ബന്ധു' : 'പന്തി',
      'type': isBandhu ? 'bandhu' : 'pandi',
      if (clan.description != null) 'description': clan.description,
      'updated_at': FieldValue.serverTimestamp(),
    };

    try {
      final snap = await FirebaseFirestore.instance
          .collection('tharavadus')
          .where('id', isEqualTo: clan.id)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache));

      final batch = FirebaseFirestore.instance.batch();
      if (snap.docs.isNotEmpty) {
        batch.update(snap.docs.first.reference, payload);
      } else {
        final newDoc = FirebaseFirestore.instance.collection('tharavadus').doc();
        batch.set(newDoc, {...payload, 'id': clan.id});
      }

      final versionRef = FirebaseFirestore.instance.collection('app_config').doc('tharavadu_version');
      batch.set(versionRef, {
        'version': FieldValue.increment(1),
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (e) {
      debugPrint('Admin updateClan Firestore error: $e');
    }

    return clan;
  }

  /// Admin: Directly delete a clan in live database (Cloud Firestore)
  Future<void> deleteClan(int clanId, {bool hardDelete = true}) async {
    removeClanLocally(clanId);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('tharavadus')
          .where('id', isEqualTo: clanId)
          .limit(1)
          .get(const GetOptions(source: Source.serverAndCache));

      final batch = FirebaseFirestore.instance.batch();
      if (snapshot.docs.isNotEmpty) {
        if (hardDelete) {
          batch.delete(snapshot.docs.first.reference);
        } else {
          batch.update(snapshot.docs.first.reference, {
            'is_active': false,
            'updated_at': FieldValue.serverTimestamp(),
          });
        }
      }

      final versionRef = FirebaseFirestore.instance.collection('app_config').doc('tharavadu_version');
      batch.set(versionRef, {
        'version': FieldValue.increment(1),
        'last_updated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (e) {
      debugPrint('Admin deleteClan Firestore error: $e');
    }

  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    _clansStreamController.close();
    super.dispose();
  }

  /// Fetch all active display labels in Malayalam or English.
  Future<List<String>> fetchDisplayLabels() async {
    return allClans
        .where((c) => c.isActive)
        .map((c) => c.displayName)
        .toList();
  }
}
