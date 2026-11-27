import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/utils/photo_helper.dart';
import '../../../core/widgets/watermarked_image.dart';

/// 🌿 വ്യക്തിഗത കുടുംബാംഗ കാർഡ് (Individual Family Tree Node Card)
class FamilyTreeNodeCard extends StatelessWidget {
  final String userId;
  final String roleKey;
  final String roleLabel;
  final Map<String, dynamic> memberData;
  final Map<String, dynamic> selfData;
  final bool isSelf;
  final bool isWifePerspective;
  final List<Map<String, dynamic>>? connectedSiblings;
  final String? customKinshipBadge;
  final String? customCallingTitle;
  final bool isExternalViewer;
  final VoidCallback? onExploreBranch;
  final VoidCallback? onEdit;

  const FamilyTreeNodeCard({
    super.key,
    required this.userId,
    required this.roleKey,
    required this.roleLabel,
    required this.memberData,
    required this.selfData,
    required this.isSelf,
    this.isWifePerspective = false,
    this.connectedSiblings,
    this.customKinshipBadge,
    this.customCallingTitle,
    this.isExternalViewer = false,
    this.onExploreBranch,
    this.onEdit,
  });

  static Widget buildAvatarFallback(String name) {
    final trimmed = name.trim();
    final initial = trimmed.isNotEmpty ? trimmed.characters.first : '';
    return Container(
      color: const Color(0xFF1B2A4A),
      child: Center(
        child: initial.isNotEmpty
            ? Text(
                initial,
                style: const TextStyle(
                  color: Color(0xFFF7D070),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              )
            : const Icon(
                Icons.person,
                size: 20,
                color: Color(0xFFF7D070),
              ),
      ),
    );
  }

  /// 🏷️ കാർഡിന്റെ മുകളിൽ കാണിക്കേണ്ട ബന്ധുത്വ ബാഡ്ജ് ലേബൽ (Top Badge Label)
  static String getTopBadgeLabel(String relation) {
    final r = relation.trim().toLowerCase();

    // 1. മാതാപിതാക്കൾ
    if (r == 'father' || r == 'അച്ഛൻ' || r == 'പിതാവ്') return 'അച്ഛൻ';
    if (r == 'mother' || r == 'അമ്മ' || r == 'മാതാവ്') return 'അമ്മ';
    if (r == 'step_mother' || r == 'stepmother' || r == 'ഇളയമ്മ' || r == 'രണ്ടാം അമ്മ' || r == 'രണ്ടാം ഭാര്യ') {
      return 'ഇളയമ്മ';
    }

    // 2. ഞാൻ (Self)
    if (r == 'self' || r == 'ഞാൻ' || r == 'സ്വന്തം') return 'ഞാൻ';

    // 3. ദാമ്പത്യം (Spouse)
    if (r == 'spouse' || r == 'പങ്കാളി') return 'പങ്കാളി';
    if (r == 'wife' || r == 'ഭാര്യ') return 'ഭാര്യ';
    if (r == 'husband' || r == 'ഭർത്താവ്') return 'ഭർത്താവ്';

    // 4. ഭാര്യാ / ഭർതൃ മാതാപിതാക്കൾ
    if (r == 'wife_father' || r == 'ഭാര്യാപിതാവ്' || r == 'അമ്മായിയപ്പൻ') return 'ഭാര്യാപിതാവ്';
    if (r == 'wife_mother' || r == 'ഭാര്യാമാതാവ്' || r == 'അമ്മായിയമ്മ') return 'ഭാര്യാമാതാവ്';
    if (r == 'husband_father' || r == 'ഭർതൃപിതാവ്') return 'ഭർതൃപിതാവ്';
    if (r == 'husband_mother' || r == 'ഭർതൃമാതാവ്') return 'ഭർതൃമാതാവ്';

    // 5. സഹോദരങ്ങൾ (Siblings)
    if (r == 'brother' || r == 'ആങ്ങള' || r == 'ജ്യേഷ്ഠൻ' || r == 'അനുജൻ' || r == 'സഹോദരൻ') {
      return 'ആങ്ങള';
    }
    if (r == 'sister' || r == 'പെങ്ങൾ' || r == 'ജ്യേഷ്ഠത്തി' || r == 'അനുജത്തി' || r == 'സഹോദരി') {
      return 'പെങ്ങൾ';
    }
    if (r == 'sibling' || r == 'സഹോദരങ്ങൾ') return 'സഹോദരൻ/സഹോദരി';

    // 6. മക്കൾ (Children)
    if (r == 'son' || r == 'മകൻ') return 'മകൻ';
    if (r == 'daughter' || r == 'മകൾ') return 'മകൾ';
    if (r == 'child' || r == 'children' || r == 'മക്കൾ') return 'മക്കൾ';

    // 7. വംശാവലി ബന്ധുത്വ പദവികൾ (Kinship Titles)
    if (r.contains('വല്യച്ഛൻ') || r.contains('വലിയച്ഛൻ') || r.contains('മൂത്തച്ഛൻ') || r == 'valyachan') {
      return 'വല്യച്ഛൻ';
    }
    if (r.contains('ചിറ്റപ്പൻ') || r.contains('ഇളയച്ഛൻ') || r == 'chittappan') {
      return 'ചിറ്റപ്പൻ';
    }
    if (r.contains('വല്യമ്മ') || r.contains('വലിയമ്മ') || r.contains('മൂത്തമ്മ') || r == 'valyamma') {
      return 'വല്യമ്മ';
    }
    if (r.contains('കുഞ്ഞമ്മ') || r.contains('ചിറ്റമ്മ') || r == 'kunjamma') {
      return 'കുഞ്ഞമ്മ';
    }
    if (r.contains('മാമൻ') || r.contains('കാരണവർ') || r == 'maman') {
      return 'മാമൻ';
    }
    if (r.contains('അമ്മായി') || r == 'ammayi') {
      return 'അമ്മായി';
    }
    if (r.contains('അളിയൻ') || r == 'aliyan') {
      return 'അളിയൻ';
    }
    if (r.contains('നാത്തൂൻ') || r == 'nathoon') {
      return 'നാത്തൂൻ';
    }
    if (r.contains('മരുമകൻ') || r == 'nephew') {
      return 'മരുമകൻ';
    }
    if (r.contains('മരുമകൾ') || r == 'niece') {
      return 'മരുമകൾ';
    }

    // 8. ഒന്നുമായി മാച്ച് ചെയ്തില്ലെങ്കിൽ
    return relation.trim().isNotEmpty ? relation.trim() : 'ബന്ധു';
  }

  @override
  Widget build(BuildContext context) {
    final name = memberData['name']?.toString() ?? 'പേരില്ല';

    final bool isFatherNode = roleKey == 'father' || roleKey == 'wife_father';
    final bool isMotherNode = roleKey == 'mother' || roleKey == 'wife_mother';
    final bool isStepMotherNode = roleKey == 'step_mother';
    final bool effectiveIsSelf = !isExternalViewer && (isSelf ||
        (memberData['isCurrentUser'] == true) ||
        (memberData['isSelf'] == true) ||
        roleKey == 'self' ||
        roleKey == 'ഞാൻ' ||
        (memberData['role'] == 'ഞാൻ' && !isFatherNode && !isMotherNode));

    // 👤 ഞാൻ (Self) യഥാർത്ഥ പേര് ഡാറ്റാബേസിൽ നിന്ന് റിട്രീവ് ചെയ്യുന്നു (Display Self Name from profile document)
    String? resolvedSelfName;
    if (effectiveIsSelf || roleKey == 'self' || roleKey == 'ഞാൻ') {
      final candidates = [
        memberData['fullName'],
        memberData['full_name'],
        memberData['displayName'],
        memberData['display_name'],
        if (memberData['name'] != null &&
            memberData['name'].toString().trim() != 'ഞാൻ' &&
            memberData['name'].toString().trim() != 'Self' &&
            memberData['name'].toString().trim() != 'N/A' &&
            memberData['name'].toString().trim() != 'പേരില്ല')
          memberData['name'],
        selfData['fullName'],
        selfData['full_name'],
        selfData['displayName'],
        selfData['display_name'],
        if (selfData['name'] != null &&
            selfData['name'].toString().trim() != 'ഞാൻ' &&
            selfData['name'].toString().trim() != 'Self' &&
            selfData['name'].toString().trim() != 'N/A' &&
            selfData['name'].toString().trim() != 'പേരില്ല')
          selfData['name'],
        selfData['candidateName'],
        selfData['candidate_name'],
        selfData['userName'],
        selfData['user_name'],
        selfData['memberName'],
        selfData['member_name'],
        memberData['candidateName'],
        memberData['candidate_name'],
        memberData['userName'],
        memberData['user_name'],
        memberData['memberName'],
        memberData['member_name'],
        if (Firebase.apps.isNotEmpty) FirebaseAuth.instance.currentUser?.displayName,
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s != 'null' &&
              s != 'undefined' &&
              s != 'ഞാൻ' &&
              s != 'Self' &&
              s != 'N/A' &&
              s != 'പേരില്ല' &&
              s.toLowerCase() != 'unknown') {
            resolvedSelfName = s;
            break;
          }
        }
      }
    }

    // 👨‍👩‍👧 യഥാർത്ഥ അച്ഛൻ, അമ്മ പേരുകൾ ഡാറ്റാബേസിൽ നിന്ന് റിട്രീവ് ചെയ്യുന്നു (Display Father & Mother Names)
    String? resolvedFatherName;
    if (isFatherNode) {
      final candidates = [
        memberData['fullName'],
        memberData['full_name'],
        memberData['father_name'],
        memberData['fatherName'],
        memberData['father_full_name'],
        memberData['fatherFullName'],
        if (memberData['name'] != null &&
            memberData['name'].toString().trim() != 'അച്ഛൻ' &&
            memberData['name'].toString().trim() != 'Father' &&
            memberData['name'].toString().trim() != 'N/A' &&
            memberData['name'].toString().trim() != 'പേരില്ല')
          memberData['name'],
        selfData['father_name'],
        selfData['fatherName'],
        selfData['father_full_name'],
        selfData['fatherFullName'],
        if (selfData['father'] is Map) ...[
          selfData['father']['name'],
          selfData['father']['full_name'],
          selfData['father']['fullName'],
          selfData['father']['father_name'],
          selfData['father']['fatherName'],
        ],
        if (selfData['familyDetails'] is Map) ...[
          selfData['familyDetails']['fatherName'],
          selfData['familyDetails']['father_name'],
        ],
        if (selfData['family_details'] is Map) ...[
          selfData['family_details']['fatherName'],
          selfData['family_details']['father_name'],
        ],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s != 'null' &&
              s != 'undefined' &&
              s != 'അച്ഛൻ' &&
              s != 'Father' &&
              s != 'N/A' &&
              s != 'na' &&
              s != 'none' &&
              s != 'പേരില്ല') {
            resolvedFatherName = s;
            break;
          }
        }
      }
    }

    String? resolvedMotherName;
    if (isMotherNode) {
      final candidates = [
        memberData['fullName'],
        memberData['full_name'],
        memberData['mother_name'],
        memberData['motherName'],
        memberData['mother_full_name'],
        memberData['motherFullName'],
        if (memberData['name'] != null &&
            memberData['name'].toString().trim() != 'അമ്മ' &&
            memberData['name'].toString().trim() != 'Mother' &&
            memberData['name'].toString().trim() != 'N/A' &&
            memberData['name'].toString().trim() != 'പേരില്ല')
          memberData['name'],
        selfData['mother_name'],
        selfData['motherName'],
        selfData['mother_full_name'],
        selfData['motherFullName'],
        if (selfData['mother'] is Map) ...[
          selfData['mother']['name'],
          selfData['mother']['full_name'],
          selfData['mother']['fullName'],
          selfData['mother']['mother_name'],
          selfData['mother']['motherName'],
        ],
        if (selfData['familyDetails'] is Map) ...[
          selfData['familyDetails']['motherName'],
          selfData['familyDetails']['mother_name'],
        ],
        if (selfData['family_details'] is Map) ...[
          selfData['family_details']['motherName'],
          selfData['family_details']['mother_name'],
        ],
      ];
      for (final c in candidates) {
        if (c != null) {
          final s = c.toString().trim();
          if (s.isNotEmpty &&
              s != 'null' &&
              s != 'undefined' &&
              s != 'അമ്മ' &&
              s != 'Mother' &&
              s != 'N/A' &&
              s != 'na' &&
              s != 'none' &&
              s != 'പേരില്ല') {
            resolvedMotherName = s;
            break;
          }
        }
      }
    }

    final String effectiveAvatarName = effectiveIsSelf
        ? (resolvedSelfName ?? (name != 'ഞാൻ' && name != 'Self' && name != 'പേരില്ല' && name != 'N/A' ? name : ''))
        : (isFatherNode
            ? (resolvedFatherName ?? (name != 'അച്ഛൻ' && name != 'Father' && name != 'പേരില്ല' && name != 'N/A' ? name : ''))
            : (isMotherNode ? (resolvedMotherName ?? (name != 'അമ്മ' && name != 'Mother' && name != 'പേരില്ല' && name != 'N/A' ? name : '')) : name));

    // 🔒 റോൾ / സ്ഥാനപ്പേര് സ്ഥിരമായി നിശ്ചയിക്കുന്നു (Locked Father & Mother roles)
    String effectiveRole = roleLabel;
    if (isFatherNode) {
      effectiveRole = 'അച്ഛൻ';
    } else if (isMotherNode) {
      effectiveRole = 'അമ്മ (സ്വന്തം അമ്മ)';
    } else if (isStepMotherNode) {
      effectiveRole = 'ഇളയമ്മ / രണ്ടാം ഭാര്യ';
    } else if (roleKey == 'self' && isExternalViewer) {
      effectiveRole = 'പ്രൊഫൈൽ ഉടമ';
    }

    String resolvedTharavadu = memberData['tharavadu']?.toString().trim() ?? '';
    if (resolvedTharavadu.isEmpty || resolvedTharavadu == 'തറവാട് ലഭ്യമല്ല') {
      if (isFatherNode) {
        resolvedTharavadu = [
          memberData['father_tharavadu'],
          memberData['fatherTharavadu'],
          selfData['father_tharavadu'],
          selfData['fatherTharavadu'],
          selfData['father_tharavadu_name'],
          selfData['bandhu_tharavadu'],
        ].firstWhere((c) => c != null && c.toString().trim().isNotEmpty && c.toString().trim() != 'തറവാട് ലഭ്യമല്ല', orElse: () => '')?.toString().trim() ?? '';
      } else if (isMotherNode) {
        resolvedTharavadu = [
          memberData['mother_tharavadu'],
          memberData['motherTharavadu'],
          selfData['mother_tharavadu'],
          selfData['motherTharavadu'],
          selfData['mother_tharavadu_name'],
          selfData['tharavadu'],
        ].firstWhere((c) => c != null && c.toString().trim().isNotEmpty && c.toString().trim() != 'തറവാട് ലഭ്യമല്ല', orElse: () => '')?.toString().trim() ?? '';
      } else {
        resolvedTharavadu = [
          memberData['tharavadu'],
          selfData['tharavadu'],
        ].firstWhere((c) => c != null && c.toString().trim().isNotEmpty && c.toString().trim() != 'തറവാട് ലഭ്യമല്ല', orElse: () => '')?.toString().trim() ?? '';
      }
    }
    final tharavadu = resolvedTharavadu;
    final gender = memberData['gender']?.toString() ?? 'male';
    final safePhotoUrl = getSafePhotoUrl(memberData);
    final safePhotoBytes = getSafePhotoBytes(memberData);
    final isPlaceholder = memberData['is_placeholder'] == true;
    final bool isDeceased = memberData['is_deceased'] == true ||
        memberData['isDeceased'] == true ||
        memberData['deceased'] == true;

    // 🔒 പെറ്റമ്മ vs ഇളയമ്മ തരംതിരിവ് (Sathyabhama / Mother is locked as biological)
    String? motherType = (memberData['mother_type'] ?? memberData['motherType'])?.toString();
    if (isMotherNode) {
      motherType = 'biological';
    } else if (isStepMotherNode) {
      motherType = 'step';
    }

    final String? childMotherName = memberData['mother_name']?.toString();
    final String? lineageNote = memberData['lineage_note']?.toString();
    final String? approxBirthYear = (memberData['birth_year'] ?? memberData['approx_birth_year'])?.toString();

    // 🕊️ പരേതരായ മാതാപിതാക്കൾ / പൂർവ്വികർക്ക് നേരിട്ടുള്ള സന്തതികൾക്ക് (Custodian) തിരുത്തൽ അവകാശം
    final bool isAncestorNode = roleKey == 'father' ||
        roleKey == 'mother' ||
        roleKey == 'step_mother' ||
        roleKey == 'wife_father' ||
        roleKey == 'wife_mother';
    final bool isCustodianEditable = !isExternalViewer && isDeceased && isAncestorNode && !effectiveIsSelf;

    // 🔒 ബന്ധുത്വ ബാഡ്ജ് ഫിൽട്ടർ (Father must never have Valiyachan badge; Mother must never have Valiyamma/step badge)
    String? kinshipTitle = isAncestorNode
        ? (memberData['ancestral_title']?.toString() ?? memberData['kinship_title']?.toString())
        : (memberData['kinship_title']?.toString() ?? memberData['ancestral_title']?.toString());
    if (isFatherNode && kinshipTitle != null) {
      final k = kinshipTitle.toLowerCase();
      if (k.contains('വല്യച്ഛൻ') || k.contains('വലിയച്ഛൻ') || k.contains('മൂത്തച്ഛൻ') || k.contains('valyachan')) {
        kinshipTitle = null;
      }
    } else if (isMotherNode && kinshipTitle != null) {
      final k = kinshipTitle.toLowerCase();
      if (k.contains('വലിയമ്മ') || k.contains('വല്യമ്മ') || k.contains('valyamma') || k.contains('ഇളയമ്മ') || k.contains('ചിറ്റമ്മ') || k.contains('മൂത്തമ്മ')) {
        kinshipTitle = null;
      }
    } else if (!isAncestorNode && kinshipTitle != null) {
      // പൂർവ്വിക പദവികൾ (അച്ചാച്ചൻ, തടിയച്ചൻ, etc.) സഹോദരങ്ങൾക്കോ മക്കൾക്കോ വരാതിരിക്കാൻ
      if (kinshipTitle == 'അച്ചാച്ചൻ' ||
          kinshipTitle == 'തടിയച്ചൻ' ||
          kinshipTitle == 'പൂപ്പൻ' ||
          kinshipTitle == 'അച്ചമ്മ' ||
          kinshipTitle == 'തടിയമ്മ' ||
          kinshipTitle == 'ചാച്ചി') {
        kinshipTitle = memberData['kinship_title']?.toString();
        if (kinshipTitle == 'അച്ചാച്ചൻ' ||
            kinshipTitle == 'അച്ചമ്മ' ||
            kinshipTitle == 'തടിയച്ചൻ' ||
            kinshipTitle == 'തടിയമ്മ' ||
            kinshipTitle == 'പൂപ്പൻ' ||
            kinshipTitle == 'ചാച്ചി') {
          kinshipTitle = null;
        }
      }
    }

    // 🔒 സന്ദർശകൻ കാണുമ്പോൾ പ്രൊഫൈൽ ഉടമയുടെ ആന്തരിക ബന്ധുത്വ പദവികൾ (kinshipTitle) സന്ദർശകന് കാണിക്കരുത്
    if (isExternalViewer) {
      kinshipTitle = null;
    }

    final bool hasTopBadge = (isExternalViewer && customCallingTitle != null && customCallingTitle!.isNotEmpty) ||
        (!isExternalViewer && kinshipTitle != null && kinshipTitle.isNotEmpty) ||
        isDeceased ||
        ((isMotherNode || isStepMotherNode) && motherType != null);

    return Container(
      width: 145,
      padding: EdgeInsets.fromLTRB(10, hasTopBadge ? 12 : 10, 10, 10),
      decoration: BoxDecoration(
        color: effectiveIsSelf
            ? const Color(0xFFFFF9E6) // ഗോൾഡൻ ഹൈലൈറ്റ്
            : (isDeceased
                ? const Color(0xFFECEFF1) // പരേതരുടെ ശാന്തമായ ചാരനിറം
                : (isCustodianEditable
                    ? const Color(0xFFF5F7F8)
                    : Colors.white)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: effectiveIsSelf
              ? const Color(0xFFD4AF37)
              : (isDeceased
                  ? const Color(0xFF90A4AE)
                  : (isCustodianEditable
                      ? const Color(0xFF78909C)
                      : const Color(0xFFD4AF37).withValues(alpha: 0.6))),
          width: effectiveIsSelf ? 2.0 : (isDeceased ? 1.2 : 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: effectiveIsSelf
                ? const Color(0xFFD4AF37).withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: effectiveIsSelf ? 8 : 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 🕊️ പരേതർക്കുള്ള ബാഡ്ജ് (Deceased Ribbon)
          if (isDeceased) ...[
            Container(
              constraints: const BoxConstraints(maxWidth: 125),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              margin: const EdgeInsets.only(top: 2, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF455A64),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('🕊️', style: TextStyle(fontSize: 9)),
                  SizedBox(width: 3),
                  Text(
                    'പരേതർ',
                    style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],

          // 🌿 പെറ്റമ്മ vs ഇളയമ്മ ബാഡ്ജ് (Biological vs Step Mother Badge)
          if ((isMotherNode || isStepMotherNode) && motherType != null) ...[
            Container(
              constraints: const BoxConstraints(maxWidth: 125),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              margin: const EdgeInsets.only(top: 2, bottom: 8),
              decoration: BoxDecoration(
                color: motherType == 'biological' ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: motherType == 'biological' ? Colors.green.shade400 : Colors.orange.shade400,
                  width: 0.7,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  motherType == 'biological' ? 'സ്വന്തം അമ്മ (പെറ്റമ്മ)' : 'രണ്ടാം ഭാര്യ (ഇളയമ്മ)',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: motherType == 'biological' ? const Color(0xFF1B5E20) : const Color(0xFFE65100),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],

          // 🌿 കുറിച്ച്യർ വംശാവലി പദവി ബാഡ്ജ് (Kinship Title: വലിയമ്മ, ചിറ്റപ്പൻ, വല്യച്ഛൻ, അമ്മായി, മുറിച്ചെറുക്കൻ, etc.)
          if (isExternalViewer && customCallingTitle != null && customCallingTitle!.isNotEmpty) ...[
            Container(
              constraints: const BoxConstraints(maxWidth: 125),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              margin: const EdgeInsets.only(top: 2, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1E36),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF7D070), width: 0.8),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  customCallingTitle!,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFF7D070),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ] else if (!isExternalViewer && kinshipTitle != null && kinshipTitle.isNotEmpty) ...[
            Container(
              constraints: const BoxConstraints(maxWidth: 125),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              margin: const EdgeInsets.only(top: 2, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1E36),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF7D070), width: 0.8),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  kinshipTitle,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFF7D070),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],

          // ഫോട്ടോ അവതാർ (With optional edit overlay for Self or Custodian)
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: effectiveIsSelf
                        ? const Color(0xFF0F1E36)
                        : (isDeceased ? const Color(0xFF78909C) : const Color(0xFFD4AF37)),
                    width: 2,
                  ),
                ),
                child: ClipOval(
                  child: isPlaceholder
                      ? Container(
                          color: Colors.grey.shade100,
                          child: Icon(
                            gender == 'female' ? Icons.woman : Icons.man,
                            size: 28,
                            color: Colors.grey.shade400,
                          ),
                        )
                      : (safePhotoBytes != null && safePhotoBytes.isNotEmpty)
                          ? Image.memory(
                              safePhotoBytes,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  buildAvatarFallback(effectiveAvatarName.isNotEmpty ? effectiveAvatarName : name),
                            )
                          : (safePhotoUrl.isNotEmpty
                              ? WatermarkedImage(
                                  imageUrl: safePhotoUrl,
                                  fit: BoxFit.cover,
                                  showGridLattice: false,
                                  placeholderIcon: gender == 'female' ? Icons.woman : Icons.man,
                                )
                              : buildAvatarFallback(effectiveAvatarName.isNotEmpty ? effectiveAvatarName : name)),
                ),
              ),
              // തിരുത്തൽ പെൻസിൽ ബാഡ്ജ് (Self or Custodian)
              if (effectiveIsSelf || isCustodianEditable)
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: effectiveIsSelf ? const Color(0xFF0F1E36) : const Color(0xFF37474F),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: effectiveIsSelf ? const Color(0xFFF7D070) : Colors.white,
                        width: 1.2,
                      ),
                    ),
                    child: Icon(
                      isCustodianEditable ? Icons.admin_panel_settings : Icons.edit,
                      size: 9,
                      color: effectiveIsSelf ? const Color(0xFFF7D070) : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),

          // പേര് (Display actual retrieved names for Self, Father and Mother)
          Text(
            effectiveIsSelf
                ? (resolvedSelfName ?? (name != "ഞാൻ" && name != "Self" && name != "പേരില്ല" && name != "N/A" ? name : "ഞാൻ"))
                : (isFatherNode
                    ? (resolvedFatherName != null
                        ? (resolvedFatherName.startsWith('അച്ഛൻ:') ? resolvedFatherName : 'അച്ഛൻ: $resolvedFatherName')
                        : (name != "അച്ഛൻ" && name != "Father" && name != "പേരില്ല" && name != "N/A" && name.trim().isNotEmpty
                            ? (name.startsWith('അച്ഛൻ:') ? name : 'അച്ഛൻ: $name')
                            : "അച്ഛൻ"))
                    : (isMotherNode
                        ? (resolvedMotherName != null
                            ? (resolvedMotherName.startsWith('അമ്മ:') ? resolvedMotherName : 'അമ്മ: $resolvedMotherName')
                            : (name != "അമ്മ" && name != "Mother" && name != "പേരില്ല" && name != "N/A" && name.trim().isNotEmpty
                                ? (name.startsWith('അമ്മ:') ? name : 'അമ്മ: $name')
                                : "അമ്മ"))
                        : (name != "ഞാൻ" && name != "Self" && name != "പേരില്ല" && name != "N/A" && name.trim().isNotEmpty
                            ? name
                            : (resolvedSelfName ?? name)))),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F1E36),
            ),
          ),

          // റോൾ / സ്ഥാനപ്പേര്
          Text(
            effectiveRole,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: effectiveIsSelf ? const Color(0xFF8C6D32) : Colors.brown.shade700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),

          // 🏷️ സന്ദർശകനുള്ള ആചാരപരമായ വിളിപ്പേര് (Customary Relational Address Term)
          if (customCallingTitle != null && customCallingTitle!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Container(
              constraints: const BoxConstraints(maxWidth: 125),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF2E7D32), width: 0.8),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'വിളിപ്പേര്: $customCallingTitle',
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B5E20),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],

          // തറവാട് (അമ്മവഴി കുലം)
          if (tharavadu.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              tharavadu,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                color: isDeceased ? const Color(0xFF455A64) : Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],

          // ഉദ്ദേശ ജനന വർഷം (Approximate Birth Year)
          if (approxBirthYear != null && approxBirthYear.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'ജനനം: $approxBirthYear',
              style: TextStyle(
                fontSize: 9,
                color: Colors.blueGrey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          // 🌿 കുട്ടികൾക്ക് അമ്മയുടെ പേരും പിന്തുടർച്ചാ കുറിപ്പും
          if (childMotherName != null && childMotherName.isNotEmpty && !isMotherNode && !isFatherNode && !isStepMotherNode) ...[
            const SizedBox(height: 2),
            Text(
              'അമ്മ: $childMotherName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 8.5, color: Color(0xFF1B5E20), fontWeight: FontWeight.bold),
            ),
          ],
          if (lineageNote != null && lineageNote.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
              lineageNote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 8, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
            ),
          ],

          // കസ്റ്റം ബന്ധുത്വ ബാഡ്ജ്
          if (customKinshipBadge != null && customKinshipBadge!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8E9),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.green.shade300, width: 0.6),
              ),
              child: Text(
                customKinshipBadge!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 7.5, color: Color(0xFF1B5E20), fontWeight: FontWeight.bold),
              ),
            ),
          ],

          // ✏️ തിരുത്തൽ ബട്ടൺ (Provided callback, disabled for external viewers)
          if (onEdit != null && !isExternalViewer) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: isCustodianEditable ? const Color(0xFF37474F) : const Color(0xFF0F1E36),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCustodianEditable ? Icons.admin_panel_settings_outlined : Icons.edit,
                      size: 10,
                      color: isCustodianEditable ? const Color(0xFFECEFF1) : const Color(0xFFF7D070),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        isCustodianEditable ? 'കസ്റ്റോഡിയൻ' : 'തിരുത്തുക',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: isCustodianEditable ? const Color(0xFFECEFF1) : const Color(0xFFF7D070),
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // 🌿 കുടുംബ ശാഖ കാണുക (Explore Branch Button)
          if (onExploreBranch != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F1E36),
                  foregroundColor: const Color(0xFFF7D070),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  minimumSize: const Size(double.infinity, 26),
                  elevation: 0,
                ),
                onPressed: onExploreBranch,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.account_tree_outlined, size: 10, color: Color(0xFFF7D070)),
                    SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        'ശാഖ കാണുക (Explore)',
                        style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
