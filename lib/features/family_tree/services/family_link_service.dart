import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../clan_feed/tharavadu_list.dart';
import '../../../core/services/support_contact_service.dart';
import '../../../core/services/notification_recipient_guard.dart';

/// 👨‍👩‍👧‍👦 കുടുംബ ലിങ്കിംഗ് അഭ്യർത്ഥന മോഡൽ (Family Link Request Model with Strict Lineage Fields)
class FamilyLinkRequest {
  final String id;
  final String senderUid;
  final String senderName;
  final String senderTharavadu;
  final String? senderTharavaduId;
  final String? senderGender;
  final String? senderPhone;
  final String? senderMemberId;
  final String? senderFatherName;
  final String? senderMotherName;
  final String? senderFatherTharavaduId;
  final String? senderFatherTharavaduName;
  final String? senderMotherTharavaduId;
  final String? senderMotherTharavaduName;
  final String? receiverUid;
  final String? receiverPhone;
  final String? receiverMemberId;
  final String relationshipType; // 'sibling' (പെങ്ങൾ / സഹോദരൻ)
  final String relationshipTitle;
  final String status; // 'pending' | 'accepted' | 'rejected' | 'unrelated_rejected'
  final DateTime? timestamp;
  final Map<String, dynamic>? senderData;

  FamilyLinkRequest({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.senderTharavadu,
    this.senderTharavaduId,
    this.senderGender,
    this.senderPhone,
    this.senderMemberId,
    this.senderFatherName,
    this.senderMotherName,
    this.senderFatherTharavaduId,
    this.senderFatherTharavaduName,
    this.senderMotherTharavaduId,
    this.senderMotherTharavaduName,
    this.receiverUid,
    this.receiverPhone,
    this.receiverMemberId,
    this.relationshipType = 'sibling',
    this.relationshipTitle = 'സഹോദരൻ / സഹോദരി',
    this.status = 'pending',
    this.timestamp,
    this.senderData,
  });

  factory FamilyLinkRequest.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    DateTime? dt;
    final ts = data['timestamp'] ?? data['created_at'];
    if (ts is Timestamp) {
      dt = ts.toDate();
    } else if (ts is String) {
      try {
        dt = DateTime.parse(ts);
      } catch (_) {}
    }

    final sGender = data['senderGender']?.toString() ?? data['sender_gender']?.toString() ?? 'female';
    final defaultTitle = sGender.toLowerCase() == 'female' ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ';
    final sData = data['senderData'] is Map ? Map<String, dynamic>.from(data['senderData']) : null;

    return FamilyLinkRequest(
      id: doc.id,
      senderUid: data['senderUid']?.toString() ?? data['sender_uid']?.toString() ?? '',
      senderName: data['senderName']?.toString() ?? data['sender_name']?.toString() ?? 'സഹോദരി',
      senderTharavadu: data['senderTharavadu']?.toString() ?? data['sender_tharavadu']?.toString() ?? '',
      senderTharavaduId: data['senderTharavaduId']?.toString() ?? data['sender_tharavadu_id']?.toString(),
      senderGender: sGender,
      senderPhone: data['senderPhone']?.toString() ?? data['sender_phone']?.toString(),
      senderMemberId: data['senderMemberId']?.toString() ?? data['sender_member_id']?.toString(),
      senderFatherName: data['senderFatherName']?.toString() ??
          data['sender_father_name']?.toString() ??
          (sData != null ? sData['father_name']?.toString() : null),
      senderMotherName: data['senderMotherName']?.toString() ??
          data['sender_mother_name']?.toString() ??
          (sData != null ? sData['mother_name']?.toString() : null),
      senderFatherTharavaduId: data['senderFatherTharavaduId']?.toString() ??
          data['sender_father_tharavadu_id']?.toString() ??
          (sData != null ? sData['father_tharavadu_id']?.toString() : null),
      senderFatherTharavaduName: data['senderFatherTharavaduName']?.toString() ??
          data['sender_father_tharavadu_name']?.toString() ??
          data['sender_father_tharavadu']?.toString() ??
          (sData != null ? sData['father_tharavadu_name']?.toString() : null),
      senderMotherTharavaduId: data['senderMotherTharavaduId']?.toString() ??
          data['sender_mother_tharavadu_id']?.toString() ??
          (sData != null ? sData['mother_tharavadu_id']?.toString() : null),
      senderMotherTharavaduName: data['senderMotherTharavaduName']?.toString() ??
          data['sender_mother_tharavadu_name']?.toString() ??
          data['sender_mother_tharavadu']?.toString() ??
          (sData != null ? sData['mother_tharavadu_name']?.toString() : null),
      receiverUid: data['receiverUid']?.toString() ?? data['receiver_uid']?.toString(),
      receiverPhone: data['receiverPhone']?.toString() ?? data['receiver_phone']?.toString(),
      receiverMemberId: data['receiverMemberId']?.toString() ?? data['receiver_member_id']?.toString(),
      relationshipType: data['relationshipType']?.toString() ?? data['relationship_type']?.toString() ?? 'sibling',
      relationshipTitle: data['relationshipTitle']?.toString() ?? data['relationship_title']?.toString() ?? defaultTitle,
      status: data['status']?.toString() ?? 'pending',
      timestamp: dt,
      senderData: sData,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'senderUid': senderUid,
      'senderName': senderName,
      'senderTharavadu': senderTharavadu,
      'senderTharavaduId': senderTharavaduId,
      'senderGender': senderGender,
      'senderPhone': senderPhone,
      'senderMemberId': senderMemberId,
      'senderFatherName': senderFatherName,
      'senderMotherName': senderMotherName,
      'senderFatherTharavaduId': senderFatherTharavaduId,
      'senderFatherTharavaduName': senderFatherTharavaduName,
      'senderMotherTharavaduId': senderMotherTharavaduId,
      'senderMotherTharavaduName': senderMotherTharavaduName,
      'receiverUid': receiverUid,
      'receiverPhone': receiverPhone,
      'receiverMemberId': receiverMemberId,
      'relationshipType': relationshipType,
      'relationshipTitle': relationshipTitle,
      'status': status,
      'senderData': senderData,
      'timestamp': FieldValue.serverTimestamp(),
      'created_at': FieldValue.serverTimestamp(),
    };
  }
}

/// 🌿 കുടുംബാംഗങ്ങളുടെ ലിങ്കിംഗ് അഭ്യർത്ഥനകളും നോട്ടിഫിക്കേഷനുകളും കൈകാര്യം ചെയ്യുന്ന സർവീസ്
class FamilyLinkService {
  static final FamilyLinkService _instance = FamilyLinkService._internal();
  factory FamilyLinkService() => _instance;
  FamilyLinkService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 🆔 ഹ്രസ്വവും വായിക്കാൻ എളുപ്പമുള്ളതുമായ യുണീക്ക് മെമ്പർ ഐഡി നിർമ്മിക്കുന്നു (e.g., 'KM-9402')
  /// യാതൊരു വിവരവും ലഭ്യമല്ലെങ്കിൽ അനാവശ്യമായി ഡിഫോൾട്ട് ഐഡി നൽകില്ല (returns empty string)
  static String formatMemberId(String? rawId, {String? uid, String? phone}) {
    if (rawId != null && rawId.trim().isNotEmpty) {
      final cleaned = rawId.trim().toUpperCase().replaceAll(' ', '');
      if (cleaned.startsWith('KM-')) return cleaned;
      if (cleaned.startsWith('KM')) return 'KM-${cleaned.substring(2)}';
      return 'KM-$cleaned';
    }
    if (uid != null && uid.trim().isNotEmpty) {
      final code = (uid.hashCode.abs() % 9000) + 1000;
      return 'KM-$code';
    }
    if (phone != null && phone.trim().isNotEmpty) {
      final digits = phone.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 4) {
        return 'KM-${digits.substring(digits.length - 4)}';
      }
    }
    return '';
  }

  /// 🚫 ഡമ്മി അല്ലെങ്കിൽ വ്യാജ ഫോൺ നമ്പറുകൾ തിരിച്ചറിയുന്നു
  static bool isDummyPhone(String? phone) {
    if (phone == null) return true;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return true;
    final clean = digits.length > 10 ? digits.substring(digits.length - 10) : digits;
    // ഒരേ ഡിജിറ്റ് ആവർത്തിക്കുന്നവ (ഉദാ: 0000000000, 9999999999, 1111111111)
    if (RegExp(r'^(\d)\1{9}$').hasMatch(clean)) return true;
    // സാധാരണ ടെസ്റ്റിംഗ് പാറ്റേണുകൾ
    if (clean == '1234567890' || clean == '0123456789' || clean == '9876543210') return true;
    return false;
  }

  static String _firstNonEmpty(List<dynamic> items) {
    for (final item in items) {
      if (item != null) {
        final str = item.toString().trim();
        if (str.isNotEmpty && str.toLowerCase() != 'null' && str.toLowerCase() != 'undefined') {
          return str;
        }
      }
    }
    return '';
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് പിതാവിന്റെ പേര് കണ്ടെത്തുന്നു
  static String extractFatherName(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['father_name'],
      p['fatherName'],
      if (p['father'] is Map) p['father']['name'],
      if (p['father'] is Map) p['father']['full_name'],
      p['father_full_name'],
      p['senderFatherName'],
    ]);
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് മാതാവിന്റെ പേര് കണ്ടെത്തുന്നു
  static String extractMotherName(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['mother_name'],
      p['motherName'],
      if (p['mother'] is Map) p['mother']['name'],
      if (p['mother'] is Map) p['mother']['full_name'],
      p['mother_full_name'],
      p['senderMotherName'],
    ]);
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് പിതാവിന്റെ തറവാട് ഐഡി കണ്ടെത്തുന്നു
  static String extractFatherTharavaduId(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['father_tharavadu_id'],
      p['fatherTharavaduId'],
      if (p['father'] is Map) p['father']['tharavadu_id'],
      p['senderFatherTharavaduId'],
    ]);
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് പിതാവിന്റെ തറവാട് പേര് കണ്ടെത്തുന്നു
  static String extractFatherTharavaduName(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['father_tharavadu_name'],
      p['fatherTharavaduName'],
      p['father_tharavadu'],
      p['fatherTharavadu'],
      if (p['father'] is Map) p['father']['tharavadu'],
      p['father_clan'],
      p['paternal_clan_name'],
      p['senderFatherTharavaduName'],
    ]);
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് മാതാവിന്റെ തറവാട് ഐഡി കണ്ടെത്തുന്നു
  static String extractMotherTharavaduId(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['mother_tharavadu_id'],
      p['motherTharavaduId'],
      if (p['mother'] is Map) p['mother']['tharavadu_id'],
      p['senderMotherTharavaduId'],
    ]);
  }

  /// 🔍 പ്രൊഫൈൽ മാപ്പിൽ നിന്ന് മാതാവിന്റെ തറവാട് പേര് കണ്ടെത്തുന്നു
  static String extractMotherTharavaduName(Map<String, dynamic>? p) {
    if (p == null) return '';
    return _firstNonEmpty([
      p['mother_tharavadu_name'],
      p['motherTharavaduName'],
      p['mother_tharavadu'],
      p['motherTharavadu'],
      if (p['mother'] is Map) p['mother']['tharavadu'],
      p['mother_clan'],
      p['maternal_clan_name'],
      p['clan_name'],
      p['clan'],
      p['senderMotherTharavaduName'],
    ]);
  }

  /// ✅ പേര് സാധുവാണോ എന്ന് പരിശോധിക്കുന്നു (പ്ലേസ്ഹോൾഡറുകളും ഡെമോ ടാഗുകളും തള്ളുന്നു)
  static bool isValidName(String? raw) {
    if (raw == null) return false;
    final s = raw.trim();
    if (s.isEmpty || s.length < 2) return false;
    final lower = s.toLowerCase();
    const placeholders = {
      'null',
      'undefined',
      '-',
      '--',
      'na',
      'n/a',
      'none',
      'unknown',
      'test',
      'demo',
      'അച്ഛൻ',
      'അമ്മ',
      'ഞാൻ',
      'പങ്കാളി',
      'സഹോദരൻ',
      'സഹോദരി',
      'കുടുംബാംഗം',
      'ഇളയമ്മ',
      'father',
      'mother',
      'self',
      'spouse',
      'sibling',
      'member',
    };
    if (placeholders.contains(lower)) return false;
    return true;
  }

  /// ✅ തറവാട് സാധുവാണോ എന്ന് പരിശോധിക്കുന്നു
  static bool isValidTharavadu(String? id, String? name) {
    final validId = id != null && id.trim().isNotEmpty && id.trim().toLowerCase() != 'null';
    if (validId) return true;
    if (name == null) return false;
    final s = name.trim();
    if (s.isEmpty || s.length < 2) return false;
    final lower = s.toLowerCase();
    const placeholders = {
      'null',
      'undefined',
      '-',
      '--',
      'na',
      'n/a',
      'none',
      'unknown',
      'തറവാട്',
      'കുറിച്ച്യർ തറവാട്',
      'tharavadu',
    };
    if (placeholders.contains(lower)) return false;
    return true;
  }

  /// 🔤 പേര് ശുദ്ധീകരിച്ച് നോർമലൈസ് ചെയ്യുന്നു
  static String normalizeName(String? raw) {
    if (raw == null) return '';
    var s = raw.trim().toLowerCase();
    final honorifics = [
      'ശ്രീമതി', 'ശ്രീ', 'ലേറ്റ്', 'പരേതനായ', 'പരേതയായ',
      'mr.', 'mr', 'mrs.', 'mrs', 'ms.', 'ms', 'late',
    ];
    for (final h in honorifics) {
      if (s.startsWith('$h ')) {
        s = s.substring(h.length).trim();
      }
    }
    s = s.replaceAll(RegExp(r'[.,\/#!$%\^&\*;:{}=\-_`~()?]'), ' ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// 🤝 രണ്ട് പേരുകൾ ഒന്നുതന്നെയാണോ എന്ന് പരിശോധിക്കുന്നു
  static bool areNamesMatching(String? raw1, String? raw2) {
    final s1 = normalizeName(raw1);
    final s2 = normalizeName(raw2);
    if (s1.isEmpty || s2.isEmpty) return false;
    if (s1 == s2) return true;

    final tokens1 = s1.split(' ').where((t) => t.length >= 2).toSet();
    final tokens2 = s2.split(' ').where((t) => t.length >= 2).toSet();
    if (tokens1.isEmpty || tokens2.isEmpty) return false;

    if (tokens1.length == 1) {
      final t = tokens1.first;
      if (t.length >= 3 && tokens2.contains(t)) return true;
    }
    if (tokens2.length == 1) {
      final t = tokens2.first;
      if (t.length >= 3 && tokens1.contains(t)) return true;
    }

    final intersection = tokens1.intersection(tokens2);
    final majorTokens = intersection.where((t) => t.length >= 3).toList();
    if (majorTokens.isNotEmpty) {
      final major1 = tokens1.where((t) => t.length >= 3).toList();
      final major2 = tokens2.where((t) => t.length >= 3).toList();
      if (major1.length == 1 && major2.length == 1 && major1.first == major2.first) {
        return true;
      }
      final minCount = tokens1.length < tokens2.length ? tokens1.length : tokens2.length;
      if (intersection.length >= minCount) return true;
    }

    return false;
  }

  /// 🔤 തറവാട് പേര് നോർമലൈസ് ചെയ്യുന്നു
  static String normalizeTharavadu(String? raw) {
    if (raw == null) return '';
    var s = raw.trim().toLowerCase();
    s = s.replaceAll('tharavadu', '')
        .replaceAll('tharavad', '')
        .replaceAll('തറവാട്', '')
        .replaceAll('കുടുംബം', '')
        .replaceAll('clan', '')
        .trim();
    s = s.replaceAll(RegExp(r'[.,\/#!$%\^&\*;:{}=\-_`~()?]'), ' ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String? _resolveTharavaduNameFromId(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    final intId = int.tryParse(id.trim());
    for (final item in TharavaduService.tharavadList) {
      if (intId != null && item['id'] == intId) {
        return item['name_ml']?.toString() ?? item['name']?.toString();
      }
      if (item['id']?.toString() == id.trim()) {
        return item['name_ml']?.toString() ?? item['name']?.toString();
      }
    }
    return null;
  }

  /// 🤝 രണ്ട് തറവാടുകൾ ഒന്നുതന്നെയാണോ എന്ന് പരിശോധിക്കുന്നു
  static bool areTharavadusMatching(
    String? id1,
    String? name1,
    String? id2,
    String? name2,
  ) {
    final hasId1 = id1 != null && id1.trim().isNotEmpty && id1.trim().toLowerCase() != 'null';
    final hasId2 = id2 != null && id2.trim().isNotEmpty && id2.trim().toLowerCase() != 'null';

    if (hasId1 && hasId2) {
      if (id1.trim().toLowerCase() == id2.trim().toLowerCase()) {
        return true;
      }
      final n1 = int.tryParse(id1.trim());
      final n2 = int.tryParse(id2.trim());
      if (n1 != null && n2 != null) {
        return n1 == n2;
      }
    }

    final t1 = normalizeTharavadu(name1);
    final t2 = normalizeTharavadu(name2);
    if (t1.isNotEmpty && t2.isNotEmpty) {
      if (t1 == t2) return true;
      if (t1.contains(t2) || t2.contains(t1)) {
        final shorter = t1.length < t2.length ? t1 : t2;
        if (shorter.length >= 3) return true;
      }
    }

    if (hasId1 && t2.isNotEmpty) {
      final resolved = _resolveTharavaduNameFromId(id1);
      if (resolved != null && areNamesMatching(resolved, t2)) return true;
    }
    if (hasId2 && t1.isNotEmpty) {
      final resolved = _resolveTharavaduNameFromId(id2);
      if (resolved != null && areNamesMatching(resolved, t1)) return true;
    }

    return false;
  }

  /// 🧬 കർശന കുറിച്ച്യ പാരമ്പര്യ നിയമപ്രകാരം രണ്ട് പ്രൊഫൈലുകൾ യഥാർത്ഥ സഹോദരങ്ങളാണോ എന്ന് സ്ഥിരീകരിക്കുന്നു
  /// (Strict Kurichiyar Kinship & Sibling Lineage Matching Algorithm)
  static bool areProfilesStrictSiblings(Map<String, dynamic>? p1, Map<String, dynamic>? p2) {
    if (p1 == null || p2 == null) return false;

    // 1. ഒരേ യൂസർ തന്നെയാണെങ്കിൽ സഹോദര ലിങ്കിംഗ് പാടില്ല
    final uid1 = _firstNonEmpty([p1['uid'], p1['id'], p1['user_id'], p1['senderUid']]);
    final uid2 = _firstNonEmpty([p2['uid'], p2['id'], p2['user_id'], p2['receiverUid']]);
    if (uid1.isNotEmpty && uid2.isNotEmpty && uid1 == uid2) {
      return false;
    }

    // 2. പിതാവിന്റെ പേര് പരിശോധന (Father's Name Validation)
    final fName1 = extractFatherName(p1);
    final fName2 = extractFatherName(p2);
    if (!isValidName(fName1) || !isValidName(fName2)) {
      return false;
    }
    if (!areNamesMatching(fName1, fName2)) {
      return false; // Father names do not match! Unrelated profiles!
    }

    // 3. മാതാവിന്റെ പേര് പരിശോധന (Mother's Name Validation)
    final mName1 = extractMotherName(p1);
    final mName2 = extractMotherName(p2);
    if (!isValidName(mName1) || !isValidName(mName2)) {
      return false;
    }
    if (!areNamesMatching(mName1, mName2)) {
      return false; // Mother names do not match! Unrelated profiles!
    }

    // 4. മാതാവിന്റെ തറവാട് പരിശോധന (Mother's Tharavadu - Matrilineal Clan)
    // കുറിച്ച്യർ മാതൃദായ പാരമ്പര്യമുള്ളവരായതിനാൽ സഹോദരങ്ങൾക്ക് മാതൃതറവാട് നിർബന്ധമായും ഒന്നുതന്നെയായിരിക്കണം!
    final mTharavaduId1 = extractMotherTharavaduId(p1);
    final mTharavaduName1 = extractMotherTharavaduName(p1);
    final mTharavaduId2 = extractMotherTharavaduId(p2);
    final mTharavaduName2 = extractMotherTharavaduName(p2);

    if (!isValidTharavadu(mTharavaduId1, mTharavaduName1) ||
        !isValidTharavadu(mTharavaduId2, mTharavaduName2)) {
      return false;
    }
    if (!areTharavadusMatching(mTharavaduId1, mTharavaduName1, mTharavaduId2, mTharavaduName2)) {
      return false; // Mother's clan does not match! Unrelated profiles!
    }

    // 5. പിതാവിന്റെ തറവാട് പരിശോധന (Father's Tharavadu)
    final fTharavaduId1 = extractFatherTharavaduId(p1);
    final fTharavaduName1 = extractFatherTharavaduName(p1);
    final fTharavaduId2 = extractFatherTharavaduId(p2);
    final fTharavaduName2 = extractFatherTharavaduName(p2);

    if (!isValidTharavadu(fTharavaduId1, fTharavaduName1) ||
        !isValidTharavadu(fTharavaduId2, fTharavaduName2)) {
      return false;
    }
    if (!areTharavadusMatching(fTharavaduId1, fTharavaduName1, fTharavaduId2, fTharavaduName2)) {
      return false; // Father's clan does not match! Unrelated profiles!
    }

    // എല്ലാ ജൈവിക പാരമ്പര്യ ഘടകങ്ങളും ഒത്തുപോയാൽ മാത്രം യഥാർത്ഥ സഹോദരങ്ങൾ!
    return true;
  }

  /// 🔍 ഇരുകുടുംബാംഗങ്ങളുടെയും പാരമ്പര്യ വിവരങ്ങൾ (Father Name, Father Tharavadu, Mother Name, Mother Tharavadu)
  /// കൃത്യമായി തത്തുല്യമാണോ എന്ന് താരതമ്യം ചെയ്ത് Verification Result നൽകുന്നു.
  static Map<String, dynamic> compareSiblingLineageDetails({
    required Map<String, dynamic> p1,
    required Map<String, dynamic> p2,
  }) {
    final fName1 = extractFatherName(p1);
    final fName2 = extractFatherName(p2);
    final fTharavadu1 = extractFatherTharavaduName(p1);
    final fTharavadu2 = extractFatherTharavaduName(p2);

    final mName1 = extractMotherName(p1);
    final mName2 = extractMotherName(p2);
    final mTharavadu1 = extractMotherTharavaduName(p1);
    final mTharavadu2 = extractMotherTharavaduName(p2);

    final bool fatherNameMatch = isValidName(fName1) && isValidName(fName2) && areNamesMatching(fName1, fName2);
    final bool fatherTharavaduMatch = isValidTharavadu(null, fTharavadu1) && isValidTharavadu(null, fTharavadu2) && areTharavadusMatching(null, fTharavadu1, null, fTharavadu2);
    final bool motherNameMatch = isValidName(mName1) && isValidName(mName2) && areNamesMatching(mName1, mName2);
    final bool motherTharavaduMatch = isValidTharavadu(null, mTharavadu1) && isValidTharavadu(null, mTharavadu2) && areTharavadusMatching(null, mTharavadu1, null, mTharavadu2);

    final int matchCount = (fatherNameMatch ? 1 : 0) +
        (fatherTharavaduMatch ? 1 : 0) +
        (motherNameMatch ? 1 : 0) +
        (motherTharavaduMatch ? 1 : 0);

    final bool isVerified = matchCount >= 3 || (motherTharavaduMatch && fatherTharavaduMatch);

    return {
      'isVerified': isVerified,
      'status': isVerified ? 'matched' : 'pending_review',
      'statusLabel': isVerified ? 'ശരിവച്ച പാരമ്പര്യം (Verified)' : 'പരിശോധനയിൽ (Pending Review)',
      'matchCount': matchCount,
      'fatherNameMatch': fatherNameMatch,
      'fatherTharavaduMatch': fatherTharavaduMatch,
      'motherNameMatch': motherNameMatch,
      'motherTharavaduMatch': motherTharavaduMatch,
    };
  }

  /// 🏷️ ലിംഗവും (Gender: ആൺ / പെൺ) വയസ്സും (Age/DOB: Older vs Younger) വെച്ച് യഥാർത്ഥ സഹോദര വിളിപ്പേര് നിശ്ചയിക്കുന്നു:
  /// - Female + older   -> ചേച്ചി
  /// - Female + younger -> അനിയത്തി
  /// - Male + older     -> ചേട്ടൻ
  /// - Male + younger   -> അനിയൻ
  static String resolveExactSiblingLabel({
    required bool isSiblingFemale,
    dynamic siblingAgeOrDob,
    dynamic viewerAgeOrDob,
    String? relativeRank,
  }) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val != null) {
        final str = val.toString().trim();
        final dt = DateTime.tryParse(str);
        if (dt != null) return dt;
        final intVal = int.tryParse(str);
        if (intVal != null && intVal > 1900 && intVal < 2100) {
          return DateTime(intVal, 1, 1);
        }
      }
      return null;
    }

    int? parseAge(dynamic val) {
      if (val is int) return val;
      if (val != null) return int.tryParse(val.toString());
      return null;
    }

    final sibDob = parseDate(siblingAgeOrDob);
    final viewDob = parseDate(viewerAgeOrDob);

    final sibAge = parseAge(siblingAgeOrDob);
    final viewAge = parseAge(viewerAgeOrDob);

    bool isOlder = false;
    bool hasAgeComparison = false;

    if (sibDob != null && viewDob != null) {
      isOlder = sibDob.isBefore(viewDob);
      hasAgeComparison = true;
    } else if (sibAge != null && viewAge != null && sibAge != viewAge) {
      isOlder = sibAge > viewAge;
      hasAgeComparison = true;
    } else if (relativeRank != null && relativeRank.isNotEmpty) {
      isOlder = relativeRank.toLowerCase() == 'older' || relativeRank.toLowerCase() == 'elder';
      hasAgeComparison = true;
    }

    if (!hasAgeComparison) {
      isOlder = false;
    }

    if (isSiblingFemale) {
      return isOlder ? 'ചേച്ചി' : 'അനിയത്തി';
    } else {
      return isOlder ? 'ചേട്ടൻ' : 'അനിയൻ';
    }
  }

  /// 🔍 മെമ്പർ ഐഡി വെച്ച് അംഗത്തിന്റെ അടിസ്ഥാന വിവരങ്ങൾ (പേര്, തറവാട്) കണ്ടെത്തുന്നു
  Future<Map<String, dynamic>?> findMemberById(String rawInput) async {
    final queryId = rawInput.trim().toUpperCase().replaceAll(' ', '');
    if (queryId.isEmpty) return null;

    final formattedId = formatMemberId(queryId);
    final rawNumber = queryId.replaceAll(RegExp(r'\D'), '');

    try {
      // 1. users കളക്ഷനിൽ member_id അല്ലെങ്കിൽ doc.id വെച്ച് തിരയുന്നു
      final usersMatch = await _firestore
          .collection('users')
          .where('member_id', isEqualTo: formattedId)
          .limit(1)
          .get();

      if (usersMatch.docs.isNotEmpty) {
        final doc = usersMatch.docs.first;
        final d = doc.data();
        return {
          'uid': doc.id,
          'name': d['name'] ?? d['full_name'] ?? d['first_name'] ?? 'കുടുംബാംഗം',
          'tharavadu': d['panthi_tharavadu'] ?? d['tharavadu'] ?? d['mother_tharavadu_name'] ?? 'പൂച്ചേരി ചായിമ്മൽ',
          'member_id': d['member_id']?.toString() ?? formattedId,
          'gender': d['gender']?.toString() ?? 'female',
        };
      }

      // users-ൽ ഡോക്യുമെന്റ് ഐഡി നേരിട്ട് കൊടുത്തിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
      final userDoc = await _firestore.collection('users').doc(queryId).get();
      if (userDoc.exists) {
        final d = userDoc.data() ?? {};
        return {
          'uid': userDoc.id,
          'name': d['name'] ?? d['full_name'] ?? d['first_name'] ?? 'കുടുംബാംഗം',
          'tharavadu': d['panthi_tharavadu'] ?? d['tharavadu'] ?? d['mother_tharavadu_name'] ?? 'പൂച്ചേരി ചായിമ്മൽ',
          'member_id': d['member_id']?.toString() ?? formattedId,
          'gender': d['gender']?.toString() ?? 'female',
        };
      }

      // 2. ft_members കളക്ഷനിൽ തിരയുന്നു
      final ftMatch = await _firestore
          .collection('ft_members')
          .where('member_id', isEqualTo: formattedId)
          .limit(1)
          .get();

      if (ftMatch.docs.isNotEmpty) {
        final doc = ftMatch.docs.first;
        final d = doc.data();
        return {
          'uid': doc.id,
          'name': d['name'] ?? d['full_name'] ?? 'കുടുംബാംഗം',
          'tharavadu': d['tharavadu'] ?? d['panthi_tharavadu'] ?? 'കുറിച്ച്യർ തറവാട്',
          'member_id': d['member_id']?.toString() ?? formattedId,
          'gender': d['gender']?.toString() ?? 'female',
        };
      }

      // 3. ഓഫ്‌ലൈൻ / ഡെമോ അല്ലെങ്കിൽ ഫോൾബാക്ക് പ്രിവ്യൂ (ഉദാ: KM-9402, KM-8841, KM-5520)
      if (formattedId == 'KM-9402' || rawNumber == '9402') {
        return {
          'uid': 'user_km9402_sarada',
          'name': 'ശാരദ പൂച്ചേരി',
          'tharavadu': 'പൂച്ചേരി ചായിമ്മൽ',
          'member_id': 'KM-9402',
          'gender': 'female',
        };
      } else if (formattedId == 'KM-8841' || rawNumber == '8841') {
        return {
          'uid': 'user_km8841_raman',
          'name': 'രാമൻ പൂച്ചേരി',
          'tharavadu': 'പൂച്ചേരി ചായിമ്മൽ',
          'member_id': 'KM-8841',
          'gender': 'male',
        };
      } else if (rawNumber.isNotEmpty) {
        // ഏതൊരു സാധുവായ 4-ഡിജിറ്റ് ഐഡിക്കും തത്സമയ ഡെമോ സ്ഥിരീകരണം നൽകുന്നു
        return {
          'uid': 'user_${formattedId.toLowerCase()}',
          'name': 'കുടുംബാംഗം ($formattedId)',
          'tharavadu': 'കുറിച്ച്യർ പൂച്ചേരി തറവാട്',
          'member_id': formattedId,
          'gender': 'female',
        };
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] findMemberById error: $e');
    }
    return null;
  }

  String _cleanPhone(String? phone) {
    if (phone == null) return '';
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  /// 1. 📤 പുതിയ ലിങ്ക് അഭ്യർത്ഥന നിർമ്മിക്കുന്നു (Lineage Details സഹിതം)
  Future<String?> sendLinkRequest({
    required String senderUid,
    required String senderName,
    required String senderTharavadu,
    String? senderTharavaduId,
    String? senderGender,
    String? senderPhone,
    String? senderMemberId,
    String? senderFatherName,
    String? senderMotherName,
    String? senderFatherTharavaduId,
    String? senderFatherTharavaduName,
    String? senderMotherTharavaduId,
    String? senderMotherTharavaduName,
    String? receiverUid,
    String? receiverPhone,
    String? receiverMemberId,
    String relationshipType = 'sibling',
    String? relationshipTitle,
    Map<String, dynamic>? senderData,
  }) async {
    try {
      final cleanRecPhone = _cleanPhone(receiverPhone);
      final effSenderMemberId = senderMemberId ?? (senderUid.isNotEmpty ? formatMemberId(null, uid: senderUid) : null);
      final effReceiverMemberId = (receiverMemberId != null && receiverMemberId.isNotEmpty) ? formatMemberId(receiverMemberId) : null;

      // ഡ്യൂപ്ലിക്കേറ്റ് അഭ്യർത്ഥനകൾ ഒഴിവാക്കാൻ മുൻപ് അയച്ചിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
      Query query = _firestore
          .collection('family_link_requests')
          .where('senderUid', isEqualTo: senderUid)
          .where('status', isEqualTo: 'pending');

      if (receiverUid != null && receiverUid.isNotEmpty) {
        query = query.where('receiverUid', isEqualTo: receiverUid);
      }

      final existing = await query.limit(1).get();
      if (existing.docs.isNotEmpty) {
        debugPrint('[FamilyLinkService] Pending request already exists: ${existing.docs.first.id}');
        return existing.docs.first.id;
      }

      final docRef = _firestore.collection('family_link_requests').doc();
      final title = relationshipTitle ??
          ((senderGender?.toLowerCase() == 'female') ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ');

      final payload = <String, dynamic>{
        'id': docRef.id,
        'senderUid': senderUid,
        'senderName': senderName,
        'senderTharavadu': senderTharavadu,
        'senderTharavaduId': senderTharavaduId,
        'senderGender': senderGender,
        'senderPhone': !isDummyPhone(senderPhone) ? _cleanPhone(senderPhone) : null,
        'senderMemberId': effSenderMemberId,
        'senderFatherName': senderFatherName,
        'senderMotherName': senderMotherName,
        'senderFatherTharavaduId': senderFatherTharavaduId,
        'senderFatherTharavaduName': senderFatherTharavaduName,
        'senderMotherTharavaduId': senderMotherTharavaduId,
        'senderMotherTharavaduName': senderMotherTharavaduName,
        'receiverUid': receiverUid,
        'receiverPhone': (cleanRecPhone.isNotEmpty && !isDummyPhone(cleanRecPhone)) ? cleanRecPhone : null,
        'receiverMemberId': effReceiverMemberId,
        'relationshipType': relationshipType,
        'relationshipTitle': title,
        'status': 'pending',
        'senderData': senderData,
        'timestamp': FieldValue.serverTimestamp(),
        'created_at': FieldValue.serverTimestamp(),
      };

      await docRef.set(payload);
      debugPrint('[FamilyLinkService] Created family_link_request: ${docRef.id} with MemberID: $effReceiverMemberId');
      return docRef.id;
    } catch (e) {
      debugPrint('[FamilyLinkService] Error sending link request: $e');
      return null;
    }
  }

  /// 2. 📡 ഉപയോക്താവിനുള്ള പെൻഡിംഗ് അഭ്യർത്ഥനകൾ തത്സമയം നിരീക്ഷിക്കുന്നു (UID / Member ID വഴി)
  Stream<List<FamilyLinkRequest>> getPendingRequestsStream({
    required String currentUid,
    String? currentPhone,
    String? currentMemberId,
  }) {
    if (currentUid.isEmpty && (currentPhone == null || currentPhone.isEmpty) && (currentMemberId == null || currentMemberId.isEmpty)) {
      return Stream.value([]);
    }

    final cleanPhone = _cleanPhone(currentPhone);
    final myMemberId = (currentMemberId != null && currentMemberId.isNotEmpty)
        ? formatMemberId(currentMemberId)
        : (currentUid.isNotEmpty ? formatMemberId(null, uid: currentUid) : '');

    // receiverUid വഴിയും receiverMemberId വഴിയും ലിസൺ ചെയ്യുന്നു
    return _firestore
        .collection('family_link_requests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .handleError((err) {
          debugPrint('[FamilyLinkService] getPendingRequestsStream error: $err');
        })
        .map((snapshot) {
      final list = <FamilyLinkRequest>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final recUid = data['receiverUid']?.toString() ?? data['receiver_uid']?.toString();
        final recMemberId = data['receiverMemberId']?.toString() ?? data['receiver_member_id']?.toString();
        final recPhone = _cleanPhone(data['receiverPhone']?.toString() ?? data['receiver_phone']?.toString());
        final senderUid = data['senderUid']?.toString() ?? data['sender_uid']?.toString();

        // സ്വന്തം റിക്വസ്റ്റ് ഒഴിവാക്കുക
        if (senderUid != null && currentUid.isNotEmpty && senderUid == currentUid) continue;

        // സുരക്ഷിത ടാർഗറ്റ് പരിശോധന:
        // 1. UID കൃത്യമായി യോജിക്കുന്നു
        final bool isUidMatch = currentUid.isNotEmpty && recUid != null && recUid.isNotEmpty && recUid == currentUid;
        // 2. Member ID കൃത്യമായി യോജിക്കുന്നു (ഡെമോ ഫോൾബാക്ക് 'KM-9402' റാൻഡം മാച്ച് ഒഴിവാക്കുന്നു)
        final bool isMemberIdMatch = myMemberId.isNotEmpty &&
            recMemberId != null &&
            recMemberId.isNotEmpty &&
            recMemberId != 'KM-9402' &&
            recMemberId.toUpperCase() == myMemberId.toUpperCase();
        // 3. സാധുവായ (ഡമ്മി അല്ലാത്ത) ഫോൺ നമ്പർ യോജിക്കുന്നു
        final bool isPhoneMatch = !isDummyPhone(cleanPhone) &&
            !isDummyPhone(recPhone) &&
            recPhone == cleanPhone;

        final isTargetUser = isUidMatch || isMemberIdMatch || isPhoneMatch;

        if (isTargetUser) {
          list.add(FamilyLinkRequest.fromFirestore(doc));
        }
      }
      return list;
    });
  }

  /// 🛡️ ഇൻകമിംഗ് ലിങ്ക് റിക്വസ്റ്റ് യൂസറുടെ കുടുംബവുമായി യോജിക്കുന്നുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
  Future<bool> verifySiblingLineage(
    FamilyLinkRequest request,
    Map<String, dynamic> currentUserData,
  ) async {
    try {
      // 1. റിക്വസ്റ്റിൽ അയച്ചയാളുടെ വിവരങ്ങൾ ഉണ്ടെങ്കിൽ നേരിട്ട് താരതമ്യം ചെയ്യുന്നു
      Map<String, dynamic> senderProfile = {
        'uid': request.senderUid,
        'name': request.senderName,
        'father_name': request.senderFatherName,
        'mother_name': request.senderMotherName,
        'father_tharavadu_id': request.senderFatherTharavaduId,
        'father_tharavadu_name': request.senderFatherTharavaduName,
        'mother_tharavadu_id': request.senderMotherTharavaduId,
        'mother_tharavadu_name': request.senderMotherTharavaduName,
        'tharavadu': request.senderTharavadu,
        'tharavadu_id': request.senderTharavaduId,
        'gender': request.senderGender,
        if (request.senderData != null) ...request.senderData!,
      };

      // അയച്ചയാളുടെ പാരമ്പര്യ വിവരങ്ങൾ റിക്വസ്റ്റിൽ പൂർണ്ണമല്ലെങ്കിൽ, Firestore-ൽ നിന്ന് കണ്ടെത്തുന്നു
      final hasFather = isValidName(extractFatherName(senderProfile));
      final hasMother = isValidName(extractMotherName(senderProfile));

      if ((!hasFather || !hasMother) && request.senderUid.isNotEmpty) {
        final senderDoc = await _firestore.collection('users').doc(request.senderUid).get();
        if (senderDoc.exists && senderDoc.data() != null) {
          senderProfile.addAll(senderDoc.data()!);
        } else {
          final ftDoc = await _firestore.collection('ft_members').doc(request.senderUid).get();
          if (ftDoc.exists && ftDoc.data() != null) {
            senderProfile.addAll(ftDoc.data()!);
          }
        }
      }

      // റിസീവറുടെ ഡാറ്റയിൽ പാരമ്പര്യ വിവരങ്ങൾ പരിശോധിക്കുന്നു
      final receiverHasFather = isValidName(extractFatherName(currentUserData));
      final receiverHasMother = isValidName(extractMotherName(currentUserData));

      // റിസീവറുടെ ഡാറ്റയിലും കുറവാണെങ്കിൽ കറന്റ് യൂസറുടെ Firestore ഡോക്യുമെന്റിൽ നിന്നും എടുക്കുക
      Map<String, dynamic> receiverProfile = Map<String, dynamic>.from(currentUserData);
      final currentUid = currentUserData['uid']?.toString() ?? currentUserData['id']?.toString();
      if ((!receiverHasFather || !receiverHasMother) && currentUid != null && currentUid.isNotEmpty) {
        final recDoc = await _firestore.collection('users').doc(currentUid).get();
        if (recDoc.exists && recDoc.data() != null) {
          receiverProfile.addAll(recDoc.data()!);
        }
      }

      return areProfilesStrictSiblings(senderProfile, receiverProfile);
    } catch (e) {
      debugPrint('[FamilyLinkService] verifySiblingLineage error: $e');
      return false;
    }
  }

  /// ❌ ബന്ധമില്ലാത്ത അസാധുവായ റിക്വസ്റ്റുകൾ ഡാറ്റാബേസിൽ 'unrelated_rejected' ആക്കി മാറ്റുന്നു
  Future<void> markRequestAsUnrelated(String requestId) async {
    try {
      await _firestore.collection('family_link_requests').doc(requestId).update({
        'status': 'unrelated_rejected',
        'rejected_at': FieldValue.serverTimestamp(),
        'unrelated_detected': true,
      });
      debugPrint('[FamilyLinkService] Marked request $requestId as unrelated_rejected.');
    } catch (e) {
      debugPrint('[FamilyLinkService] Error marking request as unrelated: $e');
    }
  }

  /// 3. ✅ ലിങ്ക് അഭ്യർത്ഥന സ്വീകരിച്ച് ഇരു കുടുംബവൃക്ഷങ്ങളും ഓട്ടോമാറ്റിക്കായി പരസ്പരം ലിങ്ക് ചെയ്യുന്നു
  Future<bool> acceptLinkRequest(
    FamilyLinkRequest request, {
    required String currentUid,
    required Map<String, dynamic> currentUserData,
  }) async {
    try {
      final nowIso = DateTime.now().toIso8601String();
      final receiverName = currentUserData['name'] ??
          currentUserData['full_name'] ??
          currentUserData['first_name'] ??
          'സഹോദരൻ';
      final receiverTharavadu = currentUserData['panthi_tharavadu'] ??
          currentUserData['tharavadu'] ??
          currentUserData['mother_tharavadu_name'] ??
          'പൂച്ചേരി ചായിമ്മൽ';
      final receiverGender = (currentUserData['gender'] ?? 'male').toString().toLowerCase();
      final isReceiverMale = receiverGender == 'male';
      final myMemberId = formatMemberId(currentUserData['member_id'], uid: currentUid);

      // 1. റിക്വസ്റ്റ് സ്റ്റാറ്റസ് 'accepted' ആക്കുന്നു
      await _firestore.collection('family_link_requests').doc(request.id).update({
        'status': 'accepted',
        'receiverUid': currentUid,
        'receiverMemberId': myMemberId,
        'accepted_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });

      final senderDataMap = request.senderData ?? {
        'name': request.senderName,
        'tharavadu': request.senderTharavadu,
        'gender': request.senderGender,
        'father_name': request.senderFatherName,
        'mother_name': request.senderMotherName,
        'father_tharavadu_name': request.senderFatherTharavaduName,
        'mother_tharavadu_name': request.senderMotherTharavaduName,
      };

      final lineageResult = compareSiblingLineageDetails(p1: currentUserData, p2: senderDataMap);
      final bool isLineageVerified = lineageResult['isVerified'] == true;
      final String verificationStatus = isLineageVerified ? 'verified' : 'pending_review';

      // 2. സ്വീകരിച്ച വ്യക്തിയുടെ (Receiver) കുടുംബവൃക്ഷത്തിൽ അയച്ചയാളെ (Sender - e.g. Sister) ചേർക്കുന്നു
      final isSenderMale = (request.senderGender ?? 'female').toLowerCase() == 'male';
      final senderRole = isSenderMale ? 'ആങ്ങള' : 'പെങ്ങൾ';
      final senderTitle = resolveExactSiblingLabel(
        isSiblingFemale: !isSenderMale,
        siblingAgeOrDob: senderDataMap['dob'] ?? senderDataMap['age'],
        viewerAgeOrDob: currentUserData['dob'] ?? currentUserData['age'],
        relativeRank: senderDataMap['relative_rank'],
      );

      final senderSiblingNode = <String, dynamic>{
        'id': request.senderUid.isNotEmpty ? request.senderUid : 'sib_${DateTime.now().millisecondsSinceEpoch}',
        'uid': request.senderUid,
        'member_id': request.senderMemberId ?? formatMemberId(null, uid: request.senderUid),
        'name': request.senderName,
        'role': senderRole,
        'relation': senderRole,
        'kinship_title': senderTitle,
        'gender': isSenderMale ? 'male' : 'female',
        'tharavadu': request.senderTharavadu,
        'tharavadu_id': request.senderTharavaduId,
        'is_linked': true,
        'lineage_status': verificationStatus,
        'is_lineage_verified': isLineageVerified,
        'linked_at': nowIso,
      };

      final receiverTreeRef = _firestore
          .collection('users')
          .doc(currentUid)
          .collection('family_tree')
          .doc('tree_data');

      final batch = _firestore.batch();

      batch.set(
        receiverTreeRef,
        {
          'siblings': FieldValue.arrayUnion([senderSiblingNode]),
          'updated_at': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      batch.set(
        _firestore.collection('users').doc(currentUid),
        {
          'siblings': FieldValue.arrayUnion([senderSiblingNode]),
        },
        SetOptions(merge: true),
      );

      batch.set(
        _firestore.collection('ft_members').doc(currentUid),
        {
          'siblings': FieldValue.arrayUnion([senderSiblingNode]),
        },
        SetOptions(merge: true),
      );

      // 3. അയച്ചയാളുടെ (Sender - Sister) കുടുംബവൃക്ഷത്തിൽ സ്വീകരിച്ചയാളെ (Receiver - Brother) ചേർക്കുന്നു
      if (request.senderUid.isNotEmpty) {
        final receiverRole = isReceiverMale ? 'ആങ്ങള' : 'പെങ്ങൾ';
        final receiverTitle = resolveExactSiblingLabel(
          isSiblingFemale: !isReceiverMale,
          siblingAgeOrDob: currentUserData['dob'] ?? currentUserData['age'],
          viewerAgeOrDob: senderDataMap['dob'] ?? senderDataMap['age'],
          relativeRank: currentUserData['relative_rank'],
        );

        final receiverSiblingNode = <String, dynamic>{
          'id': currentUid,
          'uid': currentUid,
          'member_id': myMemberId,
          'name': receiverName,
          'role': receiverRole,
          'relation': receiverRole,
          'kinship_title': receiverTitle,
          'gender': isReceiverMale ? 'male' : 'female',
          'tharavadu': receiverTharavadu,
          'is_linked': true,
          'lineage_status': verificationStatus,
          'is_lineage_verified': isLineageVerified,
          'linked_at': nowIso,
        };

        final senderTreeRef = _firestore
            .collection('users')
            .doc(request.senderUid)
            .collection('family_tree')
            .doc('tree_data');

        batch.set(
          senderTreeRef,
          {
            'siblings': FieldValue.arrayUnion([receiverSiblingNode]),
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        batch.set(
          _firestore.collection('users').doc(request.senderUid),
          {
            'siblings': FieldValue.arrayUnion([receiverSiblingNode]),
          },
          SetOptions(merge: true),
        );

        batch.set(
          _firestore.collection('ft_members').doc(request.senderUid),
          {
            'siblings': FieldValue.arrayUnion([receiverSiblingNode]),
          },
          SetOptions(merge: true),
        );
      }

      await batch.commit();
      debugPrint('[FamilyLinkService] Sibling linking accepted and committed for $currentUid <-> ${request.senderUid}');
      return true;
    } catch (e) {
      debugPrint('[FamilyLinkService] Error accepting link request: $e');
      return false;
    }
  }

  /// 4. ❌ ലിങ്ക് അഭ്യർത്ഥന നിരസിക്കുന്നു (Reject)
  Future<bool> rejectLinkRequest(String requestId) async {
    try {
      await _firestore.collection('family_link_requests').doc(requestId).update({
        'status': 'rejected',
        'rejected_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      });
      debugPrint('[FamilyLinkService] Rejected link request: $requestId');
      return true;
    } catch (e) {
      debugPrint('[FamilyLinkService] Error rejecting link request: $e');
      return false;
    }
  }

  /// 5. 🔍 രജിസ്ട്രേഷൻ സമയത്ത് സഹോദര ലിങ്ക് അഭ്യർത്ഥന കർശന പാരമ്പര്യ പരിശോധനയ്ക്ക് ശേഷം മാത്രം അയയ്ക്കുന്നു
  Future<void> checkAndCreateSiblingRequestsOnRegistration({
    required String newMemberUid,
    required String newMemberName,
    required String newMemberGender,
    required String newMemberPhone,
    required String newMemberTharavadu,
    String? newMemberTharavaduId,
    String? fatherTharavaduId,
    String? fatherTharavaduName,
    String? motherTharavaduId,
    String? motherTharavaduName,
    String? fatherName,
    String? motherName,
    String? siblingPhone,
  }) async {
    try {
      final cleanSibPhone = _cleanPhone(siblingPhone);

      final newMemberProfile = <String, dynamic>{
        'uid': newMemberUid,
        'name': newMemberName,
        'gender': newMemberGender,
        'phone': newMemberPhone,
        'tharavadu': newMemberTharavadu,
        'tharavadu_id': newMemberTharavaduId,
        'father_name': fatherName,
        'mother_name': motherName,
        'father_tharavadu_id': fatherTharavaduId,
        'father_tharavadu_name': fatherTharavaduName,
        'mother_tharavadu_id': motherTharavaduId,
        'mother_tharavadu_name': motherTharavaduName,
      };

      // എ) സഹോദരന്റെ ഫോൺ നമ്പർ നൽകിയിട്ടുണ്ടെങ്കിൽ
      if (cleanSibPhone.isNotEmpty && !isDummyPhone(cleanSibPhone)) {
        String? targetUid;
        Map<String, dynamic>? candidateData;

        // ft_members-ൽ തിരയുന്നു
        final phoneQuery = await _firestore
            .collection('ft_members')
            .where('phone_clean', isEqualTo: cleanSibPhone)
            .limit(1)
            .get();

        if (phoneQuery.docs.isNotEmpty) {
          targetUid = phoneQuery.docs.first.id;
          candidateData = Map<String, dynamic>.from(phoneQuery.docs.first.data());
          candidateData['uid'] = targetUid;
        } else {
          // users-ൽ തിരയുന്നു
          final usersQuery = await _firestore
              .collection('users')
              .where('phone', isEqualTo: cleanSibPhone)
              .limit(1)
              .get();
          if (usersQuery.docs.isNotEmpty) {
            targetUid = usersQuery.docs.first.id;
            candidateData = Map<String, dynamic>.from(usersQuery.docs.first.data());
            candidateData['uid'] = targetUid;
          }
        }

        // സഹോദരന്റെ ഡാറ്റ കണ്ടെത്തിയാൽ, പാരമ്പര്യ വിവരങ്ങൾ കൃത്യമായി യോജിക്കുന്നുണ്ടോ എന്ന് കർശനമായി പരിശോധിക്കുന്നു
        if (candidateData != null) {
          if (!areProfilesStrictSiblings(newMemberProfile, candidateData)) {
            debugPrint('[FamilyLinkService] Phone candidate $targetUid does not match strict lineage. Skipping request.');
            return;
          }
        }

        await sendLinkRequest(
          senderUid: newMemberUid,
          senderName: newMemberName,
          senderTharavadu: newMemberTharavadu,
          senderTharavaduId: newMemberTharavaduId,
          senderGender: newMemberGender,
          senderPhone: newMemberPhone,
          senderFatherName: fatherName,
          senderMotherName: motherName,
          senderFatherTharavaduId: fatherTharavaduId,
          senderFatherTharavaduName: fatherTharavaduName,
          senderMotherTharavaduId: motherTharavaduId,
          senderMotherTharavaduName: motherTharavaduName,
          senderData: newMemberProfile,
          receiverUid: targetUid,
          receiverPhone: cleanSibPhone,
          relationshipType: 'sibling',
          relationshipTitle: newMemberGender.toLowerCase() == 'female' ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ',
        );
      }

      // ബി) ജൈവിക മാതാപിതാക്കൾ (Biological Parents) ഒരേപോലെ വരുന്ന നിലവിലുള്ള അംഗങ്ങളെ കണ്ടെത്തുന്നു
      // കർശന നിബന്ധന: മാതാവിന്റെയും പിതാവിന്റെയും പേരും തറവാടും സാധുവായിരിക്കണം!
      if (isValidName(fatherName) &&
          isValidName(motherName) &&
          isValidTharavadu(motherTharavaduId, motherTharavaduName) &&
          isValidTharavadu(fatherTharavaduId, fatherTharavaduName)) {
        
        Query candidateQuery = _firestore.collection('ft_members');
        if (motherTharavaduId != null && motherTharavaduId.isNotEmpty) {
          candidateQuery = candidateQuery.where('mother_tharavadu_id', isEqualTo: motherTharavaduId);
        }
        if (fatherTharavaduId != null && fatherTharavaduId.isNotEmpty) {
          candidateQuery = candidateQuery.where('father_tharavadu_id', isEqualTo: fatherTharavaduId);
        }

        final matches = await candidateQuery.limit(20).get();

        for (final doc in matches.docs) {
          if (doc.id == newMemberUid) continue;
          final docData = Map<String, dynamic>.from(doc.data() as Map);
          docData['uid'] = doc.id;

          // കർശന പരിശോധന: മാതാവിന്റെ പേരും പിതാവിന്റെ പേരും പൂർണ്ണമായും ഒത്തുപോകുന്നുണ്ടോ?
          if (!areProfilesStrictSiblings(newMemberProfile, docData)) {
            // Unrelated profile! Completely ignore!
            continue;
          }

          final recPhone = docData['phone_clean']?.toString() ?? docData['phone']?.toString();

          await sendLinkRequest(
            senderUid: newMemberUid,
            senderName: newMemberName,
            senderTharavadu: newMemberTharavadu,
            senderTharavaduId: newMemberTharavaduId,
            senderGender: newMemberGender,
            senderPhone: newMemberPhone,
            senderFatherName: fatherName,
            senderMotherName: motherName,
            senderFatherTharavaduId: fatherTharavaduId,
            senderFatherTharavaduName: fatherTharavaduName,
            senderMotherTharavaduId: motherTharavaduId,
            senderMotherTharavaduName: motherTharavaduName,
            senderData: newMemberProfile,
            receiverUid: doc.id,
            receiverPhone: (recPhone != null && !isDummyPhone(recPhone)) ? recPhone : null,
            relationshipType: 'sibling',
            relationshipTitle: newMemberGender.toLowerCase() == 'female' ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ',
          );
        }
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] Error in auto-match sibling registration: $e');
    }
  }

  /// 👨‍👧‍👦 രക്ഷിതാവ്-കുട്ടി പരസ്പര ലിങ്കിംഗ് (Two-Way Parent-Child Reciprocal Linking)
  /// If a parent adds a child or a child registers under a parent,
  /// this updates both the parent's record (adding child ID to children list)
  /// and the child's record (linking parent ID and parent details).
  Future<Map<String, String?>> performTwoWayParentChildLinking({
    required String memberUid,
    required String memberName,
    required String memberGender,
    String? memberPhone,
    String? memberTharavadu,
    String? memberTharavaduId,
    String? memberDob,
    String? fatherId,
    String? fatherName,
    String? fatherPhone,
    String? fatherTharavaduId,
    String? fatherTharavaduName,
    String? motherId,
    String? motherName,
    String? motherPhone,
    String? motherTharavaduId,
    String? motherTharavaduName,
    List<Map<String, dynamic>>? childrenList,
  }) async {
    final result = <String, String?>{
      'fatherId': null,
      'motherId': null,
    };

    try {
      final cleanMemberPhone = _cleanPhone(memberPhone);

      // ── PART 1: IF THIS MEMBER IS REGISTERING WITH PARENT DETAILS / IDENTIFIERS ──
      String? resolvedFatherId = (fatherId != null && fatherId.trim().isNotEmpty) ? fatherId.trim() : null;
      String? resolvedMotherId = (motherId != null && motherId.trim().isNotEmpty) ? motherId.trim() : null;
      Map<String, dynamic>? fatherDocData;
      Map<String, dynamic>? motherDocData;

      // 1.1 Find Father by ID, Phone, or Name + Tharavadu
      if (resolvedFatherId == null) {
        final cleanFPhone = _cleanPhone(fatherPhone);
        if (cleanFPhone.isNotEmpty && !isDummyPhone(cleanFPhone)) {
          final fPhoneMatch = await _firestore.collection('ft_members').where('phone_clean', isEqualTo: cleanFPhone).limit(1).get();
          if (fPhoneMatch.docs.isNotEmpty) {
            resolvedFatherId = fPhoneMatch.docs.first.id;
            fatherDocData = fPhoneMatch.docs.first.data();
          } else {
            final uPhoneMatch = await _firestore.collection('users').where('phone', isEqualTo: cleanFPhone).limit(1).get();
            if (uPhoneMatch.docs.isNotEmpty) {
              resolvedFatherId = uPhoneMatch.docs.first.id;
              fatherDocData = uPhoneMatch.docs.first.data();
            }
          }
        }
      }

      if (resolvedFatherId == null && isValidName(fatherName)) {
        Query q = _firestore.collection('ft_members').where('gender', isEqualTo: 'Male');
        if (fatherTharavaduId != null && fatherTharavaduId.isNotEmpty) {
          q = q.where('mother_tharavadu_id', isEqualTo: fatherTharavaduId);
        }
        final qSnap = await q.limit(20).get();
        for (final doc in qSnap.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final docName = (data['full_name'] ?? data['name'])?.toString();
          if (areNamesMatching(docName, fatherName)) {
            resolvedFatherId = doc.id;
            fatherDocData = data;
            break;
          }
        }
      }

      if (resolvedFatherId != null && fatherDocData == null) {
        final docSnap = await _firestore.collection('users').doc(resolvedFatherId).get();
        if (docSnap.exists) {
          fatherDocData = docSnap.data();
        } else {
          final ftSnap = await _firestore.collection('ft_members').doc(resolvedFatherId).get();
          if (ftSnap.exists) fatherDocData = ftSnap.data();
        }
      }

      // 1.2 Find Mother by ID, Phone, or Name + Tharavadu
      if (resolvedMotherId == null) {
        final cleanMPhone = _cleanPhone(motherPhone);
        if (cleanMPhone.isNotEmpty && !isDummyPhone(cleanMPhone)) {
          final mPhoneMatch = await _firestore.collection('ft_members').where('phone_clean', isEqualTo: cleanMPhone).limit(1).get();
          if (mPhoneMatch.docs.isNotEmpty) {
            resolvedMotherId = mPhoneMatch.docs.first.id;
            motherDocData = mPhoneMatch.docs.first.data();
          } else {
            final uPhoneMatch = await _firestore.collection('users').where('phone', isEqualTo: cleanMPhone).limit(1).get();
            if (uPhoneMatch.docs.isNotEmpty) {
              resolvedMotherId = uPhoneMatch.docs.first.id;
              motherDocData = uPhoneMatch.docs.first.data();
            }
          }
        }
      }

      if (resolvedMotherId == null && isValidName(motherName)) {
        Query q = _firestore.collection('ft_members').where('gender', isEqualTo: 'Female');
        if (motherTharavaduId != null && motherTharavaduId.isNotEmpty) {
          q = q.where('mother_tharavadu_id', isEqualTo: motherTharavaduId);
        }
        final qSnap = await q.limit(20).get();
        for (final doc in qSnap.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final docName = (data['full_name'] ?? data['name'])?.toString();
          if (areNamesMatching(docName, motherName)) {
            resolvedMotherId = doc.id;
            motherDocData = data;
            break;
          }
        }
      }

      if (resolvedMotherId != null && motherDocData == null) {
        final docSnap = await _firestore.collection('users').doc(resolvedMotherId).get();
        if (docSnap.exists) {
          motherDocData = docSnap.data();
        } else {
          final ftSnap = await _firestore.collection('ft_members').doc(resolvedMotherId).get();
          if (ftSnap.exists) motherDocData = ftSnap.data();
        }
      }

      // If father was found and has spouse, auto-link mother from spouse if missing
      if (resolvedFatherId != null && resolvedMotherId == null && fatherDocData != null) {
        final sUid = (fatherDocData['wife_uid'] ?? fatherDocData['spouse_uid'])?.toString();
        if (sUid != null && sUid.isNotEmpty) {
          resolvedMotherId = sUid;
        }
      }

      // If mother was found and has spouse, auto-link father from spouse if missing
      if (resolvedMotherId != null && resolvedFatherId == null && motherDocData != null) {
        final sUid = (motherDocData['husband_uid'] ?? motherDocData['spouse_uid'])?.toString();
        if (sUid != null && sUid.isNotEmpty) {
          resolvedFatherId = sUid;
        }
      }

      result['fatherId'] = resolvedFatherId;
      result['motherId'] = resolvedMotherId;

      // Child payload to add to parents' records
      final childEntry = <String, dynamic>{
        'id': memberUid,
        'uid': memberUid,
        'name': memberName,
        'fullName': memberName,
        'full_name': memberName,
        'gender': memberGender,
        if (memberDob != null && memberDob.isNotEmpty) 'dob': memberDob,
        if (memberPhone != null && memberPhone.isNotEmpty) 'phone': memberPhone,
        if (cleanMemberPhone.isNotEmpty) 'phone_clean': cleanMemberPhone,
        'tharavadu': memberTharavadu ?? '',
        'tharavadu_id': memberTharavaduId ?? '',
      };

      // 1.3 Link child doc with parent IDs
      final childUpdates = <String, dynamic>{};
      if (resolvedFatherId != null) {
        childUpdates['father_id'] = resolvedFatherId;
        childUpdates['fatherId'] = resolvedFatherId;
        childUpdates['father_uid'] = resolvedFatherId;
        childUpdates['linked_father_uid'] = resolvedFatherId;
        if (fatherDocData != null) {
          final fName = (fatherDocData['full_name'] ?? fatherDocData['name'] ?? fatherName)?.toString();
          if (fName != null && fName.isNotEmpty && fName != 'അച്ഛൻ' && fName != 'N/A') {
            childUpdates['father_name'] = fName;
            childUpdates['fatherName'] = fName;
            childUpdates['father_full_name'] = fName;
          }
        }
      }
      if (resolvedMotherId != null) {
        childUpdates['mother_id'] = resolvedMotherId;
        childUpdates['motherId'] = resolvedMotherId;
        childUpdates['mother_uid'] = resolvedMotherId;
        childUpdates['linked_mother_uid'] = resolvedMotherId;
        if (motherDocData != null) {
          final mName = (motherDocData['full_name'] ?? motherDocData['name'] ?? motherName)?.toString();
          if (mName != null && mName.isNotEmpty && mName != 'അമ്മ' && mName != 'N/A') {
            childUpdates['mother_name'] = mName;
            childUpdates['motherName'] = mName;
            childUpdates['mother_full_name'] = mName;
          }
        }
      }

      if (childUpdates.isNotEmpty) {
        final batch = _firestore.batch();
        batch.set(_firestore.collection('users').doc(memberUid), childUpdates, SetOptions(merge: true));
        batch.set(_firestore.collection('ft_members').doc(memberUid), childUpdates, SetOptions(merge: true));
        batch.set(_firestore.collection('users').doc(memberUid).collection('family_tree').doc('tree_data'), {
          if (resolvedFatherId != null) 'father': {
            'id': resolvedFatherId,
            'uid': resolvedFatherId,
            if (childUpdates['father_name'] != null) 'name': childUpdates['father_name'],
            if (childUpdates['father_name'] != null) 'fullName': childUpdates['father_name'],
            if (childUpdates['father_name'] != null) 'full_name': childUpdates['father_name'],
          },
          if (resolvedMotherId != null) 'mother': {
            'id': resolvedMotherId,
            'uid': resolvedMotherId,
            if (childUpdates['mother_name'] != null) 'name': childUpdates['mother_name'],
            if (childUpdates['mother_name'] != null) 'fullName': childUpdates['mother_name'],
            if (childUpdates['mother_name'] != null) 'full_name': childUpdates['mother_name'],
          },
        }, SetOptions(merge: true));
        await batch.commit();
      }

      // 1.4 Reciprocally add child to Father's record
      if (resolvedFatherId != null) {
        await _addChildToParentRecord(resolvedFatherId, childEntry);
      }

      // 1.5 Reciprocally add child to Mother's record
      if (resolvedMotherId != null) {
        await _addChildToParentRecord(resolvedMotherId, childEntry);
      }

      // ── PART 2: IF THIS MEMBER IS A PARENT WITH CHILDREN (childrenList) ──
      if (childrenList != null && childrenList.isNotEmpty) {
        for (final child in childrenList) {
          final cPhone = _cleanPhone(child['phone']?.toString() ?? child['phone_clean']?.toString());
          String? matchedChildUid = (child['uid'] ?? child['id'])?.toString();
          if (matchedChildUid != null && (matchedChildUid.startsWith('child_') || matchedChildUid.startsWith('c_'))) {
            matchedChildUid = null;
          }

          if (matchedChildUid == null && cPhone.isNotEmpty && !isDummyPhone(cPhone)) {
            final snap = await _firestore.collection('ft_members').where('phone_clean', isEqualTo: cPhone).limit(1).get();
            if (snap.docs.isNotEmpty) {
              matchedChildUid = snap.docs.first.id;
            } else {
              final uSnap = await _firestore.collection('users').where('phone', isEqualTo: cPhone).limit(1).get();
              if (uSnap.docs.isNotEmpty) matchedChildUid = uSnap.docs.first.id;
            }
          }

          if (matchedChildUid != null) {
            final parentIsMale = memberGender.toLowerCase() == 'male';
            final updatesForChild = <String, dynamic>{
              if (parentIsMale) ...{
                'father_id': memberUid,
                'fatherId': memberUid,
                'father_uid': memberUid,
                'father_name': memberName,
                'fatherName': memberName,
                'father_full_name': memberName,
              } else ...{
                'mother_id': memberUid,
                'motherId': memberUid,
                'mother_uid': memberUid,
                'mother_name': memberName,
                'motherName': memberName,
                'mother_full_name': memberName,
              }
            };
            final childBatch = _firestore.batch();
            childBatch.set(_firestore.collection('users').doc(matchedChildUid), updatesForChild, SetOptions(merge: true));
            childBatch.set(_firestore.collection('ft_members').doc(matchedChildUid), updatesForChild, SetOptions(merge: true));
            childBatch.set(_firestore.collection('users').doc(matchedChildUid).collection('family_tree').doc('tree_data'), {
              if (parentIsMale) 'father': {
                'id': memberUid,
                'uid': memberUid,
                'name': memberName,
                'fullName': memberName,
                'full_name': memberName,
              } else 'mother': {
                'id': memberUid,
                'uid': memberUid,
                'name': memberName,
                'fullName': memberName,
                'full_name': memberName,
              }
            }, SetOptions(merge: true));
            await childBatch.commit();
          }
        }
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] performTwoWayParentChildLinking error: $e');
    }

    return result;
  }

  /// 👶 കുട്ടിയെ മാതാപിതാക്കളുടെ ലിസ്റ്റിലേക്ക് ചേർക്കുന്നു (Deduplicated Child Sync)
  Future<void> _addChildToParentRecord(String parentUid, Map<String, dynamic> childEntry) async {
    try {
      final pDoc = await _firestore.collection('users').doc(parentUid).get();
      final pData = pDoc.data() ?? {};
      final List<dynamic> existingChildren = List.from(pData['children'] is List ? pData['children'] : []);

      final childUid = childEntry['uid'] ?? childEntry['id'];
      final childName = childEntry['name']?.toString().toLowerCase().trim();

      bool found = false;
      for (int i = 0; i < existingChildren.length; i++) {
        if (existingChildren[i] is Map) {
          final c = Map<String, dynamic>.from(existingChildren[i] as Map);
          final cId = c['uid'] ?? c['id'];
          final cName = c['name']?.toString().toLowerCase().trim();
          if ((childUid != null && cId == childUid) || (childName != null && cName == childName)) {
            existingChildren[i] = {...c, ...childEntry};
            found = true;
            break;
          }
        }
      }

      if (!found) {
        existingChildren.add(childEntry);
      }

      final batch = _firestore.batch();
      batch.set(_firestore.collection('users').doc(parentUid), {
        'children': existingChildren,
        'children_count': existingChildren.length,
      }, SetOptions(merge: true));

      batch.set(_firestore.collection('ft_members').doc(parentUid), {
        'children': existingChildren,
        'children_count': existingChildren.length,
      }, SetOptions(merge: true));

      batch.set(_firestore.collection('users').doc(parentUid).collection('family_tree').doc('tree_data'), {
        'children': existingChildren,
      }, SetOptions(merge: true));

      await batch.commit();

      // If this parent has a linked spouse, also sync children with spouse
      final sUid = (pData['wife_uid'] ?? pData['husband_uid'] ?? pData['spouse_uid'] ?? pData['linked_spouse_uid'])?.toString();
      if (sUid != null && sUid.isNotEmpty && sUid != parentUid) {
        final sDoc = await _firestore.collection('users').doc(sUid).get();
        if (sDoc.exists) {
          final sData = sDoc.data() ?? {};
          final List<dynamic> sChildren = List.from(sData['children'] is List ? sData['children'] : []);
          bool sFound = false;
          for (int i = 0; i < sChildren.length; i++) {
            if (sChildren[i] is Map) {
              final c = Map<String, dynamic>.from(sChildren[i] as Map);
              final cId = c['uid'] ?? c['id'];
              final cName = c['name']?.toString().toLowerCase().trim();
              if ((childUid != null && cId == childUid) || (childName != null && cName == childName)) {
                sChildren[i] = {...c, ...childEntry};
                sFound = true;
                break;
              }
            }
          }
          if (!sFound) sChildren.add(childEntry);

          final sBatch = _firestore.batch();
          sBatch.set(_firestore.collection('users').doc(sUid), {
            'children': sChildren,
            'children_count': sChildren.length,
          }, SetOptions(merge: true));
          sBatch.set(_firestore.collection('ft_members').doc(sUid), {
            'children': sChildren,
            'children_count': sChildren.length,
          }, SetOptions(merge: true));
          sBatch.set(_firestore.collection('users').doc(sUid).collection('family_tree').doc('tree_data'), {
            'children': sChildren,
          }, SetOptions(merge: true));
          await sBatch.commit();
        }
      }
    } catch (e) {
      debugPrint('[_addChildToParentRecord] error: $e');
    }
  }

  /// 💍 ഭാര്യ-ഭർത്താവ് യാന്ത്രിക ലിങ്കിംഗ് (Automatic Mutual Spouse Linking)
  /// Connects husband and wife profiles mutually across ft_members, users, and tree_data
  Future<String?> performAutomaticSpouseLinking({
    required String userUid,
    required String userName,
    required String userGender,
    required bool isMarried,
    String? userPhone,
    String? userTharavadu,
    String? userTharavaduId,
    String? spouseName,
    String? spousePhone,
    String? spouseTharavaduId,
    String? spouseTharavaduName,
    String? explicitSpouseUid,
    List<Map<String, dynamic>>? childrenList,
  }) async {
    if (!isMarried) return null;
    try {
      final isMale = userGender.toLowerCase() == 'male';
      String? matchedSpouseUid = (explicitSpouseUid != null && explicitSpouseUid.trim().isNotEmpty) ? explicitSpouseUid.trim() : null;
      Map<String, dynamic>? matchedSpouseData;

      // 1. Match by phone
      final cleanSpPhone = _cleanPhone(spousePhone);
      if (matchedSpouseUid == null && cleanSpPhone.isNotEmpty && !isDummyPhone(cleanSpPhone)) {
        final snap = await _firestore.collection('ft_members').where('phone_clean', isEqualTo: cleanSpPhone).limit(1).get();
        if (snap.docs.isNotEmpty && snap.docs.first.id != userUid) {
          matchedSpouseUid = snap.docs.first.id;
          matchedSpouseData = snap.docs.first.data();
        } else {
          final uSnap = await _firestore.collection('users').where('phone', isEqualTo: cleanSpPhone).limit(1).get();
          if (uSnap.docs.isNotEmpty && uSnap.docs.first.id != userUid) {
            matchedSpouseUid = uSnap.docs.first.id;
            matchedSpouseData = uSnap.docs.first.data();
          }
        }
      }

      // 2. Match by Name and Tharavadu if not yet matched
      if (matchedSpouseUid == null && isValidName(spouseName)) {
        final targetGender = isMale ? 'Female' : 'Male';
        Query q = _firestore.collection('ft_members').where('gender', isEqualTo: targetGender).where('is_married', isEqualTo: true);
        if (spouseTharavaduId != null && spouseTharavaduId.isNotEmpty) {
          q = q.where('mother_tharavadu_id', isEqualTo: spouseTharavaduId);
        }
        final qSnap = await q.limit(20).get();
        for (final doc in qSnap.docs) {
          if (doc.id == userUid) continue;
          final d = doc.data() as Map<String, dynamic>;
          final cName = (d['full_name'] ?? d['name'])?.toString();
          if (areNamesMatching(cName, spouseName)) {
            final candSpouseName = (d['spouse_name'] ?? d['wife_name'] ?? d['husband_name'])?.toString();
            if (candSpouseName == null || candSpouseName.isEmpty || areNamesMatching(candSpouseName, userName)) {
              matchedSpouseUid = doc.id;
              matchedSpouseData = d;
              break;
            }
          }
        }
      }

      if (matchedSpouseUid != null && matchedSpouseUid != userUid) {
        if (matchedSpouseData == null) {
          final doc = await _firestore.collection('users').doc(matchedSpouseUid).get();
          if (doc.exists) {
            matchedSpouseData = doc.data();
          } else {
            final ftDoc = await _firestore.collection('ft_members').doc(matchedSpouseUid).get();
            if (ftDoc.exists) matchedSpouseData = ftDoc.data();
          }
        }

        final effSpouseName = (matchedSpouseData?['full_name'] ?? matchedSpouseData?['name'] ?? spouseName ?? '').toString();
        final effSpouseTharavadu = (matchedSpouseData?['mother_tharavadu_name'] ?? matchedSpouseData?['tharavadu'] ?? spouseTharavaduName ?? '').toString();
        final effSpouseTharavaduId = (matchedSpouseData?['mother_tharavadu_id'] ?? matchedSpouseData?['tharavadu_id'] ?? spouseTharavaduId ?? '').toString();

        // 2.1 Update current user doc
        final currentUserUpdates = <String, dynamic>{
          'is_married': true,
          'is_spouse_linked': true,
          'spouse_uid': matchedSpouseUid,
          'spouseUid': matchedSpouseUid,
          'linked_spouse_uid': matchedSpouseUid,
          'spouse_name': effSpouseName,
          'spouseName': effSpouseName,
          'spouse_tharavadu_name': effSpouseTharavadu,
          'spouse_tharavadu_id': effSpouseTharavaduId,
          if (isMale) ...{
            'wife_uid': matchedSpouseUid,
            'wifeUid': matchedSpouseUid,
            'wife_name': effSpouseName,
            'wifeName': effSpouseName,
            'wife_tharavadu_name': effSpouseTharavadu,
            'wife_tharavadu_id': effSpouseTharavaduId,
          } else ...{
            'husband_uid': matchedSpouseUid,
            'husbandUid': matchedSpouseUid,
            'husband_name': effSpouseName,
            'husbandName': effSpouseName,
            'husband_tharavadu_name': effSpouseTharavadu,
            'husband_tharavadu_id': effSpouseTharavaduId,
          },
          'spouse_linked_at': FieldValue.serverTimestamp(),
        };

        // 2.2 Update spouse doc
        final spouseUpdates = <String, dynamic>{
          'is_married': true,
          'is_spouse_linked': true,
          'spouse_uid': userUid,
          'spouseUid': userUid,
          'linked_spouse_uid': userUid,
          'spouse_name': userName,
          'spouseName': userName,
          'spouse_tharavadu_name': userTharavadu ?? '',
          'spouse_tharavadu_id': userTharavaduId ?? '',
          if (!isMale) ...{
            'wife_uid': userUid,
            'wifeUid': userUid,
            'wife_name': userName,
            'wifeName': userName,
            'wife_tharavadu_name': userTharavadu ?? '',
            'wife_tharavadu_id': userTharavaduId ?? '',
          } else ...{
            'husband_uid': userUid,
            'husbandUid': userUid,
            'husband_name': userName,
            'husbandName': userName,
            'husband_tharavadu_name': userTharavadu ?? '',
            'husband_tharavadu_id': userTharavaduId ?? '',
          },
          'spouse_linked_at': FieldValue.serverTimestamp(),
        };

        final batch = _firestore.batch();
        batch.set(_firestore.collection('users').doc(userUid), currentUserUpdates, SetOptions(merge: true));
        batch.set(_firestore.collection('ft_members').doc(userUid), currentUserUpdates, SetOptions(merge: true));
        batch.set(_firestore.collection('users').doc(matchedSpouseUid), spouseUpdates, SetOptions(merge: true));
        batch.set(_firestore.collection('ft_members').doc(matchedSpouseUid), spouseUpdates, SetOptions(merge: true));

        // Update tree_data on both
        batch.set(_firestore.collection('users').doc(userUid).collection('family_tree').doc('tree_data'), {
          'spouse': {
            'name': effSpouseName,
            'fullName': effSpouseName,
            'full_name': effSpouseName,
            'uid': matchedSpouseUid,
            'id': matchedSpouseUid,
            'role': isMale ? 'ഭാര്യ' : 'ഭർത്താവ്',
            'gender': isMale ? 'female' : 'male',
            'tharavadu': effSpouseTharavadu,
            'tharavadu_id': effSpouseTharavaduId,
          },
        }, SetOptions(merge: true));

        batch.set(_firestore.collection('users').doc(matchedSpouseUid).collection('family_tree').doc('tree_data'), {
          'spouse': {
            'name': userName,
            'fullName': userName,
            'full_name': userName,
            'uid': userUid,
            'id': userUid,
            'role': isMale ? 'ഭർത്താവ്' : 'ഭാര്യ',
            'gender': isMale ? 'male' : 'female',
            'tharavadu': userTharavadu ?? '',
            'tharavadu_id': userTharavaduId ?? '',
          },
        }, SetOptions(merge: true));

        await batch.commit();

        // 2.3 Merge and sync children across both spouses
        await _syncSpouseChildren(userUid, matchedSpouseUid, isMale ? userUid : matchedSpouseUid, isMale ? matchedSpouseUid : userUid, userName, effSpouseName);

        return matchedSpouseUid;
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] performAutomaticSpouseLinking error: $e');
    }
    return null;
  }

  /// 👨‍👩‍👧‍👦 ദമ്പതികൾക്കിടയിൽ മക്കളുടെ വിവരങ്ങൾ ഒരുപോലെ സമന്വയിപ്പിക്കുന്നു (Multi-directional Nuclear Family Sync)
  Future<void> _syncSpouseChildren(
    String u1,
    String u2,
    String fatherUid,
    String motherUid,
    String fatherName,
    String motherName,
  ) async {
    try {
      final doc1 = await _firestore.collection('users').doc(u1).get();
      final doc2 = await _firestore.collection('users').doc(u2).get();
      final list1 = (doc1.data()?['children'] is List) ? List.from(doc1.data()!['children']) : [];
      final list2 = (doc2.data()?['children'] is List) ? List.from(doc2.data()!['children']) : [];

      final mergedMap = <String, Map<String, dynamic>>{};
      for (final item in [...list1, ...list2]) {
        if (item is Map) {
          final c = Map<String, dynamic>.from(item);
          final key = (c['uid'] ?? c['id'] ?? '${c['name']}_${c['gender']}').toString().toLowerCase().trim();
          if (!mergedMap.containsKey(key)) {
            mergedMap[key] = c;
          }
        }
      }

      final mergedChildren = mergedMap.values.toList();
      if (mergedChildren.isNotEmpty) {
        final batch = _firestore.batch();
        for (final uid in [u1, u2]) {
          batch.set(_firestore.collection('users').doc(uid), {
            'children': mergedChildren,
            'children_count': mergedChildren.length,
          }, SetOptions(merge: true));
          batch.set(_firestore.collection('ft_members').doc(uid), {
            'children': mergedChildren,
            'children_count': mergedChildren.length,
          }, SetOptions(merge: true));
          batch.set(_firestore.collection('users').doc(uid).collection('family_tree').doc('tree_data'), {
            'children': mergedChildren,
          }, SetOptions(merge: true));
        }
        await batch.commit();

        // Also ensure all children with accounts link both parents
        for (final c in mergedChildren) {
          final cUid = c['uid'] ?? c['id'];
          if (cUid != null && !cUid.toString().startsWith('child_') && !cUid.toString().startsWith('c_')) {
            final childBatch = _firestore.batch();
            final parentLinks = {
              'father_id': fatherUid,
              'fatherId': fatherUid,
              'father_uid': fatherUid,
              'father_name': fatherName,
              'fatherName': fatherName,
              'mother_id': motherUid,
              'motherId': motherUid,
              'mother_uid': motherUid,
              'mother_name': motherName,
              'motherName': motherName,
            };
            childBatch.set(_firestore.collection('users').doc(cUid.toString()), parentLinks, SetOptions(merge: true));
            childBatch.set(_firestore.collection('ft_members').doc(cUid.toString()), parentLinks, SetOptions(merge: true));
            childBatch.set(_firestore.collection('users').doc(cUid.toString()).collection('family_tree').doc('tree_data'), {
              'father': {'id': fatherUid, 'uid': fatherUid, 'name': fatherName},
              'mother': {'id': motherUid, 'uid': motherUid, 'name': motherName},
            }, SetOptions(merge: true));
            await childBatch.commit();
          }
        }
      }
    } catch (e) {
      debugPrint('[_syncSpouseChildren] error: $e');
    }
  }

  /// 📲 ഫോൺ നമ്പർ ഉപയോഗിച്ച് സഹോദരനെ/സഹോദരിയെ ബന്ധിപ്പിക്കുന്നു:
  /// 1. യൂസർ ആപ്പിലുണ്ടോ എന്ന് പരിശോധിക്കുന്നു.
  /// 2. യൂസറിന് ആപ്പുണ്ടെങ്കിൽ: ഇൻ-ആപ്പ് ലിങ്കിംഗ് റിക്വസ്റ്റ് അയക്കുന്നു (ആങ്ങളയാണോ / പെങ്ങളാണോ സ്വീകരിക്കുക).
  /// 3. യൂസറിന് ആപ്പില്ലെങ്കിൽ: SMS ക്ഷണസന്ദേശം അയക്കുന്നു ([APP_DOWNLOAD_LINK] സഹിതം).
  Future<Map<String, dynamic>> processSiblingLinkByPhone({
    required String senderUid,
    required String senderName,
    required String senderTharavadu,
    required bool isUserMale,
    required String selectedSiblingGender, // 'male' | 'female'
    required String receiverPhone,
    String? cachedPhone,
  }) async {
    final appDownloadLink =
        SupportContactService.instance.current.buildUrl('/download');
    final cleanPhone = _cleanPhone(receiverPhone);

    if (cleanPhone.length < 10 || isDummyPhone(cleanPhone)) {
      return {
        'success': false,
        'hasApp': false,
        'message': 'സാധുവായ 10 അക്ക ഫോൺ നമ്പർ നൽകുക.',
      };
    }

    try {
      final targetUser = await checkUserAccountByPhone(cleanPhone);
      final bool hasApp = targetUser != null;

      final bool isSibMale = selectedSiblingGender == 'male';
      final relationshipTitle = isSibMale ? 'ആങ്ങളയാണോ / പെങ്ങളാണോ' : 'പെങ്ങളയാണോ / ആങ്ങളയാണോ';
      final sibRoleTitle = isSibMale ? 'ആങ്ങള (സഹോദരൻ)' : 'പെങ്ങൾ (സഹോദരി)';

      if (hasApp) {
        final targetUid = targetUser['uid']?.toString() ?? '';
        final requestId = await sendLinkRequest(
          senderUid: senderUid,
          senderName: senderName,
          senderTharavadu: senderTharavadu,
          senderGender: isUserMale ? 'male' : 'female',
          senderPhone: cachedPhone,
          receiverUid: targetUid,
          receiverPhone: cleanPhone,
          relationshipType: 'sibling',
          relationshipTitle: relationshipTitle,
          senderData: {
            'name': senderName,
            'tharavadu': senderTharavadu,
            'gender': isUserMale ? 'male' : 'female',
            'phone': cachedPhone,
            'sibling_gender': selectedSiblingGender,
            'question': '$senderName ($senderTharavadu) താങ്കളെ കുടുംബവൃക്ഷത്തിൽ $sibRoleTitle ആയി ബന്ധിപ്പിക്കാൻ ആഗ്രഹിക്കുന്നു. നിങ്ങൾ ആങ്ങളയാണോ അതോ പെങ്ങളാണോ എന്ന് സ്ഥിരീകരിക്കുക.',
          },
        );

        if (targetUid.isNotEmpty) {
          try {
            if (await NotificationRecipientGuard.isSelfNotification(
              actorUid: senderUid,
              recipientUid: targetUid,
              recipientEmail: targetUser['email']?.toString(),
              recipientProfile: targetUser,
            )) {
              return {
                'success': false,
                'hasApp': true,
                'message': 'Cannot send a family link request to the same account.',
              };
            }
            final linkNotifData = <String, dynamic>{
              'title': 'കുടുംബബന്ധ ലിങ്കിംഗ് അഭ്യർത്ഥന',
              'body': '$senderName ($senderTharavadu) താങ്കളെ കുടുംബവൃക്ഷത്തിൽ $sibRoleTitle ആയി ബന്ധിപ്പിക്കാൻ ആഗ്രഹിക്കുന്നു. നിങ്ങൾ ആങ്ങളയാണോ പെങ്ങളാണോ എന്ന് സ്ഥിരീകരിക്കുക.',
              'type': 'family_link_request',
              'request_id': requestId,
              'sender_uid': senderUid,
              'created_at': FieldValue.serverTimestamp(),
              'is_read': false,
            };
            await _firestore
                .collection('users')
                .doc(targetUid)
                .collection('notifications')
                .add(linkNotifData);
            await _firestore.collection('notifications').add({
              'user_id': targetUid,
              ...linkNotifData,
            });
          } catch (_) {}
        }

        return {
          'success': true,
          'hasApp': true,
          'targetName': targetUser['name'] ?? 'കുടുംബാംഗം',
          'message': '${targetUser['name'] ?? 'കുടുംബാംഗം'} ആപ്പിൽ നിലവിലുണ്ട്. ആങ്ങളയാണോ/പെങ്ങളാണോ എന്ന് സ്ഥിരീകരിക്കാൻ ഇൻ-ആപ്പ് ലിങ്കിംഗ് അഭ്യർത്ഥന അയച്ചു!',
        };
      } else {
        await sendLinkRequest(
          senderUid: senderUid,
          senderName: senderName,
          senderTharavadu: senderTharavadu,
          senderGender: isUserMale ? 'male' : 'female',
          senderPhone: cachedPhone,
          receiverPhone: cleanPhone,
          relationshipType: 'sibling',
          relationshipTitle: relationshipTitle,
          senderData: {
            'name': senderName,
            'tharavadu': senderTharavadu,
            'gender': isUserMale ? 'male' : 'female',
            'phone': cachedPhone,
            'sibling_gender': selectedSiblingGender,
          },
        );

        final smsMessage = 'പ്രിയ കുടുംബാംഗം, $senderName ($senderTharavadu) താങ്കളെ കുറിച്ച്യർ മാട്രിമോണി കുടുംബവൃക്ഷത്തിൽ $sibRoleTitle ആയി (ആങ്ങളയാണോ/പെങ്ങളാണോ) ബന്ധിപ്പിക്കാൻ ആഗ്രഹിക്കുന്നു. സ്ഥിരീകരിക്കാനും ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്യാനും ഇവിടെ ക്ലിക്ക് ചെയ്യുക: $appDownloadLink';

        sendSmsInvite(cleanPhone, smsMessage);

        return {
          'success': true,
          'hasApp': false,
          'smsMessage': smsMessage,
          'cleanPhone': cleanPhone,
          'message': 'അംഗം ആപ്പിൽ ഇല്ല. ആങ്ങളയാണോ/പെങ്ങളാണോ എന്ന് സ്ഥിരീകരിക്കാനും ആപ്പ് ഡൗൺലോഡ് ചെയ്യാനുമുള്ള ക്ഷണസന്ദേശം (SMS) അയച്ചു!',
        };
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] processSiblingLinkByPhone error: $e');
      return {
        'success': false,
        'hasApp': false,
        'message': 'ലിങ്കിംഗ് അഭ്യർത്ഥന അയക്കുന്നതിൽ പിശക് സംഭവിച്ചു: $e',
      };
    }
  }

  /// 🔍 ഫോൺ നമ്പർ ഉപയോഗിച്ച് ഉപയോക്താവിന്റെ അക്കൗണ്ട് കണ്ടെത്തുന്നു
  Future<Map<String, dynamic>?> checkUserAccountByPhone(String rawPhone) async {
    final clean = _cleanPhone(rawPhone);
    if (clean.length < 10 || isDummyPhone(clean)) return null;

    try {
      final snap = await _firestore
          .collection('users')
          .where('phone', isEqualTo: clean)
          .limit(1)
          .get();

      if (snap.docs.isNotEmpty) {
        final d = Map<String, dynamic>.from(snap.docs.first.data());
        d['uid'] = snap.docs.first.id;
        return d;
      }

      final altSnap = await _firestore
          .collection('users')
          .where('mobile', isEqualTo: clean)
          .limit(1)
          .get();

      if (altSnap.docs.isNotEmpty) {
        final d = Map<String, dynamic>.from(altSnap.docs.first.data());
        d['uid'] = altSnap.docs.first.id;
        return d;
      }

      final waSnap = await _firestore
          .collection('users')
          .where('whatsapp', isEqualTo: clean)
          .limit(1)
          .get();

      if (waSnap.docs.isNotEmpty) {
        final d = Map<String, dynamic>.from(waSnap.docs.first.data());
        d['uid'] = waSnap.docs.first.id;
        return d;
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] checkUserAccountByPhone error: $e');
    }
    return null;
  }

  /// ✉️ SMS / വാട്സാപ്പ് ക്ഷണസന്ദേശം അയക്കുന്നു
  static Future<void> sendSmsInvite(String cleanPhone, String message) async {
    try {
      final smsUri = Uri.parse('sms:$cleanPhone?body=${Uri.encodeComponent(message)}');
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri, mode: LaunchMode.externalApplication);
      } else {
        final waUri = Uri.parse('https://wa.me/91$cleanPhone?text=${Uri.encodeComponent(message)}');
        if (await canLaunchUrl(waUri)) {
          await launchUrl(waUri, mode: LaunchMode.externalApplication);
        }
      }
    } catch (e) {
      debugPrint('[FamilyLinkService] sendSmsInvite error: $e');
    }
  }
}
