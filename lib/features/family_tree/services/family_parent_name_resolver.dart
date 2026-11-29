import 'package:kurichiyar_matrimony/features/family_tree/controllers/family_tree_controller.dart';

/// Helper service for resolving parent names from various schema structures
class FamilyParentNameResolver {
  static const Set<String> _genericPlaceholders = {
    'അച്ഛൻ',
    'father',
    'അമ്മ',
    'mother',
    'n/a',
    'പേരില്ല',
    'self',
    'ഞാൻ'
  };

  /// Resolves father's saved name from linked, user, lineage, or tree data
  static String resolveFatherName({
    Map<String, dynamic>? linkedFather,
    Map<String, dynamic>? user,
    Map<String, dynamic>? tree,
  }) {
    final u = user ?? {};
    final t = tree ?? {};
    final fMap = (u['father'] is Map) ? (u['father'] as Map) : {};
    final fTree = (t['father'] is Map) ? (t['father'] as Map) : {};
    final fam = (u['familyDetails'] is Map)
        ? u['familyDetails']
        : ((u['family_details'] is Map) ? u['family_details'] : {});
    final lin = (u['lineageDetails'] is Map)
        ? u['lineageDetails']
        : ((u['lineage_details'] is Map) ? u['lineage_details'] : {});

    return FamilyTreeController.findFirstValidString([
      _cleanName(linkedFather?['full_name'] ??
          linkedFather?['fullName'] ??
          linkedFather?['name']),
      _cleanName(u['father_name'] ?? u['fatherName'] ?? u['father_full_name']),
      _cleanName(lin['fatherName'] ?? lin['father_name'] ?? lin['fatherFullName']),
      _cleanName(fam['fatherName'] ?? fam['father_name']),
      _cleanName(fMap['name'] ?? fMap['full_name'] ?? fMap['fullName']),
      _cleanName(u['father'] is String ? u['father'] as String : null),
      _cleanName(fTree['name'] ?? fTree['full_name'] ?? t['father_name']),
    ], fallback: 'അച്ഛൻ');
  }

  /// Resolves mother's saved name from linked, user, lineage, or tree data
  static String resolveMotherName({
    Map<String, dynamic>? linkedMother,
    Map<String, dynamic>? user,
    Map<String, dynamic>? tree,
  }) {
    final u = user ?? {};
    final t = tree ?? {};
    final mMap = (u['mother'] is Map) ? (u['mother'] as Map) : {};
    final mTree = (t['mother'] is Map) ? (t['mother'] as Map) : {};
    final fam = (u['familyDetails'] is Map)
        ? u['familyDetails']
        : ((u['family_details'] is Map) ? u['family_details'] : {});
    final lin = (u['lineageDetails'] is Map)
        ? u['lineageDetails']
        : ((u['lineage_details'] is Map) ? u['lineage_details'] : {});

    return FamilyTreeController.findFirstValidString([
      _cleanName(linkedMother?['full_name'] ??
          linkedMother?['fullName'] ??
          linkedMother?['name']),
      _cleanName(u['mother_name'] ?? u['motherName'] ?? u['mother_full_name']),
      _cleanName(lin['motherName'] ?? lin['mother_name'] ?? lin['motherFullName']),
      _cleanName(fam['motherName'] ?? fam['mother_name']),
      _cleanName(mMap['name'] ?? mMap['full_name'] ?? mMap['fullName']),
      _cleanName(mMap['mother_name'] ?? mMap['motherName']),
      _cleanName(u['mother'] is String ? u['mother'] as String : null),
      _cleanName(mTree['name'] ?? mTree['full_name'] ?? t['mother_name']),
    ], fallback: 'അമ്മ');
  }

  static String? _cleanName(dynamic raw) {
    if (raw == null) return null;
    final val = raw.toString().trim();
    if (val.isEmpty || _genericPlaceholders.contains(val.toLowerCase())) {
      return null;
    }
    return val;
  }
}
