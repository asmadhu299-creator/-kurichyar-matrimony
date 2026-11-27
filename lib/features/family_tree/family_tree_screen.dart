import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/widgets/kinship_picker_sheet.dart';
import '../clan_feed/tharavadu_list.dart';
import 'realtime_family_tree_screen.dart';

export '../../core/services/kinship_helper.dart';
export '../../core/widgets/kinship_picker_sheet.dart';
export '../../core/widgets/photo_options_sheet.dart';
export 'realtime_family_tree_screen.dart';
export 'admin_quick_tharavadu_linker.dart';
export 'user_family_tree_registration_screen.dart';

// ഫാമിലി മെമ്പർ മോഡൽ
class FamilyMember {
  String name;
  String role; 
  String tharavadu;
  String gender;
  String roleKey; 
  String? imageUrl;
  String? imagePath;
  String? fatherTharavadu;
  String? phone;
  String? relationshipTitle;
  bool isDeceased;
  String? motherType; 
  int? birthYear;

  String get callingTitle => relationshipTitle ?? role;
  set callingTitle(String val) {
    relationshipTitle = val;
  }

  /// ഓരോരുത്തരുടെയും കാഴ്ചപ്പാടിലും പ്രായം നോക്കിയും കൃത്യമായ വിളിപ്പേര് നൽകുന്ന രീതി
  String get displayTitle {
    String currentTitle = relationshipTitle?.isNotEmpty == true ? relationshipTitle! : role;
    
    // 1. ഭർത്താവ് എന്ന് വരുന്നിടത്ത് 'ഭർത്താവ് / ചേട്ടൻ' എന്ന് കാണിക്കാൻ
    if (currentTitle == 'ഭർത്താവ്' || (roleKey == 'spouse' && gender == 'male' && (currentTitle == 'ഭർത്താവ്' || currentTitle == 'spouse'))) {
      currentTitle = 'ഭർത്താവ് / ചേട്ടൻ';
    } 
    // 2. ആങ്ങള / സഹോദരൻ എന്ന് വരുന്നിടത്ത് കാഴ്ചപ്പാടിനനുസരിച്ചുള്ള വിളിപ്പേര്
    else if (roleKey == 'sibling' && gender == 'male' && (currentTitle == 'സഹോദരൻ' || currentTitle == 'ആങ്ങള')) {
      currentTitle = 'ആങ്ങള / ചേട്ടൻ';
    }

    // മരിച്ചുപോയിട്ടുണ്ടെങ്കിൽ മാത്രം 'പരേതനായ / പരേതയായ' എന്ന് ചേർക്കുന്നു
    if (isDeceased) {
      if (gender == 'female' || roleKey == 'mother' || roleKey == 'sibling_female') {
        return 'പരേതയായ $currentTitle';
      } else {
        return 'പരേതനായ $currentTitle';
      }
    }
    
    return currentTitle;
  }

  FamilyMember({
    required this.name,
    String? role,
    required this.tharavadu,
    String? gender,
    this.imageUrl,
    this.imagePath,
    this.fatherTharavadu,
    this.phone,
    String? relationshipTitle,
    String? callingTitle,
    String? roleKey,
    this.isDeceased = false,
    this.motherType,
    this.birthYear,
  })  : role = role ?? callingTitle ?? 'അംഗം',
        roleKey = roleKey ?? _determineRoleKey(role, callingTitle),
        gender = gender ?? _determineGender(roleKey ?? _determineRoleKey(role, callingTitle), role),
        relationshipTitle = relationshipTitle ?? callingTitle;

  // റോൾ കീ കൃത്യമായി കണ്ടെത്താനുള്ള ഹെൽപ്പർ ഫങ്ഷൻ
  static String _determineRoleKey(String? role, String? callingTitle) {
    final text = '${role ?? ''} ${callingTitle ?? ''}'.toLowerCase();
    if (text.contains('ഇളയമ്മ') || text.contains('രണ്ടാം ഭാര്യ') || text.contains('രണ്ടാം അമ്മ') || text.contains('step_mother') || text.contains('stepmother')) {
      return 'step_mother';
    } else if (text.contains('അച്ഛൻ') || text.contains('പിതാവ്') || text.contains('father')) {
      return 'father';
    } else if (text.contains('അമ്മ') || text.contains('മാതാവ്') || text.contains('mother')) {
      return 'mother';
    } else if (text.contains('ഞാൻ') || text.contains('self')) {
      return 'self';
    } else if (text.contains('ഭാര്യ') || text.contains('ഭർത്താവ്') || text.contains('ചേട്ടൻ') || text.contains('പങ്കാളി') || text.contains('spouse')) {
      return 'spouse';
    } else if (text.contains('മക്കൾ') || text.contains('മകൻ') || text.contains('മകൾ') || text.contains('child')) {
      return 'child';
    } else if (text.contains('അളിയൻ') || text.contains('നാത്തൂൻ') || text.contains('in_law')) {
      return 'in_law';
    } else if (text.contains('പെങ്ങൾ') || text.contains('സഹോദരി') || text.contains('ആങ്ങള') || text.contains('സഹോദരൻ') || text.contains('അണ്ണൻ') || text.contains('അനിയൻ')) {
      return 'sibling';
    }
    return 'other';
  }

  // ജെൻഡർ കൃത്യമായി നിർണ്ണയിക്കാനുള്ള ഹെൽപ്പർ ഫങ്ഷൻ
  static String _determineGender(String roleKey, String? role) {
    if (roleKey == 'mother' || roleKey == 'spouse' || roleKey == 'sibling_female' || (role != null && (role.contains('അമ്മ') || role.contains('ഭാര്യ') || role.contains('മകൾ') || role.contains('പെങ്ങൾ') || role.contains('നാത്തൂൻ')))) {
      return 'female';
    }
    return 'male';
  }

  factory FamilyMember.fromJson(Map<String, dynamic> json, {String role = 'അംഗം'}) {
    return FamilyMember(
      name: json['name']?.toString() ?? '',
      role: json['role']?.toString() ?? role,
      tharavadu: json['tharavadu']?.toString() ?? '',
      gender: json['gender']?.toString(),
      roleKey: json['role_key']?.toString() ?? json['roleKey']?.toString(),
      imageUrl: json['imageUrl']?.toString() ?? json['image_url']?.toString(),
      imagePath: json['imagePath']?.toString() ?? json['image_path']?.toString(),
      fatherTharavadu:
          json['father_tharavadu']?.toString() ?? json['fatherTharavadu']?.toString(),
      phone: json['phone']?.toString(),
      relationshipTitle: json['relationshipTitle']?.toString() ?? json['callingTitle']?.toString() ?? json['relationship_title']?.toString(),
      isDeceased: json['isDeceased'] == true ||
          json['is_deceased'] == true ||
          json['deceased'] == true,
      motherType: (json['mother_type'] ?? json['motherType'])?.toString(),
      birthYear: json['birth_year'] != null ? int.tryParse(json['birth_year'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'role': role,
      'tharavadu': tharavadu,
      'gender': gender,
      'role_key': roleKey,
      'image_url': imageUrl ?? imagePath,
      'father_tharavadu': fatherTharavadu,
      'phone': phone,
      'relationship_title': relationshipTitle,
      'calling_title': callingTitle,
      'is_deceased': isDeceased,
      'isDeceased': isDeceased,
      'mother_type': motherType,
      'motherType': motherType,
      'birth_year': birthYear,
    };
  }
}

/// 👥 കുടുംബാംഗ റോ വിഡ്ജറ്റ് (Family Member Row)
class FamilyMemberRow extends StatelessWidget {
  final String name;
  final String roleTitle;
  final String? photoUrl;
  final VoidCallback? onTap;
  final Widget? trailing;

  const FamilyMemberRow({
    super.key,
    required this.name,
    required this.roleTitle,
    this.photoUrl,
    this.onTap,
    this.trailing,
  });

  factory FamilyMemberRow.fromMember({
    Key? key,
    required FamilyMember member,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return FamilyMemberRow(
      key: key,
      name: member.name,
      roleTitle: member.displayTitle, // ✅ കാഴ്ചപ്പാടിലുള്ള വിളിപ്പേര് ഇവിടെ കൃത്യമായി വരുന്നു
      photoUrl: member.imageUrl ?? member.imagePath,
      onTap: onTap,
      trailing: trailing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: const Color(0xFF0F1E36).withValues(alpha: 0.1),
          backgroundImage: (photoUrl != null && photoUrl!.isNotEmpty)
              ? NetworkImage(photoUrl!)
              : null,
          child: (photoUrl == null || photoUrl!.isEmpty)
              ? const Icon(Icons.person, size: 16, color: Color(0xFF0F1E36))
              : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              Text(
                roleTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: content,
        ),
      );
    }

    return content;
  }
}

// തറവാട് തിരഞ്ഞെടുക്കുന്നതിനും അഡ്മിൻ അപ്പ്രൂവലിനായി അയക്കുന്നതിനുമുള്ള ഡയലോഗ് വിഡ്ജറ്റ്
class TharavaduSelectionDialog extends StatefulWidget {
  final String userId;
  final String userName;
  final String currentTharavadu;
  final List<String> availableTharavadus; // ആ 57 തറവാടുകളുടെ ലിസ്റ്റ്

  const TharavaduSelectionDialog({
    super.key,
    required this.userId,
    required this.userName,
    required this.currentTharavadu,
    required this.availableTharavadus,
  });

  @override
  State<TharavaduSelectionDialog> createState() => _TharavaduSelectionDialogState();
}

class _TharavaduSelectionDialogState extends State<TharavaduSelectionDialog> {
  late String selectedTharavadu;

  @override
  void initState() {
    super.initState();
    selectedTharavadu = widget.currentTharavadu;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('തറവാട് തിരഞ്ഞെടുക്കുക'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'പഴയതോ പുതിയതോ ആയ തറവാടുകളുടെ ലിസ്റ്റിൽ നിന്ന് തിരഞ്ഞെടുക്കുക. മാറ്റങ്ങൾ അഡ്മിൻ അപ്പ്രൂവലിന് ശേഷം മാത്രമേ ബാധകമാകൂ.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<String>>(
              stream: TharavaduService.staticLiveNamesStream,
              initialData: widget.availableTharavadus.isNotEmpty
                  ? widget.availableTharavadus
                  : TharavaduService.tharavaduNames,
              builder: (context, snapshot) {
                final list = snapshot.data ??
                    (widget.availableTharavadus.isNotEmpty
                        ? widget.availableTharavadus
                        : TharavaduService.tharavaduNames);
                final seen = <String>{};
                final sanitizedList = list.where((t) => t.trim().isNotEmpty && seen.add(t.trim())).toList();
                final clean = selectedTharavadu.trim();
                final currentSelection = sanitizedList.contains(selectedTharavadu)
                    ? selectedTharavadu
                    : sanitizedList.cast<String?>().firstWhere(
                        (t) => t?.trim().toLowerCase() == clean.toLowerCase(),
                        orElse: () => null,
                      );
                return DropdownButtonFormField<String>(
                  key: ValueKey('ft_tharavadu_${currentSelection ?? "none"}_${sanitizedList.length}_${sanitizedList.hashCode}'),
                  initialValue: currentSelection,
                  isExpanded: true,
                  hint: const Text('തറവാട് തിരഞ്ഞെടുക്കുക'),
                  items: sanitizedList.map((tharavadu) {
                    return DropdownMenuItem(
                      value: tharavadu,
                      child: Text(
                        tharavadu,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        selectedTharavadu = val;
                      });
                    }
                  },
                );
              },
            ),
          ],
        ),
      ),
    ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('റദ്ദാക്കുക'),
        ),
        ElevatedButton(
          onPressed: () async {
            // അഡ്മിൻ അപ്പ്രൂവലിനായി റിക്വസ്റ്റ് ഫയർബേസിലേക്ക് അയക്കുന്നു
            await FirebaseFirestore.instance.collection('family_change_requests').add({
              'user_id': widget.userId,
              'userId': widget.userId,
              'user_name': widget.userName,
              'userName': widget.userName,
              'request_type': 'tharavadu_change',
              'field_name': 'tharavadu',
              'old_value': widget.currentTharavadu,
              'oldValue': widget.currentTharavadu,
              'new_value': selectedTharavadu,
              'newValue': selectedTharavadu,
              'new_tharavadu': selectedTharavadu,
              'status': 'pending',
              'timestamp': FieldValue.serverTimestamp(),
              'created_at': FieldValue.serverTimestamp(),
            });

            if (context.mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('തറവാട് മാറ്റാനുള്ള അപേക്ഷ അഡ്മിന് അയച്ചു!')),
              );
            }
          },
          child: const Text('അപേക്ഷ സമർപ്പിക്കുക'),
        ),
      ],
    );
  }
}

// തറവാട് മാറ്റ അപേക്ഷ മോഡൽ
class TharavaduChangeRequest {
  final String userId;
  final String userName;
  final String targetMember;
  final String requestType;
  final String oldValue;
  final String newValue;
  final String status;
  final String timestamp;

  TharavaduChangeRequest({
    required this.userId,
    required this.userName,
    required this.targetMember,
    this.requestType = 'tharavadu_change',
    required this.oldValue,
    required this.newValue,
    this.status = 'pending',
    String? timestamp,
  }) : timestamp = timestamp ?? DateTime.now().toIso8601String();

  factory TharavaduChangeRequest.fromJson(Map<String, dynamic> json) {
    return TharavaduChangeRequest(
      userId: json['user_id']?.toString() ?? '',
      userName: json['user_name']?.toString() ?? '',
      targetMember: json['target_member']?.toString() ?? 'ഞാൻ',
      requestType: json['request_type']?.toString() ?? 'tharavadu_change',
      oldValue: json['old_value']?.toString() ?? '',
      newValue: json['new_value']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      timestamp: json['timestamp']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'user_name': userName,
      'target_member': targetMember,
      'request_type': requestType,
      'old_value': oldValue,
      'new_value': newValue,
      'status': status,
      'timestamp': timestamp,
    };
  }
}

Future<void> submitChangeRequestFirebase({
  required String userId,
  required String userName,
  required String targetMember,
  required String oldValue,
  required String newValue,
}) async {
  final firestore = FirebaseFirestore.instance;

  await firestore.collection('family_change_requests').add({
    'user_id': userId,
    'userId': userId,
    'user_name': userName,
    'userName': userName,
    'target_member': targetMember,
    'role_key': targetMember,
    'request_type': 'tharavadu_change',
    'field_name': 'tharavadu',
    'old_value': oldValue,
    'oldValue': oldValue,
    'new_value': newValue,
    'newValue': newValue,
    'new_tharavadu': newValue,
    'status': 'pending',
    'timestamp': FieldValue.serverTimestamp(),
    'created_at': FieldValue.serverTimestamp(),
  });
}

Future<void> updateFamilyTreeMemberData({
  required String userId,
  required String memberRoleKey,
  required Map<String, dynamic> memberData,
}) async {
  await FirebaseFirestore.instance
      .collection('users')
      .doc(userId)
      .collection('family_tree')
      .doc('tree_data')
      .set({
        memberRoleKey: memberData,
      }, SetOptions(merge: true));
}

Future<void> approveMotherTharavaduChange({
  required String requestId,
  required String motherUserId,
  required String newTharavaduName,
}) async {
  if (motherUserId.isEmpty) return;
  final firestore = FirebaseFirestore.instance;
  final batch = firestore.batch();

  final motherDocRef = firestore.collection('users').doc(motherUserId);
  batch.set(motherDocRef, {
    'tharavadu': newTharavaduName,
    'clan': newTharavaduName,
  }, SetOptions(merge: true));

  final motherTreeRef = motherDocRef.collection('family_tree').doc('tree_data');
  batch.set(motherTreeRef, {
    'self': {'tharavadu': newTharavaduName},
    'mother': {'tharavadu': newTharavaduName},
  }, SetOptions(merge: true));

  final childrenQuery = await firestore
      .collection('users')
      .where('mother_id', isEqualTo: motherUserId)
      .get();

  for (var childDoc in childrenQuery.docs) {
    batch.set(childDoc.reference, {
      'tharavadu': newTharavaduName,
      'clan': newTharavaduName,
    }, SetOptions(merge: true));

    final childTreeRef = childDoc.reference.collection('family_tree').doc('tree_data');
    batch.set(childTreeRef, {
      'self': {'tharavadu': newTharavaduName},
      'mother': {'tharavadu': newTharavaduName},
    }, SetOptions(merge: true));
  }

  final requestRef = firestore.collection('family_change_requests').doc(requestId);
  batch.set(requestRef, {
    'status': 'approved',
    'approved_at': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  await batch.commit();
}

/// അഡ്മിൻ അപ്പ്രൂവൽ ലഭിച്ചുകഴിഞ്ഞാൽ അമ്മയ്ക്കും എല്ലാ മക്കൾക്കും തറവാട് ലിങ്ക് ചെയ്യുന്ന ഫങ്ഷൻ
Future<void> approveTharavaduChangeByAdmin({
  required String requestId,
  required String motherUserId,
  required String newTharavaduName,
}) => approveMotherTharavaduChange(
  requestId: requestId,
  motherUserId: motherUserId,
  newTharavaduName: newTharavaduName,
);

Future<void> approveFamilyChangeRequest({
  required String userId,
  required String memberRoleKey,
  required Map<String, dynamic> newApprovedData,
  String? requestId,
}) async {
  final firestore = FirebaseFirestore.instance;

  if (memberRoleKey == 'mother' &&
      newApprovedData['tharavadu'] != null &&
      requestId != null &&
      requestId.isNotEmpty) {
    await approveMotherTharavaduChange(
      requestId: requestId,
      motherUserId: userId,
      newTharavaduName: newApprovedData['tharavadu'].toString(),
    );
    return;
  }

  await firestore
      .collection('users')
      .doc(userId)
      .collection('family_tree')
      .doc('tree_data')
      .set({
        memberRoleKey: newApprovedData,
      }, SetOptions(merge: true));

  if (requestId != null && requestId.isNotEmpty) {
    await firestore.collection('family_change_requests').doc(requestId).update({
      'status': 'approved',
      'approved_at': FieldValue.serverTimestamp(),
    });
  }
}

Future<void> rejectFamilyChangeRequest({
  required String requestId,
  String? rejectionReason,
}) async {
  final firestore = FirebaseFirestore.instance;
  await firestore.collection('family_change_requests').doc(requestId).update({
    'status': 'rejected',
    'rejection_reason': rejectionReason,
    'rejected_at': FieldValue.serverTimestamp(),
  });
}

void showKinshipResultDialog({
  required BuildContext context,
  required String personName,
  required String relationLineage,
  required String callingTitle,
  String? tharavadu,
  VoidCallback? onAddToTree,
}) {
  String currentTitle = callingTitle;

  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        backgroundColor: const Color(0xFFFDFBF7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFD4AF37), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 36,
              backgroundColor: Color(0xFF0F1E36),
              child: Icon(
                Icons.person,
                color: Color(0xFFF7D070),
                size: 42,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              personName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F1E36),
              ),
            ),
            if (tharavadu != null) ...[
              const SizedBox(height: 4),
              Text(
                'തറവാട്: $tharavadu',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.brown.shade600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Divider(thickness: 1, color: Color(0xFFEADBBE)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EAD8),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hub_outlined, size: 16, color: Colors.brown.shade800),
                  const SizedBox(width: 6),
                  Text(
                    relationLineage,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.brown.shade900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                KinshipPickerSheet.show(
                  context: context,
                  currentSelected: currentTitle,
                  onSelect: (selectedTitle) {
                    setDialogState(() {
                      currentTitle = selectedTitle;
                    });
                  },
                );
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F1E36), Color(0xFF1B3A6B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'വിളിക്കേണ്ട ബന്ധം (മാറ്റാൻ ടാപ്പ് ചെയ്യുക)',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFE2D6C5),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.touch_app, size: 13, color: Color(0xFFF7D070)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currentTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFF7D070),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ],
          ),
        ),
        actions: [
          if (onAddToTree != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                onAddToTree();
              },
              child: const Text(
                'വൃക്ഷത്തിലേക്ക് ചേർക്കുക',
                style: TextStyle(color: Color(0xFF8C6D32), fontWeight: FontWeight.bold),
              ),
            ),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'ശരി',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F1E36),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void showRelationshipResult({
  required BuildContext context,
  required String otherName,
  required String otherTharavadu,
  required String relationshipTitle,
  VoidCallback? onAddToTree,
}) {
  showKinshipResultDialog(
    context: context,
    personName: otherName,
    relationLineage: 'കുടുംബബന്ധം',
    callingTitle: relationshipTitle,
    tharavadu: otherTharavadu,
    onAddToTree: onAddToTree,
  );
}

@Deprecated('Use RealtimeFamilyTreeScreen as the single authoritative hub')
class FamilyTreeScreen extends StatelessWidget {
  final bool isRegistered;
  final List<FamilyMember>? parents;
  final List<FamilyMember>? userAndSpouse;
  final List<FamilyMember>? children;
  final String? currentUserRole;
  final bool isMotherAccount;

  const FamilyTreeScreen({
    super.key,
    this.isRegistered = true,
    this.parents,
    this.userAndSpouse,
    this.children,
    this.currentUserRole,
    this.isMotherAccount = false,
  });

  @override
  Widget build(BuildContext context) {
    return const RealtimeFamilyTreeScreen();
  }
}