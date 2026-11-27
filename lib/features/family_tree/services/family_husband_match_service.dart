import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Match candidate result from smart family linking
class HusbandMatchResult {
  final String docId;
  final Map<String, dynamic> data;

  const HusbandMatchResult({
    required this.docId,
    required this.data,
  });
}

/// Service to query and match husband profiles in ft_members
class FamilyHusbandMatchService {
  /// Queries ft_members to find candidate husband matching clan and spouse name
  static Future<HusbandMatchResult?> findHusbandMatch({
    required String enteredHusbandName,
    required String husbandTharavaduIdStr,
    required String husbandTharavaduName,
    required String herMotherTharavaduIdStr,
    required String herMotherTharavaduName,
    required String herNameClean,
    required Set<String> skippedDocIds,
  }) async {
    QuerySnapshot snap;
    try {
      snap = await FirebaseFirestore.instance
          .collection('ft_members')
          .where('gender', isEqualTo: 'Male')
          .where('is_married', isEqualTo: true)
          .limit(80)
          .get(const GetOptions(source: Source.serverAndCache));
    } catch (e) {
      debugPrint('Fallback ft_members query without composite index: $e');
      snap = await FirebaseFirestore.instance
          .collection('ft_members')
          .where('gender', isEqualTo: 'Male')
          .limit(80)
          .get(const GetOptions(source: Source.serverAndCache));
    }

    final husbandNameClean = enteredHusbandName.toLowerCase().trim();

    for (var doc in snap.docs) {
      if (skippedDocIds.contains(doc.id)) continue;

      final data = doc.data() as Map<String, dynamic>? ?? {};
      if (data['is_married'] != true &&
          data['is_married']?.toString() != 'true') {
        continue;
      }

      // 1. ഭർത്താവിന്റെ തറവാട് പരിശോധിക്കുന്നു (കുറിച്ച്യ ആചാരപ്രകാരം അമ്മയുടെ തറവാട്)
      final hMotherThId = (data['mother_tharavadu_id'] ?? '').toString();
      final hMotherThName = (data['mother_tharavadu_name'] ??
              data['panthi_tharavadu'] ??
              data['bandhu_tharavadu'] ??
              '')
          .toString()
          .toLowerCase();

      final bool husbandTharavaduMatches =
          (hMotherThId.isNotEmpty && hMotherThId == husbandTharavaduIdStr) ||
              (husbandTharavaduName.isNotEmpty &&
                  (hMotherThName.contains(husbandTharavaduName) ||
                      husbandTharavaduName.contains(hMotherThName)));

      // 2. ഭർത്താവ് ചേർത്ത ഭാര്യയുടെ തറവാടും ഈ സ്ത്രീയുടെ അമ്മയുടെ തറവാടും പൊരുത്തപ്പെടുന്നുണ്ടോ
      final hWifeThId = (data['wife_tharavadu_id'] ?? '').toString();
      final hWifeThName =
          (data['wife_tharavadu_name'] ?? '').toString().toLowerCase();

      final bool wifeTharavaduMatches =
          (hWifeThId.isNotEmpty && hWifeThId == herMotherTharavaduIdStr) ||
              (herMotherTharavaduName.isNotEmpty &&
                  (hWifeThName.contains(herMotherTharavaduName) ||
                      herMotherTharavaduName.contains(hWifeThName)));

      // 3. പേരുകൾ പൊരുത്തപ്പെടുന്നുണ്ടോ (ഭർത്താവിന്റെ പേര്)
      final hFullName =
          (data['full_name'] ?? '').toString().toLowerCase().trim();
      final bool husbandNameMatches = hFullName.isNotEmpty &&
          (hFullName == husbandNameClean ||
              hFullName.contains(husbandNameClean) ||
              husbandNameClean.contains(hFullName));

      // 4. ഭാര്യയുടെ പേര്
      final hWifeName =
          (data['wife_name'] ?? '').toString().toLowerCase().trim();
      final bool wifeNameMatches = herNameClean.isNotEmpty &&
          (hWifeName == herNameClean ||
              hWifeName.contains(herNameClean) ||
              herNameClean.contains(hWifeName));

      // മാച്ചിംഗ് വ്യവസ്ഥ
      if (husbandNameMatches &&
          (husbandTharavaduMatches ||
              wifeTharavaduMatches ||
              wifeNameMatches)) {
        return HusbandMatchResult(docId: doc.id, data: data);
      } else if (husbandTharavaduMatches &&
          wifeTharavaduMatches &&
          (husbandNameMatches || wifeNameMatches)) {
        return HusbandMatchResult(docId: doc.id, data: data);
      }
    }

    return null;
  }

  /// Extracts children list from linked husband profile data
  static List<Map<String, dynamic>> extractChildrenFromHusbandData({
    required Map<String, dynamic> husbandData,
    required String defaultTharavaduName,
    required String defaultTharavaduId,
    required String defaultTharavaduSubName,
  }) {
    final list = <Map<String, dynamic>>[];
    if (husbandData['children'] is List &&
        (husbandData['children'] as List).isNotEmpty) {
      for (var ch in (husbandData['children'] as List)) {
        if (ch is Map) {
          final childMap = Map<String, dynamic>.from(ch);
          DateTime? cDob;
          if (childMap['dob'] != null) {
            try {
              cDob = DateTime.parse(childMap['dob'].toString());
            } catch (_) {}
          }
          list.add({
            'name_controller': TextEditingController(
                text: childMap['name']?.toString() ?? ''),
            'phone_controller': TextEditingController(
                text: childMap['phone']?.toString() ?? ''),
            'gender': childMap['gender']?.toString() ?? 'Male',
            'dob': cDob,
            'time': null,
            'is_deceased': childMap['is_deceased'] == true,
            'tharavadu': defaultTharavaduName.isNotEmpty
                ? defaultTharavaduName
                : (childMap['tharavadu']?.toString() ?? ''),
            'tharavadu_id': defaultTharavaduId.isNotEmpty
                ? defaultTharavaduId
                : (childMap['tharavadu_id']?.toString() ?? ''),
            'tharavadu_sub_name': defaultTharavaduSubName.isNotEmpty
                ? defaultTharavaduSubName
                : (childMap['tharavadu_sub_name']?.toString() ?? ''),
          });
        }
      }
    }
    return list;
  }
}
