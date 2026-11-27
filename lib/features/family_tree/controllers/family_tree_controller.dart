import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../models/person_model.dart';
import '../../clan_feed/tharavadu_list.dart';

/// 🌿 കുടുംബവൃക്ഷ കൺട്രോളർ & ഡാറ്റാ സർവീസ് (Family Tree Controller & Helpers)
class FamilyTreeController {
  // 🌿 സ്ഥിരസ്ഥിതി വിവരങ്ങൾ (Neutral placeholders when data is not yet entered)
  static const Map<String, dynamic> defaultMockSelf = {
    'name': 'ഞാൻ',
    'role': 'ഞാൻ',
    'tharavadu': '',
    'gender': 'male',
    'image_url': null,
    'phone': '',
    'age': null,
  };

  static const Map<String, dynamic> defaultMockMother = {
    'name': 'അമ്മ',
    'role': 'അമ്മ',
    'tharavadu': '',
    'gender': 'female',
    'image_url': null,
    'is_deceased': false,
    'isDeceased': false,
    'mother_type': 'biological',
    'calling_title': 'സ്വന്തം അമ്മ (പെറ്റമ്മ)',
    'birth_year': null,
    'approx_birth_year': null,
    'relative_rank': null,
    'kinship_title': null,
  };

  static const Map<String, dynamic> defaultMockStepMother = {
    'name': 'ഇളയമ്മ',
    'role': 'ഇളയമ്മ',
    'tharavadu': '',
    'gender': 'female',
    'image_url': null,
    'is_deceased': false,
    'isDeceased': false,
    'mother_type': 'step',
    'calling_title': 'ഇളയമ്മ / രണ്ടാം ഭാര്യ',
  };

  static const Map<String, dynamic> defaultMockFather = {
    'name': 'അച്ഛൻ',
    'role': 'അച്ഛൻ',
    'tharavadu': '',
    'gender': 'male',
    'image_url': null,
    'is_deceased': false,
    'isDeceased': false,
    'birth_year': null,
    'approx_birth_year': null,
    'relative_rank': null,
    'kinship_title': null,
  };

  static const Map<String, dynamic> defaultMockSpouse = {
    'name': 'പങ്കാളി',
    'role': 'പങ്കാളി',
    'tharavadu': '',
    'gender': 'female',
    'image_url': null,
    'age': null,
    'is_placeholder': true,
  };

  static const Map<String, dynamic> defaultMockWifeFather = {
    'name': 'അച്ഛൻ',
    'role': 'അച്ഛൻ',
    'tharavadu': '',
    'gender': 'male',
    'image_url': null,
  };

  static const Map<String, dynamic> defaultMockWifeMother = {
    'name': 'അമ്മ',
    'role': 'അമ്മ',
    'tharavadu': '',
    'gender': 'female',
    'image_url': null,
    'is_deceased': false,
    'mother_type': 'biological',
  };

  static const List<Map<String, dynamic>> defaultMockWifeSiblings = [];
  static const List<Map<String, dynamic>> defaultMockSiblings = [];
  static const List<Map<String, dynamic>> defaultMockChildren = [];

  /// ആദ്യത്തെ സാധുവായ സ്ട്രിംഗ് കണ്ടെത്തുന്നു
  static String findFirstValidString(List<dynamic> items, {String fallback = ''}) {
    for (final item in items) {
      if (item != null) {
        final str = item.toString().trim();
        if (str.isNotEmpty && str != 'null' && str != 'undefined') {
          return str;
        }
      }
    }
    return fallback;
  }

  /// ഓപ്ഷണൽ ലിങ്ക് ചെയ്ത പ്രൊഫൈൽ സ്ട്രീം
  static Stream<DocumentSnapshot?> docStream(String collection, String? docId) {
    if (docId == null || docId.trim().isEmpty || Firebase.apps.isEmpty) {
      return Stream.value(null);
    }
    return FirebaseFirestore.instance
        .collection(collection)
        .doc(docId.trim())
        .snapshots()
        .handleError((err) {
          debugPrint('[docStream] Error streaming $collection/$docId: $err');
          return null;
        });
  }

  /// 📡 ഉപയോക്തൃ/കുടുംബ പ്രൊഫൈൽ സ്ട്രീം (users + ft_members merged stream)
  static Stream<Map<String, dynamic>> memberProfileStream(String? docId) {
    if (docId == null || docId.trim().isEmpty || Firebase.apps.isEmpty) {
      return Stream.value(<String, dynamic>{});
    }
    final cleanId = docId.trim();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(cleanId)
        .snapshots()
        .asyncMap((uSnap) async {
      final uMap = (uSnap.exists && uSnap.data() != null)
          ? Map<String, dynamic>.from(uSnap.data()!)
          : <String, dynamic>{};
      try {
        final ftSnap = await FirebaseFirestore.instance
            .collection('ft_members')
            .doc(cleanId)
            .get();
        final ftMap = (ftSnap.exists && ftSnap.data() != null)
            ? Map<String, dynamic>.from(ftSnap.data()!)
            : <String, dynamic>{};
        return {...ftMap, ...uMap};
      } catch (_) {
        return uMap;
      }
    }).handleError((err) {
      debugPrint('[memberProfileStream] Error streaming $cleanId: $err');
      return <String, dynamic>{};
    });
  }

  /// തീയതി പാഴ്സ് ചെയ്യൽ
  static DateTime? tryParseDate(dynamic val) {
    if (val == null) return null;
    if (val is DateTime) return val;
    if (val is Timestamp) return val.toDate();
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

  /// ഭർത്താവിന്റെ ചേച്ചി / അനിയത്തി ബന്ധുത്വ നിർണ്ണയം (Kinship Resolver)
  /// If husband's sister is older than the wife -> "അമ്മായി"
  /// If husband's sister is younger or equal -> "നാത്തൂൻ"
  static String getHusbandSisterKinshipTitle({
    DateTime? wifeDob,
    DateTime? sisterDob,
    int? wifeAge,
    int? sisterAge,
    bool isElder = false,
  }) {
    if (isElder) return 'അമ്മായി';
    if (sisterDob != null && wifeDob != null) {
      return sisterDob.isBefore(wifeDob) ? 'അമ്മായി' : 'നാത്തൂൻ';
    }
    if (sisterAge != null && wifeAge != null) {
      return sisterAge > wifeAge ? 'അമ്മായി' : 'നാത്തൂൻ';
    }
    return 'നാത്തൂൻ';
  }

  /// 🌿 സന്ദർശകന്റെ കാഴ്ചപ്പാടിൽ കുടുംബാംഗത്തിനുള്ള പരമ്പരാഗത വിളിപ്പേര് (Customary Relational Address Term for Visitor)
  /// സ്കാൻ ചെയ്ത പ്രൊഫൈലിന്റെ മാതാപിതാക്കളെയും കുടുംബാംഗങ്ങളെയും സന്ദർശകൻ എങ്ങനെ വിളിക്കണമെന്ന് നിശ്ചയിക്കുന്നു
  static String resolveVisitorCallingTerm({
    required PersonModel visitor,
    required String targetRole, // 'father', 'mother', 'step_mother', 'self', 'sibling', 'child', 'spouse'
    required String targetGender, // 'male' or 'female'
    required String targetTharavadu,
    String? targetFatherTharavadu,
    int? targetAge,
    int? visitorAge,
    String? targetName,
  }) {
    final vGen = visitor.gender.toLowerCase();
    final isVisitorFemale = vGen == 'female' || vGen == 'f' || vGen.contains('സ്ത്രീ') || vGen.contains('പെൺ');
    final isTargetFemale = targetGender.toLowerCase() == 'female' ||
        targetGender.toLowerCase() == 'f' ||
        targetGender.contains('സ്ത്രീ') ||
        targetGender.contains('പെൺ');

    final String vMat = (visitor.motherTharavadu.isNotEmpty ? visitor.motherTharavadu : visitor.tharavadu).trim().toLowerCase();
    final String vPat = (visitor.fatherTharavadu ?? '').trim().toLowerCase();
    final String tTh = targetTharavadu.trim().toLowerCase();
    final String tPat = (targetFatherTharavadu ?? '').trim().toLowerCase();

    // മോയിറ്റി (Moiety) നിർണ്ണയം: പന്തി x ബന്ധു
    String vMoiety = visitor.displayMoiety.trim();
    if (vMoiety.isEmpty && vMat.isNotEmpty) {
      final c = TharavaduService.getClanByName(vMat);
      if (c != null) vMoiety = c.isPanthi ? 'പന്തി' : 'ബന്ധു';
    }
    String tMoiety = '';
    if (tTh.isNotEmpty) {
      final c = TharavaduService.getClanByName(tTh);
      if (c != null) tMoiety = c.isPanthi ? 'പന്തി' : 'ബന്ധു';
    }

    final bool isPanthiVisitor = vMoiety.contains('പന്തി');
    final bool isBandhuVisitor = vMoiety.contains('ബന്ധു');
    final bool isPanthiTarget = tMoiety.contains('പന്തി');
    final bool isBandhuTarget = tMoiety.contains('ബന്ധു');
    final bool isOppositeMoiety = (isPanthiVisitor && isBandhuTarget) || (isBandhuVisitor && isPanthiTarget);

    final bool isSameMaternalClan = !isOppositeMoiety && vMat.isNotEmpty && tTh.isNotEmpty && vMat == tTh;
    final bool isFatherClan = vPat.isNotEmpty && tTh.isNotEmpty && vPat == tTh;

    final int vAge = visitorAge ?? visitor.effectiveAge ?? 25;
    final bool isTargetOlder = targetAge != null
        ? targetAge > vAge
        : (targetRole == 'father' ||
            targetRole == 'mother' ||
            targetRole == 'wife_father' ||
            targetRole == 'wife_mother' ||
            targetRole == 'step_mother');

    // A. അമ്മ / ഇളയമ്മ (Mother Node)
    if (targetRole == 'mother' || targetRole == 'wife_mother' || targetRole == 'step_mother') {
      if (isSameMaternalClan) {
        return isTargetOlder ? 'വല്യമ്മ' : 'കുഞ്ഞമ്മ';
      } else {
        // കുറിച്ച്യർ മാതൃദായ പാരമ്പര്യത്തിൽ എതിർ വംശത്തിലെ/അച്ഛന്റെ വംശത്തിലെ/ബാന്ധവ തറവാട്ടിലെ അമ്മയെയും അമ്മായിമാരെയും 'അമ്മായി' എന്ന് വിളിക്കുന്നു
        return 'അമ്മായി';
      }
    }

    // B. അച്ഛൻ (Father Node)
    if (targetRole == 'father' || targetRole == 'wife_father') {
      if (isSameMaternalClan) {
        return 'മാമൻ';
      } else if (isFatherClan) {
        return isTargetOlder ? 'മൂത്തച്ഛൻ' : 'പാപ്പൻ';
      } else {
        return 'മാമൻ';
      }
    }

    // C. സ്കാൻ ചെയ്ത വ്യക്തി (Self Node) / സഹോദരങ്ങൾ (Siblings)
    if (targetRole == 'self' || targetRole == 'sibling') {
      if (isSameMaternalClan) {
        if (isTargetFemale) {
          return isTargetOlder ? 'ചേച്ചി' : 'അനിയത്തി';
        } else {
          return isTargetOlder ? 'ചേട്ടൻ' : 'അനിയൻ';
        }
      } else {
        // ബാന്ധവ തറവാട് (Cross-cousin / eligible / other clan)
        if (!isVisitorFemale) {
          // ആൺകുട്ടി നോക്കുമ്പോൾ
          if (isTargetFemale) {
            return isTargetOlder ? 'ഏടത്തി' : 'മുറപ്പെണ്ണ്';
          } else {
            return 'അളിയൻ';
          }
        } else {
          // പെൺകുട്ടി നോക്കുമ്പോൾ
          if (isTargetFemale) {
            return 'നാത്തൂൻ';
          } else {
            return isTargetOlder ? 'ചേട്ടൻ' : 'മുറിച്ചെറുക്കൻ';
          }
        }
      }
    }

    // D. മക്കൾ (Child Node)
    if (targetRole == 'child') {
      if (isSameMaternalClan) {
        return isTargetFemale ? 'മരുമകൾ' : 'മരുമകൻ';
      } else {
        return isTargetFemale ? 'മകൾ' : 'മകൻ';
      }
    }

    // E. പങ്കാളി (Spouse Node)
    if (targetRole == 'spouse') {
      if (!isVisitorFemale) {
        return isTargetFemale ? 'ഏടത്തി' : 'അളിയൻ';
      } else {
        return isTargetFemale ? 'നാത്തൂൻ' : 'ഏട്ടൻ';
      }
    }

    return isTargetFemale ? 'അമ്മായി' : 'മാമൻ';
  }

  /// ലൈവ് കാഴ്ചപ്പാട് നിർണ്ണയം (Perspective-Aware Resolver)
  static bool determineIsWifePerspective(
    Map<String, dynamic> treeData,
    Map<String, dynamic> userDoc, {
    String viewPerspective = 'auto',
    String? currentUserRole,
    bool isMotherAccount = false,
    String effectiveUserId = '',
  }) {
    if (viewPerspective == 'wife') return true;
    if (viewPerspective == 'husband') return false;

    if (isMotherAccount) return true;
    final widgetRole = currentUserRole?.toLowerCase().trim() ?? '';
    if (widgetRole == 'wife' || widgetRole == 'bride' || widgetRole == 'mother') return true;
    if (widgetRole == 'husband' || widgetRole == 'groom' || widgetRole == 'father') return false;

    if (effectiveUserId.isNotEmpty) {
      final spouseUid = findFirstValidString([
        treeData['spouse'] is Map ? treeData['spouse']['uid'] : null,
        treeData['spouse_uid'],
        treeData['wife_uid'],
        userDoc['spouse_uid'],
        userDoc['wife_uid'],
        userDoc['linked_spouse_uid'],
      ]);
      final husbandUid = findFirstValidString([
        treeData['self'] is Map ? treeData['self']['uid'] : null,
        treeData['husband_uid'],
        userDoc['husband_uid'],
        userDoc['linked_husband_uid'],
      ]);

      if (spouseUid.isNotEmpty && effectiveUserId == spouseUid) return true;
      if (husbandUid.isNotEmpty && effectiveUserId == husbandUid) return false;
    }

    final gender = (userDoc['gender'] ?? userDoc['sex'])?.toString().toLowerCase().trim();
    if (gender == 'female' || gender == 'f' || gender == 'സ്ത്രീ') return true;
    if (gender == 'male' || gender == 'm' || gender == 'പുരുഷൻ') return false;

    final role = userDoc['role']?.toString().toLowerCase().trim();
    if (role == 'bride' || role == 'wife' || role == 'mother') return true;
    if (role == 'groom' || role == 'husband' || role == 'father') return false;

    return false;
  }

  /// users/{uid}/family_tree/tree_data ഓൺ-ദി-ഫ്ലൈ ഇനിഷ്യലൈസേഷൻ
  static Future<void> ensureTreeDataInitialized(
    String uid,
    Map<String, dynamic> userDoc,
    Set<String> initializedUids,
  ) async {
    if (uid.isEmpty || initializedUids.contains(uid)) return;
    initializedUids.add(uid);

    try {
      if (Firebase.apps.isEmpty) return;
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('family_tree')
          .doc('tree_data');

      final snap = await docRef.get();
      if (!snap.exists || snap.data() == null || snap.data()!.isEmpty) {
        final authUser =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

        final selfName = findFirstValidString([
          userDoc['fullName'],
          userDoc['full_name'],
          userDoc['name'],
          userDoc['displayName'],
          userDoc['display_name'],
          userDoc['candidateName'],
          userDoc['candidate_name'],
          userDoc['nickname'],
          authUser?.displayName,
        ], fallback: defaultMockSelf['name']!);

        final selfTharavadu = findFirstValidString([
          userDoc['tharavadu'],
          userDoc['mother_tharavadu_name'],
          userDoc['mother_tharavadu'],
          userDoc['panthi_tharavadu'],
          userDoc['maternal_clan_name'],
          userDoc['clan_name'],
          userDoc['clan'],
        ], fallback: defaultMockSelf['tharavadu']!);

        final selfPhoto = findFirstValidString([
          userDoc['photo_url'],
          userDoc['photoUrl'],
          userDoc['profile_photo'],
          authUser?.photoURL,
        ]);

        final fatherName = findFirstValidString([
          userDoc['father_name'],
          userDoc['fatherName'],
          userDoc['father_full_name'],
          userDoc['father'] is Map ? (userDoc['father']['name'] ?? userDoc['father']['full_name']) : null,
          userDoc['father'] is String ? userDoc['father'] : null,
        ], fallback: defaultMockFather['name']!);

        final fatherTharavadu = findFirstValidString([
          userDoc['father_tharavadu_name'],
          userDoc['father_tharavadu'],
          userDoc['bandhu_tharavadu'],
          userDoc['paternal_clan_name'],
          userDoc['father_clan'],
          userDoc['father'] is Map ? (userDoc['father']['tharavadu'] ?? userDoc['father']['tharavadu_name']) : null,
        ], fallback: defaultMockFather['tharavadu']!);

        final motherName = findFirstValidString([
          userDoc['mother_name'],
          userDoc['motherName'],
          userDoc['mother_full_name'],
          userDoc['mother'] is Map ? (userDoc['mother']['name'] ?? userDoc['mother']['full_name']) : null,
          userDoc['mother'] is String ? userDoc['mother'] : null,
        ], fallback: defaultMockMother['name']!);

        final motherTharavadu = findFirstValidString([
          userDoc['mother_tharavadu_name'],
          userDoc['mother_tharavadu'],
          userDoc['panthi_tharavadu'],
          userDoc['maternal_clan_name'],
          userDoc['mother_clan'],
          userDoc['mother'] is Map ? (userDoc['mother']['tharavadu'] ?? userDoc['mother']['tharavadu_name']) : null,
        ], fallback: defaultMockMother['tharavadu']!);

        final spouseName = findFirstValidString([
          userDoc['spouse_name'],
          userDoc['wife_name'],
          userDoc['husband_name'],
          userDoc['spouse'] is Map ? userDoc['spouse']['name'] : null,
        ], fallback: defaultMockSpouse['name']!);

        final spouseTharavadu = findFirstValidString([
          userDoc['spouse_tharavadu_name'],
          userDoc['spouse_tharavadu'],
          userDoc['wife_tharavadu_name'],
          userDoc['husband_tharavadu_name'],
          userDoc['wife_tharavadu'],
          userDoc['husband_tharavadu'],
          userDoc['spouse'] is Map ? userDoc['spouse']['tharavadu'] : null,
        ], fallback: defaultMockSpouse['tharavadu']!);

        final initialData = <String, dynamic>{
          'self': {
            'name': selfName,
            'fullName': selfName,
            'full_name': selfName,
            'role': 'ഞാൻ',
            'tharavadu': selfTharavadu,
            'gender': userDoc['gender'] ?? 'male',
            'image_url': selfPhoto.isNotEmpty ? selfPhoto : null,
            'phone': userDoc['phone'] ?? userDoc['mobile_number'] ?? authUser?.phoneNumber ?? defaultMockSelf['phone'],
            'dob': userDoc['dob'] ?? userDoc['birth_date'],
            'age': userDoc['age'] ?? defaultMockSelf['age'],
          },
          'father': {
            'name': fatherName,
            'role': 'അച്ഛൻ',
            'tharavadu': fatherTharavadu,
            'gender': 'male',
          },
          'mother': {
            'name': motherName,
            'role': 'അമ്മ',
            'tharavadu': motherTharavadu,
            'gender': 'female',
          },
          'spouse': {
            'name': spouseName,
            'role': 'പങ്കാളി',
            'tharavadu': spouseTharavadu,
            'gender': userDoc['gender'] == 'female' ? 'male' : 'female',
            'age': userDoc['spouse_age'] ?? defaultMockSpouse['age'],
          },
          'siblings': userDoc['siblings'] is List ? userDoc['siblings'] : defaultMockSiblings,
          'children': userDoc['children'] is List ? userDoc['children'] : defaultMockChildren,
          'is_initialized': true,
          'initialized_at': FieldValue.serverTimestamp(),
        };

        await docRef.set(initialData, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Error initializing tree_data on-the-fly: $e');
    }
  }

  /// Self Data Resolver
  static Map<String, dynamic> resolveSelfData(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    bool isWifePerspective = false,
    Map<String, dynamic>? localOverride,
  }) {
    if (isWifePerspective) {
      final spouseTree = (tree['spouse'] as Map<String, dynamic>?) ?? {};
      final wifeTree = (tree['wife'] as Map<String, dynamic>?) ?? {};
      final authUser =
          Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
      final isUserDocFemale = user['gender'] == 'female' || user['role'] == 'bride' || user['role'] == 'wife';

      final resolvedName = findFirstValidString([
        if (isUserDocFemale) ...[
          user['fullName'],
          user['full_name'],
          user['name'],
          user['displayName'],
          user['display_name'],
          user['candidateName'],
          user['candidate_name'],
          user['nickname'],
          authUser?.displayName,
        ],
        if (spouseTree['name'] != null &&
            spouseTree['name'] != 'ഞാൻ' &&
            spouseTree['name'] != 'പങ്കാളി' &&
            spouseTree['name'] != 'ഭാര്യ' &&
            spouseTree['name'] != 'N/A' &&
            spouseTree['name'] != 'പേരില്ല')
          spouseTree['name'],
        if (wifeTree['name'] != null &&
            wifeTree['name'] != 'ഞാൻ' &&
            wifeTree['name'] != 'പങ്കാളി' &&
            wifeTree['name'] != 'ഭാര്യ' &&
            wifeTree['name'] != 'N/A' &&
            wifeTree['name'] != 'പേരില്ല')
          wifeTree['name'],
        user['wife_name'],
        user['wife_full_name'],
        user['wifeFullName'],
        user['spouse_name'],
        user['spouse_full_name'],
        user['spouseFullName'],
        user['fullName'],
        user['full_name'],
        user['name'],
        user['displayName'],
        user['display_name'],
        authUser?.displayName,
      ], fallback: defaultMockSpouse['name']!);

      final resolvedTharavadu = findFirstValidString([
        if (isUserDocFemale) ...[
          user['tharavadu'],
          user['mother_tharavadu_name'],
          user['mother_tharavadu'],
          user['panthi_tharavadu'],
          user['maternal_clan_name'],
          user['clan_name'],
          user['clan'],
        ],
        spouseTree['tharavadu'],
        wifeTree['tharavadu'],
        user['wife_tharavadu_name'],
        user['wife_tharavadu'],
        user['spouse_tharavadu_name'],
        user['spouse_tharavadu'],
      ], fallback: defaultMockSpouse['tharavadu']!);

      final resolvedPhoto = findFirstValidString([
        if (isUserDocFemale) ...[
          user['photo_url'],
          user['photoUrl'],
          user['profile_photo'],
          authUser?.photoURL,
        ],
        spouseTree['image_url'],
        wifeTree['image_url'],
        user['spouse_photo_url'],
        user['wife_photo_url'],
      ]);

      final resolvedPhone = findFirstValidString([
        if (isUserDocFemale) ...[
          user['phone'],
          user['mobile_number'],
          authUser?.phoneNumber,
        ],
        spouseTree['phone'],
        user['spouse_phone'],
      ], fallback: '9847654321');

      final data = {
        'name': resolvedName,
        'fullName': resolvedName,
        'full_name': resolvedName,
        'role': 'ഞാൻ',
        'tharavadu': resolvedTharavadu,
        'gender': 'female',
        'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
        'phone': resolvedPhone,
        'dob': spouseTree['dob'] ?? (isUserDocFemale ? (user['dob'] ?? user['birth_date']) : null),
        'age': spouseTree['age'] ?? (isUserDocFemale ? user['age'] : null) ?? defaultMockSpouse['age'],
        'father_name': user['father_name'] ?? user['fatherName'],
        'fatherName': user['fatherName'] ?? user['father_name'],
        'father_full_name': user['father_full_name'] ?? user['fatherName'] ?? user['father_name'],
        'mother_name': user['mother_name'] ?? user['motherName'],
        'motherName': user['motherName'] ?? user['mother_name'],
        'mother_full_name': user['mother_full_name'] ?? user['motherName'] ?? user['mother_name'],
        'father_id': user['father_id'] ?? user['fatherId'] ?? user['father_uid'],
        'fatherId': user['fatherId'] ?? user['father_id'] ?? user['father_uid'],
        'mother_id': user['mother_id'] ?? user['motherId'] ?? user['mother_uid'],
        'motherId': user['motherId'] ?? user['mother_id'] ?? user['mother_uid'],
        'father': user['father'],
        'mother': user['mother'],
        'spouse_name': user['husband_name'] ?? user['spouse_name'] ?? user['spouseName'],
        'spouse_uid': user['husband_uid'] ?? user['spouse_uid'] ?? user['linked_spouse_uid'],
        'isCurrentUser': true,
        'isSelf': true,
        'is_deceased': false,
        'isDeceased': false,
      };

      if (localOverride != null) {
        return {
          ...data,
          ...localOverride,
          'role': 'ഞാൻ',
          'isCurrentUser': true,
          'isSelf': true,
          'is_deceased': false,
          'isDeceased': false,
        };
      }
      return data;
    }

    final selfTree = (tree['self'] as Map<String, dynamic>?) ?? {};
    final authUser =
        Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

    final resolvedName = findFirstValidString([
      if (selfTree['name'] != null &&
          selfTree['name'] != 'ഞാൻ' &&
          selfTree['name'] != 'Self' &&
          selfTree['name'] != 'N/A' &&
          selfTree['name'] != 'പേരില്ല' &&
          selfTree['name'] != 'null')
        selfTree['name'],
      if (selfTree['fullName'] != null &&
          selfTree['fullName'] != 'ഞാൻ' &&
          selfTree['fullName'] != 'Self' &&
          selfTree['fullName'] != 'N/A' &&
          selfTree['fullName'] != 'null')
        selfTree['fullName'],
      if (selfTree['full_name'] != null &&
          selfTree['full_name'] != 'ഞാൻ' &&
          selfTree['full_name'] != 'Self' &&
          selfTree['full_name'] != 'N/A' &&
          selfTree['full_name'] != 'null')
        selfTree['full_name'],
      user['fullName'],
      user['full_name'],
      user['name'],
      user['displayName'],
      user['display_name'],
      user['candidateName'],
      user['candidate_name'],
      user['userName'],
      user['user_name'],
      user['memberName'],
      user['member_name'],
      user['nickname'],
      authUser?.displayName,
    ], fallback: defaultMockSelf['name']!);

    final resolvedTharavadu = findFirstValidString([
      selfTree['tharavadu'],
      user['tharavadu'],
      user['mother_tharavadu_name'],
      user['mother_tharavadu'],
      user['panthi_tharavadu'],
      user['maternal_clan_name'],
      user['clan_name'],
      user['clan'],
    ], fallback: defaultMockSelf['tharavadu']!);

    final resolvedPhoto = findFirstValidString([
      selfTree['image_url'],
      user['photo_url'],
      user['photoUrl'],
      user['profile_photo'],
      authUser?.photoURL,
    ]);

    final data = {
      'name': resolvedName,
      'fullName': resolvedName,
      'full_name': resolvedName,
      'role': 'ഞാൻ',
      'tharavadu': resolvedTharavadu,
      'gender': selfTree['gender'] ?? user['gender'] ?? defaultMockSelf['gender'],
      'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
      'phone': selfTree['phone'] ?? user['phone'] ?? authUser?.phoneNumber ?? defaultMockSelf['phone'],
      'dob': selfTree['dob'] ?? user['dob'] ?? user['birth_date'],
      'age': selfTree['age'] ?? user['age'] ?? defaultMockSelf['age'],
      'father_name': user['father_name'] ?? user['fatherName'],
      'fatherName': user['fatherName'] ?? user['father_name'],
      'father_full_name': user['father_full_name'] ?? user['fatherName'] ?? user['father_name'],
      'mother_name': user['mother_name'] ?? user['motherName'],
      'motherName': user['motherName'] ?? user['mother_name'],
      'mother_full_name': user['mother_full_name'] ?? user['motherName'] ?? user['mother_name'],
      'father_id': user['father_id'] ?? user['fatherId'] ?? user['father_uid'],
      'fatherId': user['fatherId'] ?? user['father_id'] ?? user['father_uid'],
      'mother_id': user['mother_id'] ?? user['motherId'] ?? user['mother_uid'],
      'motherId': user['motherId'] ?? user['mother_id'] ?? user['mother_uid'],
      'father': user['father'],
      'mother': user['mother'],
      'spouse_name': user['spouse_name'] ?? user['spouseName'] ?? user['wife_name'],
      'spouse_uid': user['spouse_uid'] ?? user['spouseUid'] ?? user['linked_spouse_uid'] ?? user['wife_uid'],
      'isCurrentUser': true,
      'isSelf': true,
      'is_deceased': false,
      'isDeceased': false,
    };

    if (localOverride != null) {
      return {
        ...data,
        ...localOverride,
        'role': 'ഞാൻ',
        'isCurrentUser': true,
        'isSelf': true,
        'is_deceased': false,
        'isDeceased': false,
      };
    }
    return data;
  }

  /// Father Data Resolver
  static Map<String, dynamic> resolveFatherData(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    Map<String, dynamic>? linkedFather,
    bool isWifePerspective = false,
    Map<String, dynamic>? localOverride,
  }) {
    if (isWifePerspective) {
      if (localOverride != null) {
        return localOverride;
      }
      final wifeFatherTree = (tree['wife_father'] as Map<String, dynamic>?) ??
          (tree['spouse_father'] as Map<String, dynamic>?) ??
          {};
      final isUserDocFemale = user['gender'] == 'female' || user['role'] == 'bride' || user['role'] == 'wife';

      final resolvedName = findFirstValidString([
        linkedFather?['full_name'],
        linkedFather?['fullName'],
        linkedFather?['displayName'],
        linkedFather?['display_name'],
        linkedFather?['candidateName'],
        if (linkedFather?['name'] != null &&
            linkedFather!['name'] != 'ഞാൻ' &&
            linkedFather!['name'] != 'Self' &&
            linkedFather!['name'] != 'അച്ഛൻ' &&
            linkedFather!['name'] != 'Father' &&
            linkedFather!['name'] != 'N/A' &&
            linkedFather!['name'] != 'പേരില്ല')
          linkedFather!['name'],
        if (isUserDocFemale) ...[
          user['father_name'],
          user['fatherName'],
          user['father_full_name'],
          user['fatherFullName'],
          if (user['familyDetails'] is Map) ...[
            user['familyDetails']['fatherName'],
            user['familyDetails']['father_name'],
          ],
          if (user['family_details'] is Map) ...[
            user['family_details']['fatherName'],
            user['family_details']['father_name'],
          ],
          if (user['father'] is Map) ...[
            user['father']['name'],
            user['father']['full_name'],
            user['father']['fullName'],
            user['father']['father_name'],
            user['father']['fatherName'],
          ],
          if (user['father'] is String && user['father'] != 'അച്ഛൻ' && user['father'] != 'N/A') user['father'] as String,
        ],
        user['wife_father_name'],
        user['spouse_father_name'],
        if (wifeFatherTree['name'] != null && wifeFatherTree['name'] != 'അച്ഛൻ' && wifeFatherTree['name'] != 'N/A') wifeFatherTree['name'],
        if (wifeFatherTree['full_name'] != null && wifeFatherTree['full_name'] != 'അച്ഛൻ' && wifeFatherTree['full_name'] != 'N/A') wifeFatherTree['full_name'],
        if (wifeFatherTree['fullName'] != null && wifeFatherTree['fullName'] != 'അച്ഛൻ' && wifeFatherTree['fullName'] != 'N/A') wifeFatherTree['fullName'],
      ], fallback: defaultMockWifeFather['name']!);

      final resolvedTharavadu = findFirstValidString([
        linkedFather?['tharavadu'],
        linkedFather?['father_tharavadu_name'],
        if (isUserDocFemale) ...[
          user['father_tharavadu_name'],
          user['father_tharavadu'],
          user['bandhu_tharavadu'],
          user['paternal_clan_name'],
          user['father_clan'],
          if (user['father'] is Map) user['father']['tharavadu'],
        ],
        wifeFatherTree['tharavadu'],
        user['wife_father_tharavadu'],
        user['spouse_father_tharavadu'],
      ], fallback: defaultMockWifeFather['tharavadu']!);

      final resolvedPhoto = findFirstValidString([
        linkedFather?['photo_url'],
        if (isUserDocFemale) user['father_photo_url'],
        wifeFatherTree['image_url'],
      ]);

      final bool isWifeFatherDeceased = wifeFatherTree['is_deceased'] == true ||
          wifeFatherTree['isDeceased'] == true ||
          (isUserDocFemale &&
              (user['father_is_deceased'] == true ||
                  user['is_father_deceased'] == true)) ||
          defaultMockWifeFather['is_deceased'] == true;

      final resolvedBirthYear = findFirstValidString([
        linkedFather?['birth_year'],
        wifeFatherTree['birth_year'],
        wifeFatherTree['approx_birth_year'],
        user['wife_father_birth_year'],
      ]);

      final resolvedRank = findFirstValidString([
        wifeFatherTree['relative_rank'],
        wifeFatherTree['older_younger'],
      ]);

      final resolvedKinship = findFirstValidString([
        wifeFatherTree['kinship_title'],
      ]);

      String? safeKinship = resolvedKinship.isNotEmpty ? resolvedKinship : null;
      if (safeKinship != null) {
        final k = safeKinship.toLowerCase();
        if (k.contains('വല്യച്ഛൻ') || k.contains('വലിയച്ഛൻ') || k.contains('മൂത്തച്ഛൻ') || k.contains('valyachan')) {
          safeKinship = null;
        }
      }

      return {
        'name': resolvedName,
        'fullName': resolvedName,
        'full_name': resolvedName,
        'father_name': resolvedName,
        'fatherName': resolvedName,
        'father_id': linkedFather?['uid'] ?? linkedFather?['id'] ?? (isUserDocFemale ? (user['father_id'] ?? user['fatherId']) : null),
        'fatherId': linkedFather?['uid'] ?? linkedFather?['id'] ?? (isUserDocFemale ? (user['father_id'] ?? user['fatherId']) : null),
        'role': 'അച്ഛൻ',
        'tharavadu': resolvedTharavadu,
        'gender': 'male',
        'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
        'isCurrentUser': false,
        'is_deceased': isWifeFatherDeceased,
        'isDeceased': isWifeFatherDeceased,
        'birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
        'approx_birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
        'relative_rank': resolvedRank.isNotEmpty ? resolvedRank : null,
        'kinship_title': safeKinship,
      };
    }

    if (localOverride != null) {
      final sanitized = Map<String, dynamic>.from(localOverride);
      sanitized['role'] = 'അച്ഛൻ';
      final fatherSubMap = (user['father'] is Map) ? (user['father'] as Map<String, dynamic>) : <String, dynamic>{};
      final fallbackName = findFirstValidString([
        user['father_name'],
        user['fatherName'],
        user['father_full_name'],
        user['fatherFullName'],
        fatherSubMap['name'],
        fatherSubMap['full_name'],
        linkedFather?['full_name'],
        linkedFather?['fullName'],
      ]);
      if ((sanitized['name'] == null || sanitized['name'] == 'അച്ഛൻ' || sanitized['name'] == 'N/A' || sanitized['name'] == 'പേരില്ല') && fallbackName.isNotEmpty) {
        sanitized['name'] = fallbackName;
        sanitized['fullName'] = fallbackName;
        sanitized['full_name'] = fallbackName;
        sanitized['father_name'] = fallbackName;
      }
      final fallbackTharavadu = findFirstValidString([
        user['father_tharavadu_name'],
        user['father_tharavadu'],
        user['fatherTharavadu'],
        user['bandhu_tharavadu'],
        user['father_clan'],
        linkedFather?['tharavadu'],
      ]);
      if ((sanitized['tharavadu'] == null || sanitized['tharavadu'].toString().trim().isEmpty) && fallbackTharavadu.isNotEmpty) {
        sanitized['tharavadu'] = fallbackTharavadu;
      }
      final k = sanitized['kinship_title']?.toString().toLowerCase();
      if (k != null && (k.contains('വല്യച്ഛൻ') || k.contains('വലിയച്ഛൻ') || k.contains('മൂത്തച്ഛൻ') || k.contains('valyachan'))) {
        sanitized['kinship_title'] = null;
      }
      return sanitized;
    }

    final fatherTree = (tree['father'] as Map<String, dynamic>?) ?? {};
    final fatherSubMap = (user['father'] as Map<String, dynamic>?) ?? {};

    final resolvedName = findFirstValidString([
      linkedFather?['full_name'],
      linkedFather?['fullName'],
      linkedFather?['displayName'],
      linkedFather?['display_name'],
      linkedFather?['candidateName'],
      if (linkedFather?['name'] != null &&
          linkedFather!['name'] != 'ഞാൻ' &&
          linkedFather!['name'] != 'Self' &&
          linkedFather!['name'] != 'അച്ഛൻ' &&
          linkedFather!['name'] != 'Father' &&
          linkedFather!['name'] != 'N/A' &&
          linkedFather!['name'] != 'പേരില്ല')
        linkedFather!['name'],
      user['father_name'],
      user['fatherName'],
      user['father_full_name'],
      user['fatherFullName'],
      if (user['familyDetails'] is Map) ...[
        user['familyDetails']['fatherName'],
        user['familyDetails']['father_name'],
      ],
      if (user['family_details'] is Map) ...[
        user['family_details']['fatherName'],
        user['family_details']['father_name'],
      ],
      fatherSubMap['name'],
      fatherSubMap['full_name'],
      fatherSubMap['fullName'],
      if (user['father'] is String && user['father'] != 'അച്ഛൻ' && user['father'] != 'N/A') user['father'] as String,
      if (user['father'] is Map) ...[
        user['father']['name'],
        user['father']['full_name'],
        user['father']['fullName'],
        user['father']['father_name'],
        user['father']['fatherName'],
      ],
      if (fatherTree['name'] != null && fatherTree['name'] != 'അച്ഛൻ' && fatherTree['name'] != 'N/A') fatherTree['name'],
      if (fatherTree['full_name'] != null && fatherTree['full_name'] != 'അച്ഛൻ' && fatherTree['full_name'] != 'N/A') fatherTree['full_name'],
      if (fatherTree['fullName'] != null && fatherTree['fullName'] != 'അച്ഛൻ' && fatherTree['fullName'] != 'N/A') fatherTree['fullName'],
    ], fallback: defaultMockFather['name']!);

    final resolvedTharavadu = findFirstValidString([
      linkedFather?['tharavadu'],
      linkedFather?['father_tharavadu_name'],
      linkedFather?['bandhu_tharavadu'],
      linkedFather?['paternal_clan_name'],
      fatherTree['tharavadu'],
      user['father_tharavadu_name'],
      user['father_tharavadu'],
      user['bandhu_tharavadu'],
      user['paternal_clan_name'],
      user['father_clan'],
      fatherSubMap['tharavadu'],
    ], fallback: defaultMockFather['tharavadu']!);

    final resolvedPhoto = findFirstValidString([
      linkedFather?['photo_url'],
      linkedFather?['photoUrl'],
      fatherTree['image_url'],
      user['father_photo_url'],
      fatherSubMap['photo_url'],
    ]);

    final bool isFatherDeceased = fatherTree['is_deceased'] == true ||
        fatherTree['isDeceased'] == true ||
        fatherTree['deceased'] == true ||
        user['father_is_deceased'] == true ||
        user['is_father_deceased'] == true ||
        defaultMockFather['is_deceased'] == true;

    final resolvedBirthYear = findFirstValidString([
      linkedFather?['birth_year'],
      fatherTree['birth_year'],
      fatherTree['approx_birth_year'],
      user['father_birth_year'],
      fatherSubMap['birth_year'],
    ], fallback: defaultMockFather['birth_year']?.toString() ?? '');

    final resolvedRank = findFirstValidString([
      fatherTree['relative_rank'],
      fatherTree['older_younger'],
      user['father_relative_rank'],
    ], fallback: defaultMockFather['relative_rank']?.toString() ?? '');

    final resolvedKinship = findFirstValidString([
      fatherTree['kinship_title'],
      user['father_kinship_title'],
    ]);

    String? safeKinship = resolvedKinship.isNotEmpty ? resolvedKinship : null;
    if (safeKinship != null) {
      final k = safeKinship.toLowerCase();
      if (k.contains('വല്യച്ഛൻ') || k.contains('വലിയച്ഛൻ') || k.contains('മൂത്തച്ഛൻ') || k.contains('valyachan')) {
        safeKinship = null;
      }
    }

    return {
      'name': resolvedName,
      'fullName': resolvedName,
      'full_name': resolvedName,
      'father_name': resolvedName,
      'fatherName': resolvedName,
      'father_id': linkedFather?['uid'] ?? linkedFather?['id'] ?? user['father_id'] ?? user['fatherId'],
      'fatherId': linkedFather?['uid'] ?? linkedFather?['id'] ?? user['father_id'] ?? user['fatherId'],
      'role': 'അച്ഛൻ',
      'tharavadu': resolvedTharavadu,
      'gender': 'male',
      'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
      'isCurrentUser': false,
      'is_deceased': isFatherDeceased,
      'isDeceased': isFatherDeceased,
      'birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
      'approx_birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
      'relative_rank': resolvedRank.isNotEmpty ? resolvedRank : null,
      'kinship_title': safeKinship,
    };
  }

  /// Mother Data Resolver
  static Map<String, dynamic> resolveMotherData(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    Map<String, dynamic>? linkedMother,
    bool isWifePerspective = false,
    Map<String, dynamic>? localOverride,
  }) {
    if (isWifePerspective) {
      if (localOverride != null) {
        return localOverride;
      }
      final wifeMotherTree = (tree['wife_mother'] as Map<String, dynamic>?) ??
          (tree['spouse_mother'] as Map<String, dynamic>?) ??
          {};
      final isUserDocFemale = user['gender'] == 'female' || user['role'] == 'bride' || user['role'] == 'wife';

      final resolvedName = findFirstValidString([
        linkedMother?['full_name'],
        linkedMother?['fullName'],
        linkedMother?['displayName'],
        linkedMother?['display_name'],
        linkedMother?['candidateName'],
        if (linkedMother?['name'] != null &&
            linkedMother!['name'] != 'ഞാൻ' &&
            linkedMother!['name'] != 'Self' &&
            linkedMother!['name'] != 'അമ്മ' &&
            linkedMother!['name'] != 'Mother' &&
            linkedMother!['name'] != 'N/A' &&
            linkedMother!['name'] != 'പേരില്ല')
          linkedMother!['name'],
        if (isUserDocFemale) ...[
          user['mother_name'],
          user['motherName'],
          user['mother_full_name'],
          user['motherFullName'],
          if (user['familyDetails'] is Map) ...[
            user['familyDetails']['motherName'],
            user['familyDetails']['mother_name'],
          ],
          if (user['family_details'] is Map) ...[
            user['family_details']['motherName'],
            user['family_details']['mother_name'],
          ],
          if (user['mother'] is Map) ...[
            user['mother']['name'],
            user['mother']['full_name'],
            user['mother']['fullName'],
            user['mother']['mother_name'],
            user['mother']['motherName'],
          ],
          if (user['mother'] is String && user['mother'] != 'അമ്മ' && user['mother'] != 'N/A') user['mother'] as String,
        ],
        user['wife_mother_name'],
        user['spouse_mother_name'],
        if (wifeMotherTree['name'] != null && wifeMotherTree['name'] != 'അമ്മ' && wifeMotherTree['name'] != 'N/A') wifeMotherTree['name'],
        if (wifeMotherTree['full_name'] != null && wifeMotherTree['full_name'] != 'അമ്മ' && wifeMotherTree['full_name'] != 'N/A') wifeMotherTree['full_name'],
        if (wifeMotherTree['fullName'] != null && wifeMotherTree['fullName'] != 'അമ്മ' && wifeMotherTree['fullName'] != 'N/A') wifeMotherTree['fullName'],
      ], fallback: defaultMockWifeMother['name']!);

      final resolvedTharavadu = findFirstValidString([
        linkedMother?['tharavadu'],
        linkedMother?['mother_tharavadu_name'],
        if (isUserDocFemale) ...[
          user['mother_tharavadu_name'],
          user['mother_tharavadu'],
          user['panthi_tharavadu'],
          user['maternal_clan_name'],
          user['mother_clan'],
          if (user['mother'] is Map) user['mother']['tharavadu'],
        ],
        wifeMotherTree['tharavadu'],
        user['wife_mother_tharavadu'],
        user['spouse_mother_tharavadu'],
      ], fallback: defaultMockWifeMother['tharavadu']!);

      final resolvedPhoto = findFirstValidString([
        linkedMother?['photo_url'],
        if (isUserDocFemale) user['mother_photo_url'],
        wifeMotherTree['image_url'],
      ]);

      final bool isWifeMotherDeceased = wifeMotherTree['is_deceased'] == true ||
          wifeMotherTree['isDeceased'] == true ||
          (isUserDocFemale &&
              (user['mother_is_deceased'] == true ||
                  user['is_mother_deceased'] == true)) ||
          defaultMockWifeMother['is_deceased'] == true;

      final resolvedBirthYear = findFirstValidString([
        linkedMother?['birth_year'],
        wifeMotherTree['birth_year'],
        wifeMotherTree['approx_birth_year'],
        user['wife_mother_birth_year'],
      ]);

      final resolvedRank = findFirstValidString([
        wifeMotherTree['relative_rank'],
        wifeMotherTree['older_younger'],
      ]);

      final resolvedKinship = findFirstValidString([
        wifeMotherTree['kinship_title'],
      ]);

      String? safeKinship = resolvedKinship.isNotEmpty ? resolvedKinship : null;
      if (safeKinship != null) {
        final k = safeKinship.toLowerCase();
        if (k.contains('വലിയമ്മ') || k.contains('വല്യമ്മ') || k.contains('valyamma') || k.contains('ഇളയമ്മ') || k.contains('ചിറ്റമ്മ') || k.contains('മൂത്തമ്മ')) {
          safeKinship = null;
        }
      }

      return {
        'name': resolvedName,
        'fullName': resolvedName,
        'full_name': resolvedName,
        'mother_name': resolvedName,
        'motherName': resolvedName,
        'mother_id': linkedMother?['uid'] ?? linkedMother?['id'] ?? (isUserDocFemale ? (user['mother_id'] ?? user['motherId']) : null),
        'motherId': linkedMother?['uid'] ?? linkedMother?['id'] ?? (isUserDocFemale ? (user['mother_id'] ?? user['motherId']) : null),
        'role': 'അമ്മ',
        'tharavadu': resolvedTharavadu,
        'gender': 'female',
        'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
        'isCurrentUser': false,
        'is_deceased': isWifeMotherDeceased,
        'isDeceased': isWifeMotherDeceased,
        'mother_type': 'biological',
        'motherType': 'biological',
        'birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
        'approx_birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
        'relative_rank': resolvedRank.isNotEmpty ? resolvedRank : null,
        'kinship_title': safeKinship,
      };
    }

    if (localOverride != null) {
      final sanitized = Map<String, dynamic>.from(localOverride);
      sanitized['role'] = 'അമ്മ';
      sanitized['mother_type'] = 'biological';
      sanitized['motherType'] = 'biological';
      final motherSubMap = (user['mother'] is Map) ? (user['mother'] as Map<String, dynamic>) : <String, dynamic>{};
      final fallbackName = findFirstValidString([
        user['mother_name'],
        user['motherName'],
        user['mother_full_name'],
        user['motherFullName'],
        motherSubMap['name'],
        motherSubMap['full_name'],
        linkedMother?['full_name'],
        linkedMother?['fullName'],
      ]);
      if ((sanitized['name'] == null || sanitized['name'] == 'അമ്മ' || sanitized['name'] == 'N/A' || sanitized['name'] == 'പേരില്ല') && fallbackName.isNotEmpty) {
        sanitized['name'] = fallbackName;
        sanitized['fullName'] = fallbackName;
        sanitized['full_name'] = fallbackName;
        sanitized['mother_name'] = fallbackName;
      }
      final fallbackTharavadu = findFirstValidString([
        user['mother_tharavadu_name'],
        user['mother_tharavadu'],
        user['motherTharavadu'],
        user['tharavadu'],
        user['mother_clan'],
        linkedMother?['tharavadu'],
      ]);
      if ((sanitized['tharavadu'] == null || sanitized['tharavadu'].toString().trim().isEmpty) && fallbackTharavadu.isNotEmpty) {
        sanitized['tharavadu'] = fallbackTharavadu;
      }
      final k = sanitized['kinship_title']?.toString().toLowerCase();
      if (k != null && (k.contains('വലിയമ്മ') || k.contains('വല്യമ്മ') || k.contains('valyamma') || k.contains('ഇളയമ്മ') || k.contains('ചിറ്റമ്മ'))) {
        sanitized['kinship_title'] = null;
      }
      return sanitized;
    }

    final motherTree = (tree['mother'] as Map<String, dynamic>?) ?? {};
    final motherSubMap = (user['mother'] as Map<String, dynamic>?) ?? {};

    final resolvedName = findFirstValidString([
      linkedMother?['full_name'],
      linkedMother?['fullName'],
      linkedMother?['displayName'],
      linkedMother?['display_name'],
      linkedMother?['candidateName'],
      if (linkedMother?['name'] != null &&
          linkedMother!['name'] != 'ഞാൻ' &&
          linkedMother!['name'] != 'Self' &&
          linkedMother!['name'] != 'അമ്മ' &&
          linkedMother!['name'] != 'Mother' &&
          linkedMother!['name'] != 'N/A' &&
          linkedMother!['name'] != 'പേരില്ല')
        linkedMother!['name'],
      user['mother_name'],
      user['motherName'],
      user['mother_full_name'],
      user['motherFullName'],
      if (user['familyDetails'] is Map) ...[
        user['familyDetails']['motherName'],
        user['familyDetails']['mother_name'],
      ],
      if (user['family_details'] is Map) ...[
        user['family_details']['motherName'],
        user['family_details']['mother_name'],
      ],
      motherSubMap['name'],
      motherSubMap['full_name'],
      motherSubMap['fullName'],
      if (user['mother'] is String && user['mother'] != 'അമ്മ' && user['mother'] != 'N/A') user['mother'] as String,
      if (user['mother'] is Map) ...[
        user['mother']['name'],
        user['mother']['full_name'],
        user['mother']['fullName'],
        user['mother']['mother_name'],
        user['mother']['motherName'],
      ],
      if (motherTree['name'] != null && motherTree['name'] != 'അമ്മ' && motherTree['name'] != 'N/A') motherTree['name'],
      if (motherTree['full_name'] != null && motherTree['full_name'] != 'അമ്മ' && motherTree['full_name'] != 'N/A') motherTree['full_name'],
      if (motherTree['fullName'] != null && motherTree['fullName'] != 'അമ്മ' && motherTree['fullName'] != 'N/A') motherTree['fullName'],
    ], fallback: defaultMockMother['name']!);

    final resolvedTharavadu = findFirstValidString([
      linkedMother?['tharavadu'],
      linkedMother?['mother_tharavadu_name'],
      linkedMother?['panthi_tharavadu'],
      linkedMother?['maternal_clan_name'],
      motherTree['tharavadu'],
      user['mother_tharavadu_name'],
      user['mother_tharavadu'],
      user['panthi_tharavadu'],
      user['maternal_clan_name'],
      user['mother_clan'],
      motherSubMap['tharavadu'],
    ], fallback: defaultMockMother['tharavadu']!);

    final resolvedPhoto = findFirstValidString([
      linkedMother?['photo_url'],
      linkedMother?['photoUrl'],
      motherTree['image_url'],
      user['mother_photo_url'],
      motherSubMap['photo_url'],
    ]);

    final bool isMotherDeceased = motherTree['is_deceased'] == true ||
        motherTree['isDeceased'] == true ||
        motherTree['deceased'] == true ||
        user['mother_is_deceased'] == true ||
        user['is_mother_deceased'] == true ||
        defaultMockMother['is_deceased'] == true;

    // Primary mother is permanently biological (സ്വന്തം അമ്മ / പെറ്റമ്മ)
    const String motherType = 'biological';

    final resolvedBirthYear = findFirstValidString([
      linkedMother?['birth_year'],
      motherTree['birth_year'],
      motherTree['approx_birth_year'],
      user['mother_birth_year'],
      motherSubMap['birth_year'],
    ], fallback: defaultMockMother['birth_year']?.toString() ?? '');

    final resolvedRank = findFirstValidString([
      motherTree['relative_rank'],
      motherTree['older_younger'],
      user['mother_relative_rank'],
    ], fallback: defaultMockMother['relative_rank']?.toString() ?? '');

    final resolvedKinship = findFirstValidString([
      motherTree['kinship_title'],
      user['mother_kinship_title'],
    ]);

    String? safeKinship = resolvedKinship.isNotEmpty ? resolvedKinship : null;
    if (safeKinship != null) {
      final k = safeKinship.toLowerCase();
      if (k.contains('വലിയമ്മ') || k.contains('വല്യമ്മ') || k.contains('valyamma') || k.contains('ഇളയമ്മ') || k.contains('ചിറ്റമ്മ') || k.contains('മൂത്തമ്മ')) {
        safeKinship = null;
      }
    }

    return {
      'name': resolvedName,
      'fullName': resolvedName,
      'full_name': resolvedName,
      'mother_name': resolvedName,
      'motherName': resolvedName,
      'mother_id': linkedMother?['uid'] ?? linkedMother?['id'] ?? user['mother_id'] ?? user['motherId'],
      'motherId': linkedMother?['uid'] ?? linkedMother?['id'] ?? user['mother_id'] ?? user['motherId'],
      'role': 'അമ്മ',
      'tharavadu': resolvedTharavadu,
      'gender': 'female',
      'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
      'isCurrentUser': false,
      'is_deceased': isMotherDeceased,
      'isDeceased': isMotherDeceased,
      'mother_type': motherType,
      'motherType': motherType,
      'birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
      'approx_birth_year': resolvedBirthYear.isNotEmpty ? resolvedBirthYear : null,
      'relative_rank': resolvedRank.isNotEmpty ? resolvedRank : null,
      'kinship_title': safeKinship,
    };
  }

  /// Step-Mother Resolver
  static Map<String, dynamic>? resolveStepMotherData(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    bool isWifePerspective = false,
    Map<String, dynamic>? localOverride,
  }) {
    if (localOverride != null) {
      final name = localOverride['name']?.toString().trim() ?? '';
      if (name.isEmpty) return null;
      return localOverride;
    }
    if (isWifePerspective) {
      if (tree['wife_step_mother'] is Map && (tree['wife_step_mother'] as Map).isNotEmpty) {
        final sm = Map<String, dynamic>.from(tree['wife_step_mother'] as Map);
        final name = sm['name']?.toString().trim() ?? '';
        if (name.isEmpty) return null;
        return sm;
      }
      return null;
    }
    if (tree['step_mother'] is Map && (tree['step_mother'] as Map).isNotEmpty) {
      final sm = Map<String, dynamic>.from(tree['step_mother'] as Map);
      final name = sm['name']?.toString().trim() ?? '';
      if (name.isEmpty) return null;
      return sm;
    }
    if (user['step_mother'] is Map && (user['step_mother'] as Map).isNotEmpty) {
      final sm = Map<String, dynamic>.from(user['step_mother'] as Map);
      final name = sm['name']?.toString().trim() ?? '';
      if (name.isEmpty) return null;
      return sm;
    }
    // No step-mother exists in DB. Return null to avoid ghost/mock step-mother.
    return null;
  }

  /// Spouse Data Resolver
  static Map<String, dynamic> resolveSpouseData(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    Map<String, dynamic>? linkedSpouse,
    bool isWifePerspective = false,
    Map<String, dynamic>? localSelfOverride,
    Map<String, dynamic>? localWifeOverride,
  }) {
    if (isWifePerspective) {
      final selfTree = (tree['self'] as Map<String, dynamic>?) ?? {};

      final resolvedName = findFirstValidString([
        linkedSpouse?['full_name'],
        linkedSpouse?['name'],
        user['husband_name'],
        user['husband'],
        user['husbandName'],
        user['spouse_name'],
        user['spouseName'],
        localSelfOverride?['name'],
      ]);

      final bool hasValidHusband = resolvedName.isNotEmpty &&
          resolvedName != 'പങ്കാളി' &&
          resolvedName != 'ഇല്ല' &&
          resolvedName != 'ഞാൻ' &&
          resolvedName != defaultMockSelf['name'];

      final resolvedTharavadu = findFirstValidString([
        linkedSpouse?['tharavadu'],
        user['husband_tharavadu_name'],
        user['husband_tharavadu'],
        user['spouse_tharavadu_name'],
        user['spouse_tharavadu'],
        localSelfOverride?['tharavadu'],
      ]);

      final resolvedPhoto = findFirstValidString([
        linkedSpouse?['photo_url'],
        user['husband_photo_url'],
        user['spouse_photo_url'],
        localSelfOverride?['image_url'],
      ]);

      final bool isHusbandDeceased = selfTree['is_deceased'] == true ||
          selfTree['isDeceased'] == true ||
          user['husband_is_deceased'] == true ||
          user['spouse_is_deceased'] == true ||
          user['is_spouse_deceased'] == true;

      return {
        'name': hasValidHusband ? resolvedName : '',
        'role': 'ഭർത്താവ്',
        'tharavadu': resolvedTharavadu,
        'gender': 'male',
        'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
        'dob': user['husband_dob'],
        'age': user['husband_age'],
        'is_deceased': isHusbandDeceased,
        'isDeceased': isHusbandDeceased,
        'is_placeholder': !hasValidHusband,
        'isCurrentUser': false,
      };
    }

    final spouseTree = (tree['spouse'] as Map<String, dynamic>?) ?? {};
    final spouseSubMap = (user['spouse'] as Map<String, dynamic>?) ?? {};

    final resolvedName = findFirstValidString([
      linkedSpouse?['full_name'],
      linkedSpouse?['name'],
      localWifeOverride?['name'],
      user['spouse_name'],
      user['spouseName'],
      user['wife_name'],
      user['wifeName'],
      spouseSubMap['name'],
      if (spouseTree['name'] != 'പങ്കാളി') spouseTree['name'],
    ]);

    final bool hasValidSpouse = resolvedName.isNotEmpty &&
        resolvedName != 'പങ്കാളി' &&
        resolvedName != 'ഇല്ല' &&
        resolvedName != defaultMockSpouse['name'];

    final resolvedTharavadu = findFirstValidString([
      linkedSpouse?['tharavadu'],
      linkedSpouse?['mother_tharavadu_name'],
      localWifeOverride?['tharavadu'],
      if (spouseTree['tharavadu'] != 'തറവാട് ചേർത്തിട്ടില്ല') spouseTree['tharavadu'],
      user['spouse_tharavadu_name'],
      user['spouse_tharavadu'],
      user['wife_tharavadu_name'],
      user['husband_tharavadu_name'],
      user['wife_tharavadu'],
      user['husband_tharavadu'],
      spouseSubMap['tharavadu'],
    ]);

    final resolvedPhoto = findFirstValidString([
      linkedSpouse?['photo_url'],
      linkedSpouse?['photoUrl'],
      localWifeOverride?['image_url'],
      spouseTree['image_url'],
      user['spouse_photo_url'],
      user['wife_photo_url'],
    ]);

    final bool isWifeDeceased = spouseTree['is_deceased'] == true ||
        spouseTree['isDeceased'] == true ||
        user['wife_is_deceased'] == true ||
        user['spouse_is_deceased'] == true ||
        user['is_spouse_deceased'] == true;

    return {
      'name': hasValidSpouse ? resolvedName : '',
      'role': 'ഭാര്യ',
      'tharavadu': resolvedTharavadu,
      'gender': 'female',
      'image_url': resolvedPhoto.isNotEmpty ? resolvedPhoto : null,
      'dob': spouseTree['dob'] ?? user['spouse_dob'],
      'age': spouseTree['age'] ?? user['spouse_age'],
      'is_deceased': isWifeDeceased,
      'isDeceased': isWifeDeceased,
      'is_placeholder': !hasValidSpouse,
      'isCurrentUser': false,
    };
  }

  /// Children List Resolver
  static List<Map<String, dynamic>> resolveChildrenList(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    Map<String, dynamic>? linkedSpouse,
    bool isWifePerspective = false,
    List<Map<String, dynamic>>? localOverride,
  }) {
    if (localOverride != null) {
      return localOverride;
    }
    final List<Map<String, dynamic>> raw = [];
    if (tree['children'] is List && (tree['children'] as List).isNotEmpty) {
      raw.addAll((tree['children'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
    }
    if (user['children'] is List && (user['children'] as List).isNotEmpty) {
      raw.addAll((user['children'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
    }
    if (linkedSpouse != null && linkedSpouse['children'] is List && (linkedSpouse['children'] as List).isNotEmpty) {
      raw.addAll((linkedSpouse['children'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)));
    }
    if (raw.isEmpty && tree['child'] is Map) {
      raw.add(Map<String, dynamic>.from(tree['child'] as Map));
    }

    final merged = <String, Map<String, dynamic>>{};
    for (final c in raw) {
      final key = (c['uid'] ?? c['id'] ?? '${c['name']}_${c['gender']}').toString().toLowerCase().trim();
      if (key.isNotEmpty && !merged.containsKey(key)) {
        merged[key] = c;
      }
    }
    return merged.values.toList();
  }

  /// Siblings List Resolver
  static List<Map<String, dynamic>> resolveSiblingsList(
    Map<String, dynamic> tree,
    Map<String, dynamic> user, {
    Map<String, dynamic>? linkedFather,
    Map<String, dynamic>? linkedMother,
    bool isWifePerspective = false,
    List<Map<String, dynamic>>? localOverride,
  }) {
    if (localOverride != null) {
      return localOverride;
    }
    List<Map<String, dynamic>> list = [];
    if (isWifePerspective) {
      if (tree['wife_siblings'] is List && (tree['wife_siblings'] as List).isNotEmpty) {
        list = (tree['wife_siblings'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        final isUserDocFemale = user['gender'] == 'female' || user['role'] == 'bride' || user['role'] == 'wife';
        if (isUserDocFemale && user['siblings'] is List && (user['siblings'] as List).isNotEmpty) {
          list = (user['siblings'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } else {
      if (tree['siblings'] is List && (tree['siblings'] as List).isNotEmpty) {
        list = (tree['siblings'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      } else if (user['siblings'] is List && (user['siblings'] as List).isNotEmpty) {
        list = (user['siblings'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    }

    // Auto-resolve siblings from parents' children list if siblings list is empty
    if (list.isEmpty) {
      final parentChildren = (linkedFather?['children'] is List
          ? linkedFather!['children']
          : (linkedMother?['children'] is List ? linkedMother!['children'] : null)) as List?;
      if (parentChildren != null && parentChildren.isNotEmpty) {
        final currentUid = user['uid'] ?? user['id'];
        final currentName = (user['fullName'] ?? user['full_name'] ?? user['name'])?.toString().toLowerCase().trim();
        for (final item in parentChildren) {
          if (item is Map) {
            final c = Map<String, dynamic>.from(item);
            final cUid = c['uid'] ?? c['id'];
            final cName = c['name']?.toString().toLowerCase().trim();
            if (currentUid != null && cUid != null && cUid.toString() == currentUid.toString()) continue;
            if (currentName != null && cName != null && cName == currentName) continue;
            list.add({
              ...c,
              'role': (c['gender']?.toString().toLowerCase() == 'female') ? 'സഹോദരി' : 'സഹോദരൻ',
              'role_key': 'sibling',
            });
          }
        }
      }
    }

    return list;
  }
}
