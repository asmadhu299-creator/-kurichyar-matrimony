import 'package:kurichiyar_matrimony/core/models/clan.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';

/// Kinship and Clan Category validation helper for Kurichiyar lineage rules
class FamilyCategoryHelper {
  /// Parses raw tharavadu dictionaries and returns deduplicated, formatted clan entries
  static List<Map<String, dynamic>> parseRawTharavaduList(
      List<Map<String, dynamic>> raw) {
    final seenIds = <String>{};
    final uniqueList = <Map<String, dynamic>>[];

    for (final item in raw) {
      final id = (item['id'] ?? '').toString().trim();
      final name = (item['name_ml'] ?? item['name'] ?? '').toString().trim();
      final subName =
          (item['sub_name'] ?? item['subName'] ?? '').toString().trim();
      if (id.isEmpty || name.isEmpty) continue;

      if (seenIds.add(id)) {
        final idInt = int.tryParse(id);
        final clan = Clan.fromMap(item);

        final rawCategoryTokens = [
          item['type'],
          item['clanGroup'],
          item['clan_group'],
          item['group_name'],
          item['group_type'],
          item['category'],
          item['gothram'],
          item['moiety'],
        ].where((e) => e != null).map((e) => e.toString().trim()).join(' ');

        final lowerTokens = rawCategoryTokens.toLowerCase();
        final bool isBandhu = (idInt != null && idInt >= 28 && idInt <= 57) ||
            clan.isBandhu ||
            lowerTokens.contains('bandhu') ||
            rawCategoryTokens.contains('ബന്ധു');

        final displayName = clan.displayLabel;

        uniqueList.add({
          'id': id,
          'name': name,
          'display_name': displayName,
          'sub_name': subName,
          'type': isBandhu ? 'bandhu' : 'pandi',
          'group_type': isBandhu ? 'ബന്ധു' : 'പന്തി',
          'clanGroup': isBandhu ? 'ബന്ധു' : 'പന്തി',
        });
      }
    }

    uniqueList.sort((a, b) => (a['display_name'] ?? a['name'] ?? '')
        .compareTo(b['display_name'] ?? b['name'] ?? ''));

    return uniqueList;
  }

  /// തറവാട് പേരും ഉപശാഖയും കൃത്യമായ കോമ്പൗണ്ട് ഫോർമാറ്റിൽ ലഭിക്കാൻ
  static String formatTharavaduName(Map<String, dynamic> item) {
    if (item['display_name'] != null &&
        item['display_name'].toString().trim().isNotEmpty) {
      return item['display_name'].toString().trim();
    }
    return Clan.fromMap(item).displayLabel;
  }

  /// തറവാടിന്റെ വിഭാഗം കണ്ടെത്തുന്നു ('Bandhu' / 'Panthi')
  static String getCategory(Map<String, dynamic>? item) {
    if (item == null) return '';

    // 1. Direct ID check (canonical authority: 1-27 Panthi, 28-57 Bandhu in Kurichiyar lineage)
    final idVal = int.tryParse(item['id']?.toString() ?? '');
    if (idVal != null) {
      if (idVal >= 28 && idVal <= 57) return 'Bandhu';
      if (idVal >= 1 && idVal <= 27) return 'Panthi';
      final clan = getClanById(idVal);
      if (clan != null) {
        return clan.isBandhu ? 'Bandhu' : 'Panthi';
      }
    }

    // 2. Direct map fields check on the item dictionary
    final rawTokens = [
      item['category'],
      item['group_type'],
      item['type'],
      item['clanGroup'],
      item['clan_group'],
      item['group_name'],
      item['gothram'],
      item['moiety'],
    ].where((e) => e != null).map((e) => e.toString().trim()).join(' ');

    final lower = rawTokens.toLowerCase();
    if (lower.contains('bandhu') || rawTokens.contains('ബന്ധു')) {
      return 'Bandhu';
    }
    if (lower.contains('panthi') ||
        lower.contains('pandi') ||
        rawTokens.contains('പന്തി')) {
      return 'Panthi';
    }

    // 3. Fallback: match by clan name
    final name = (item['name_ml'] ?? item['name'] ?? '').toString().trim();
    if (name.isNotEmpty) {
      final clan = getClanByName(name);
      if (clan != null) {
        return clan.isBandhu ? 'Bandhu' : 'Panthi';
      }
    }

    return 'Panthi';
  }

  static bool isBandhu(Map<String, dynamic>? item) => getCategory(item) == 'Bandhu';

  /// Father's and Mother's category validation logic.
  /// Rules:
  /// 1. Cross combinations must be allowed and accepted as valid:
  ///    - Father = 'Bandhu' and Mother = 'Panthi' is VALID
  ///    - Father = 'Panthi' and Mother = 'Bandhu' is VALID
  /// 2. Both parents cannot belong to the same category:
  ///    - Father = 'Bandhu' and Mother = 'Bandhu' is INVALID
  ///    - Father = 'Panthi' and Mother = 'Panthi' is INVALID
  static Map<String, dynamic> validateParentsCategory(
      String fatherCategory, String motherCategory) {
    final f = fatherCategory.trim().toLowerCase();
    final m = motherCategory.trim().toLowerCase();

    final bool isFatherBandhu = f == 'bandhu' ||
        (f.contains('bandhu') && !f.contains('panthi')) ||
        (fatherCategory.contains('ബന്ധു') && !fatherCategory.contains('പന്തി'));
    final bool isFatherPanthi = f == 'panthi' ||
        f == 'pandi' ||
        ((f.contains('panthi') || f.contains('pandi')) && !f.contains('bandhu')) ||
        (fatherCategory.contains('പന്തി') && !fatherCategory.contains('ബന്ധു'));

    final bool isMotherBandhu = m == 'bandhu' ||
        (m.contains('bandhu') && !m.contains('panthi')) ||
        (motherCategory.contains('ബന്ധു') && !motherCategory.contains('പന്തി'));
    final bool isMotherPanthi = m == 'panthi' ||
        m == 'pandi' ||
        ((m.contains('panthi') || m.contains('pandi')) && !m.contains('bandhu')) ||
        (motherCategory.contains('പന്തി') && !motherCategory.contains('ബന്ധു'));

    if ((isFatherBandhu && isMotherPanthi) || (isFatherPanthi && isMotherBandhu)) {
      return {
        'isValid': true,
        'message': 'സാധുവായ കോമ്പിനേഷൻ: വിവാഹബന്ധം അനുവദനീയമാണ്.',
      };
    }

    if (isFatherBandhu && isMotherBandhu) {
      return {
        'isValid': false,
        'message': 'അനുവദനീയമല്ല: ബന്ധു-ബന്ധു വരാൻ പാടില്ല.',
      };
    }

    if (isFatherPanthi && isMotherPanthi) {
      return {
        'isValid': false,
        'message': 'അനുവദനീയമല്ല: പന്തി-പന്തി വരാൻ പാടില്ല.',
      };
    }

    return {
      'isValid': true,
      'message': 'സാധുവാണ്',
    };
  }
}
