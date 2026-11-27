import 'package:flutter/foundation.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';

/// Matches tharavadu records by IDs, clan numbers, and Malayalam/English names
class FamilyTharavaduMatcher {
  /// Matches tharavadu ID from direct ID, clan ID, or fuzzy name search
  static String? matchTharavaduId(
    dynamic val,
    List<Map<String, dynamic>> tharavaduList,
  ) {
    if (val == null) return null;
    final str = val.toString().trim();
    if (str.isEmpty) return null;

    final directMatch = tharavaduList.firstWhere(
      (t) => t['id']?.toString() == str,
      orElse: () => {},
    );
    if (directMatch.isNotEmpty) return directMatch['id']?.toString();

    final idInt = int.tryParse(str);
    if (idInt != null) {
      final clan = getClanById(idInt);
      if (clan != null) {
        final m = tharavaduList.firstWhere(
          (t) => t['id']?.toString() == clan.id.toString(),
          orElse: () => {},
        );
        if (m.isNotEmpty) return m['id']?.toString();
      }
    }

    final cleanStr = str.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
    for (final t in tharavaduList) {
      final tId = t['id']?.toString() ?? '';
      final tName = (t['name'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');
      final tDisp = (t['display_name'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');
      final tNameMl = (t['name_ml'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');
      final tSub = (t['sub_name'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');

      if ((tName.isNotEmpty &&
              (tName == cleanStr ||
                  cleanStr.contains(tName) ||
                  tName.contains(cleanStr))) ||
          (tDisp.isNotEmpty &&
              (tDisp == cleanStr ||
                  cleanStr.contains(tDisp) ||
                  tDisp.contains(cleanStr))) ||
          (tNameMl.isNotEmpty &&
              (tNameMl == cleanStr ||
                  cleanStr.contains(tNameMl) ||
                  tNameMl.contains(cleanStr))) ||
          (tSub.isNotEmpty && cleanStr.contains(tSub))) {
        return tId;
      }
    }

    final clanByName = getClanByName(str);
    if (clanByName != null) {
      final m = tharavaduList.firstWhere(
        (t) => t['id']?.toString() == clanByName.id.toString(),
        orElse: () => {},
      );
      if (m.isNotEmpty) return m['id']?.toString();
    }

    return null;
  }

  /// Resolves selected IDs from raw user values or mock profile
  static void matchUserSelections({
    required List<Map<String, dynamic>> tharavaduList,
    required String? rawFatherVal,
    required String? rawMotherVal,
    required String? rawSpouseVal,
    required String? currentFatherId,
    required String? currentMotherId,
    required String? currentSpouseId,
    required ValueChanged<String> onFatherMatched,
    required ValueChanged<String> onMotherMatched,
    required ValueChanged<String> onSpouseMatched,
  }) {
    if (tharavaduList.isEmpty) return;

    if (currentFatherId == null && rawFatherVal != null) {
      final matchId = matchTharavaduId(rawFatherVal, tharavaduList);
      if (matchId != null) onFatherMatched(matchId);
    }

    if (currentMotherId == null && rawMotherVal != null) {
      final matchId = matchTharavaduId(rawMotherVal, tharavaduList);
      if (matchId != null) onMotherMatched(matchId);
    }

    if (currentSpouseId == null && rawSpouseVal != null) {
      final matchId = matchTharavaduId(rawSpouseVal, tharavaduList);
      if (matchId != null) onSpouseMatched(matchId);
    }

    final me = MockData().currentUser;
    if (me != null) {
      if (currentMotherId == null &&
          (me.motherTharavadu ?? '').trim().isNotEmpty) {
        final matchId = matchTharavaduId(me.motherTharavadu, tharavaduList);
        if (matchId != null) onMotherMatched(matchId);
      }
      if (currentFatherId == null &&
          (me.fatherTharavadu ?? '').trim().isNotEmpty) {
        final matchId = matchTharavaduId(me.fatherTharavadu, tharavaduList);
        if (matchId != null) onFatherMatched(matchId);
      }
    }
  }
}
