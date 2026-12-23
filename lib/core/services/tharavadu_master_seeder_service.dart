import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../data/tharavadu_data.dart';

/// Idempotent one-time sync helper writing all 57 authentic Kurichiyar Tharavadu
/// clans into Firestore `tharavadu_master/{slug}`.
class TharavaduMasterSeederService {
  TharavaduMasterSeederService._();
  static final TharavaduMasterSeederService instance =
      TharavaduMasterSeederService._();

  static String slugify(String nameEn, String nameMl, int id) {
    final cleanEn = nameEn.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    final trimmedEn = cleanEn
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    if (trimmedEn.isNotEmpty) return '${id}_$trimmedEn';
    return 'tharavadu_$id';
  }

  Future<int> seedTharavaduMasterIfNeeded() async {
    if (Firebase.apps.isEmpty) return 0;
    try {
      final db = FirebaseFirestore.instance;
      final collection = db.collection('tharavadu_master');
      final snapshot = await collection.get();

      final existingSlugs = snapshot.docs.map((d) => d.id).toSet();
      final batch = db.batch();
      int addedCount = 0;

      for (final raw in TharavaduData.baselineList) {
        final id = raw['id'] as int? ?? 0;
        final nameEn = (raw['name'] ?? raw['name_en'] ?? '').toString().trim();
        final nameMl = (raw['name_ml'] ?? '').toString().trim();
        final subName =
            (raw['sub_name'] ?? raw['subName'] ?? '').toString().trim();
        final type = (raw['type'] ?? '').toString().toUpperCase();

        final group = type == 'PANDI' ? 'panthi' : 'bandhu';
        final groupLabelMl = type == 'PANDI' ? 'പന്തി' : 'ബന്ധു';

        final slug = slugify(nameEn, nameMl, id);
        if (existingSlugs.contains(slug)) continue;

        final subNamesSet = <String>{};
        if (subName.isNotEmpty) subNamesSet.add(subName);
        if (nameMl.isNotEmpty) subNamesSet.add(nameMl);
        if (nameEn.isNotEmpty) subNamesSet.add(nameEn);

        final docRef = collection.doc(slug);
        batch.set(
          docRef,
          {
            'id': id,
            'tharavadu_number': id,
            'name_ml': nameMl,
            'name_en': nameEn,
            'group': group,
            'group_label_ml': groupLabelMl,
            'sub_names': subNamesSet.toList(),
            'is_active': true,
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        addedCount++;
      }

      if (addedCount > 0) {
        await batch.commit();
        debugPrint(
          '[TharavaduMasterSeeder] Seeded $addedCount clans to tharavadu_master.',
        );
      } else {
        debugPrint(
          '[TharavaduMasterSeeder] tharavadu_master already up-to-date.',
        );
      }
      return addedCount;
    } catch (e) {
      debugPrint('[TharavaduMasterSeeder] Seeding notice: $e');
      return 0;
    }
  }
}
