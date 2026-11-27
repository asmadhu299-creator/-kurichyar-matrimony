// ignore_for_file: constant_identifier_names
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../features/clan_feed/tharavadu_list.dart';

class KurichiyarClanEngine {
  static const String PANTHI = 'PANTHI';
  static const String BANDHU = 'BANDHU';

  // Identify Moiety strictly from Tharavad Name dynamically via TharavaduService
  static String getMoiety(String tharavad) {
    final t = tharavad.toLowerCase().trim();
    if (t.isEmpty) return BANDHU;

    // 1. Exact / alias lookup in live Tharavadu list
    final clan = getClanByName(tharavad);
    if (clan != null) {
      final isBandhu =
          clan.type.toLowerCase() == 'bandhu' ||
          clan.groupName.contains('ബന്ധു');
      return isBandhu ? BANDHU : PANTHI;
    }

    // 2. Partial name match in live Tharavadu list (checking Malayalam, English & SubName)
    for (var c in TharavaduService.allClans) {
      final hEn = c.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final hMl = c.nameMl.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final hSub = c.subName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if ((hEn.isNotEmpty && (t.contains(hEn) || hEn.contains(t))) ||
          (hMl.isNotEmpty && (t.contains(hMl) || hMl.contains(t))) ||
          (hSub.isNotEmpty && (t.contains(hSub) || hSub.contains(t)))) {
        final isBandhu =
            c.type.toLowerCase() == 'bandhu' || c.groupName.contains('ബന്ധു');
        return isBandhu ? BANDHU : PANTHI;
      }
    }

    if (t.contains('bandhu') || t.contains('ബന്ധു')) {
      return BANDHU;
    }
    if (t.contains('panthi') || t.contains('pandi') || t.contains('പന്തി')) {
      return PANTHI;
    }

    return BANDHU;
  }

  // Alias for legacy calls
  static String extractMoiety(String tharavad) => getMoiety(tharavad);

  // Cross-Moiety Match: Panthi -> Bandhu, Bandhu -> Panthi
  static String getOppositeTargetMoiety(String userMotherTharavad) {
    final currentMoiety = getMoiety(userMotherTharavad);
    return (currentMoiety == PANTHI) ? BANDHU : PANTHI;
  }

  // Compatibility check between two clan IDs (Different clans & opposite moieties)
  static bool canMarry(int clanAId, int clanBId) {
    if (clanAId == clanBId) return false;
    final clanA = getClanById(clanAId);
    final clanB = getClanById(clanBId);
    if (clanA == null || clanB == null) return clanAId != clanBId;
    final moietyA = getMoiety(clanA.name);
    final moietyB = getMoiety(clanB.name);
    return moietyA != moietyB;
  }

  // Fetch compatible exogamous matrimony profiles
  static Future<List<Map<String, dynamic>>> fetchCompatibleFeedProfiles({
    required String currentUserId,
    required String currentUserMotherTharavad,
    required String currentUserFatherTharavad,
  }) async {
    // 1. Determine target opposite moiety (Panthi gets Bandhu, Bandhu gets Panthi)
    final String targetMoiety = getOppositeTargetMoiety(
      currentUserMotherTharavad,
    );

    // 2. Fetch from Firestore
    final snap = await FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .where('moiety', isEqualTo: targetMoiety)
        .where('status', isEqualTo: 'approved')
        .get();

    final response = snap.docs
        .where((d) => d.id != currentUserId)
        .map((d) {
          final data = d.data();
          data['id'] = d.id;
          return data;
        })
        .toList();

    // 3. Filter out immediate father and mother house matches
    final filteredList = response.where((item) {
      final itemTharavad = (item['mother_tharavadu'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final mom = currentUserMotherTharavad.trim().toLowerCase();
      final dad = currentUserFatherTharavad.trim().toLowerCase();

      return itemTharavad != mom && itemTharavad != dad;
    }).toList();

    return List<Map<String, dynamic>>.from(filteredList);
  }

  // Sort top horizontal tharavad circles dynamically for ANY logged-in user
  static List<Map<String, dynamic>> organizeTharavadCircles({
    required List<Map<String, dynamic>> allCircles,
    required String userMotherTharavad,
  }) {
    List<Map<String, dynamic>> sortedList = List.from(allCircles);

    int userIndex = sortedList.indexWhere((circle) {
      final name = circle['name'].toString().trim().toLowerCase();
      return name.contains(userMotherTharavad.toLowerCase()) ||
          userMotherTharavad.toLowerCase().contains(name);
    });

    if (userIndex != -1) {
      final myCircle = sortedList.removeAt(userIndex);
      sortedList.insert(0, myCircle); // Pin to position 1
    }

    return sortedList;
  }

  // Colorful Decoration Provider for the User's Tharavad Circle:
  static BoxDecoration getTharavadCircleBorder(bool isMyTharavad) {
    if (isMyTharavad) {
      return const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            Color(0xFF00E676),
            Color(0xFFFFD600),
            Color(0xFFFF3D00),
          ], // Vibrant colorful border
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      );
    }
    return BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white24, width: 1.5),
    );
  }
}
