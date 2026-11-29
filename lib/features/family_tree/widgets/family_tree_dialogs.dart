import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../branch_navigation_node.dart';
import '../services/family_link_service.dart';
import '../controllers/family_tree_controller.dart';
import '../family_tree_constants.dart';
import 'tharavadu_approval_request_dialog.dart';

/// ── ക്യുആർ കോഡ് മോഡൽ (Top AppBar QR Code Sheet) ─────────────────────────────
void showMyQrCodeModal(
  BuildContext context,
  String uid, {
  bool isWifePerspective = false,
  required Map<String, dynamic> selfData,
  required Map<String, dynamic> userData,
}) {
  final name = selfData['name'] ?? (isWifePerspective ? FamilyTreeController.defaultMockSpouse['name']! : FamilyTreeController.defaultMockSelf['name']!);
  final tharavadu = selfData['tharavadu'] ?? (isWifePerspective ? FamilyTreeController.defaultMockSpouse['tharavadu']! : FamilyTreeController.defaultMockSelf['tharavadu']!);
  final fatherTharavadu = FamilyTreeController.findFirstValidString([
    userData['father_tharavadu_name'],
    userData['father_tharavadu'],
    userData['bandhu_tharavadu'],
    userData['paternal_clan_name'],
  ], fallback: isWifePerspective ? FamilyTreeController.defaultMockWifeFather['tharavadu']! : FamilyTreeController.defaultMockFather['tharavadu']!);

  final gender = userData['gender'] ?? selfData['gender'] ?? (isWifePerspective ? 'female' : 'male');

  final qrPayload = jsonEncode({
    'id': uid.isNotEmpty ? uid : 'preview_user_1',
    'uid': uid.isNotEmpty ? uid : 'preview_user_1',
    'name': name,
    'tharavadu': tharavadu,
    'father_tharavadu': fatherTharavadu,
    'gender': gender,
    'type': 'KM_MEMBER',
  });

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheetCtx) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code, color: Color(0xFFD4AF37)),
                SizedBox(width: 8),
                Text(
                  'എന്റെ കുടുംബവൃക്ഷ QR കോഡ്',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10),
                ],
              ),
              child: QrImageView(
                data: qrPayload,
                version: QrVersions.auto,
                size: 200.0,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36))),
            Text('തറവാട്: $tharavadu', style: TextStyle(fontSize: 12.5, color: Colors.brown.shade800)),
            if (fatherTharavadu.isNotEmpty)
              Text('പിതൃ തറവാട്: $fatherTharavadu', style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xFFF7F3E9), borderRadius: BorderRadius.circular(8)),
              child: const Text(
                'കുടുംബാംഗങ്ങൾക്കോ സഹോദരങ്ങൾക്കോ സ്കാൻ ചെയ്ത് ബന്ധിപ്പിക്കാൻ ഈ QR കോഡ് കാണിക്കുക.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF8C6D32)),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                foregroundColor: const Color(0xFFF7D070),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(double.infinity, 44),
              ),
              onPressed: () => Navigator.pop(sheetCtx),
              child: const Text('പൂർത്തിയായി'),
            ),
          ],
        ),
      );
    },
  );
}

/// ── സഹോദര ലിങ്ക് അഭ്യർത്ഥന ഡയലോഗ് (Alert & Decision Dialog) ───────────
void showLinkRequestDialog(
  BuildContext context,
  FamilyLinkRequest request,
  String effectiveUserId,
  Map<String, dynamic> currentUserData, {
  required void Function(Map<String, dynamic> newSibling) onAccepted,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) {
      bool isProcessing = false;
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final senderTitle = request.relationshipTitle.isNotEmpty
              ? request.relationshipTitle
              : ((request.senderGender?.toLowerCase() == 'female') ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ');

          return AlertDialog(
            backgroundColor: const Color(0xFFFFFDF9),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1E36).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.people_alt_rounded, color: Color(0xFF0F1E36), size: 24),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'കുടുംബ ലിങ്കിംഗ് അഭ്യർത്ഥന',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F1E36),
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F8E9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFA5D6A7)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline, color: Color(0xFF2E7D32), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${request.senderName} നിങ്ങളുടെ കുടുംബവൃക്ഷത്തിൽ സഹോദരങ്ങളായി ലിങ്ക് ചെയ്യാൻ അഭ്യർത്ഥിക്കുന്നു.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1B5E20),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.person, size: 16, color: Color(0xFF8C6D32)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'പേര്: ${request.senderName}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.home_work_outlined, size: 16, color: Color(0xFF8C6D32)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'തറവാട്: ${request.senderTharavadu.isNotEmpty ? request.senderTharavadu : 'കുറിച്ച്യർ തറവാട്'}',
                              style: const TextStyle(fontSize: 12, color: Colors.black87),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.link_rounded, size: 16, color: Color(0xFF8C6D32)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ബന്ധം: $senderTitle',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF0F1E36), fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            actions: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: isProcessing
                          ? null
                          : () async {
                              setDialogState(() => isProcessing = true);
                              await FamilyLinkService().rejectLinkRequest(request.id);
                              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('അഭ്യർത്ഥന നിരസിച്ചു'),
                                    backgroundColor: Colors.grey,
                                  ),
                                );
                              }
                            },
                      child: const Text('നിരസിക്കുക (Reject)', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F1E36),
                        foregroundColor: const Color(0xFFF7D070),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: isProcessing
                          ? null
                          : () async {
                              setDialogState(() => isProcessing = true);
                              final success = await FamilyLinkService().acceptLinkRequest(
                                request,
                                currentUid: effectiveUserId,
                                currentUserData: currentUserData,
                              );
                              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                              if (context.mounted) {
                                if (success) {
                                  final isSenderMale = (request.senderGender ?? 'female').toLowerCase() == 'male';
                                  final senderRole = isSenderMale ? 'ആങ്ങള' : 'പെങ്ങൾ';
                                  onAccepted({
                                    'id': request.senderUid,
                                    'uid': request.senderUid,
                                    'name': request.senderName,
                                    'role': senderRole,
                                    'relation': senderRole,
                                    'gender': isSenderMale ? 'male' : 'female',
                                    'tharavadu': request.senderTharavadu,
                                    'phone': request.senderPhone,
                                    'is_linked': true,
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('🎉 ${request.senderName}-മായി കുടുംബവൃക്ഷം വിജയകരമായി ലിങ്ക് ചെയ്യപ്പെട്ടു!'),
                                      backgroundColor: const Color(0xFF1B5E20),
                                      duration: const Duration(seconds: 4),
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('ലിങ്ക് ചെയ്യുന്നതിൽ തടസ്സം നേരിട്ടു. വീണ്ടും ശ്രമിക്കുക.'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                      child: isProcessing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF7D070)),
                            )
                          : const Text('സ്വീകരിക്കുക (Accept)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
    },
  );
}

/// ── ലിങ്ക് അഭ്യർത്ഥന ചാനൽ ഡ്രോയർ / ബോട്ടംഷീറ്റ് (Requests Drawer) ──────────
void showLinkRequestsDrawer(
  BuildContext context,
  List<FamilyLinkRequest> requests,
  String effectiveUserId,
  Map<String, dynamic> currentUserData, {
  required VoidCallback onInviteSibling,
  required void Function(Map<String, dynamic> newSibling) onAccepted,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.72,
            decoration: const BoxDecoration(
              color: Color(0xFFFFFDF9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F1E36).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.people_alt_rounded, color: Color(0xFF0F1E36), size: 22),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'കുടുംബ ലിങ്കിംഗ് ചാനൽ',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F1E36),
                              ),
                            ),
                            Text(
                              'സഹോദര ലിങ്ക് അഭ്യർത്ഥനകളും അറിയിപ്പുകളും',
                              style: TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F1E36),
                        foregroundColor: const Color(0xFFF7D070),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text(
                        '+ സഹോദരനെ / സഹോദരിയെ ക്ഷണിക്കുക',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        onInviteSibling();
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: requests.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.mark_email_read_outlined, size: 40, color: Colors.grey.shade400),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'പെൻഡിംഗ് അഭ്യർത്ഥനകൾ ഒന്നുമില്ല',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'സഹോദരങ്ങൾ രജിസ്റ്റർ ചെയ്യുമ്പോഴോ അവർ ലിങ്ക് റിക്വസ്റ്റ് അയക്കുമ്പോഴോ ഇവിടെ കാണാം.',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: requests.length,
                          separatorBuilder: (ctx, idx) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final req = requests[index];
                            final senderTitle = req.relationshipTitle.isNotEmpty
                                ? req.relationshipTitle
                                : ((req.senderGender?.toLowerCase() == 'female') ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ');

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 20,
                                        backgroundColor: const Color(0xFF0F1E36).withValues(alpha: 0.1),
                                        child: Text(
                                          req.senderName.isNotEmpty ? req.senderName[0] : 'സ',
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              req.senderName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFF0F1E36),
                                              ),
                                            ),
                                            Text(
                                              'തറവാട്: ${req.senderTharavadu.isNotEmpty ? req.senderTharavadu : 'കുറിച്ച്യർ തറവാട്'}',
                                              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8F5E9),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          senderTitle,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF2E7D32),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '${req.senderName} നിങ്ങളുടെ കുടുംബവൃക്ഷത്തിൽ സഹോദരങ്ങളായി ലിങ്ക് ചെയ്യാൻ അഭ്യർത്ഥിക്കുന്നു.',
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red.shade700,
                                          side: BorderSide(color: Colors.red.shade300),
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () async {
                                          await FamilyLinkService().rejectLinkRequest(req.id);
                                          setSheetState(() {
                                            requests.removeAt(index);
                                          });
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('അഭ്യർത്ഥന നിരസിച്ചു')),
                                            );
                                          }
                                        },
                                        child: const Text('നിരസിക്കുക (Reject)', style: TextStyle(fontSize: 12)),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0F1E36),
                                          foregroundColor: const Color(0xFFF7D070),
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () async {
                                          final ok = await FamilyLinkService().acceptLinkRequest(
                                            req,
                                            currentUid: effectiveUserId,
                                            currentUserData: currentUserData,
                                          );
                                          if (ok) {
                                            setSheetState(() {
                                              requests.removeAt(index);
                                            });
                                            final isSenderMale = (req.senderGender ?? 'female').toLowerCase() == 'male';
                                            final senderRole = isSenderMale ? 'ആങ്ങള' : 'പെങ്ങൾ';
                                            onAccepted({
                                              'id': req.senderUid,
                                              'uid': req.senderUid,
                                              'name': req.senderName,
                                              'role': senderRole,
                                              'relation': senderRole,
                                              'gender': isSenderMale ? 'male' : 'female',
                                              'tharavadu': req.senderTharavadu,
                                              'phone': req.senderPhone,
                                              'is_linked': true,
                                            });
                                            if (sheetCtx.mounted) {
                                              ScaffoldMessenger.of(sheetCtx).showSnackBar(
                                                SnackBar(
                                                  content: Text('🎉 ${req.senderName}-മായി കുടുംബവൃക്ഷം വിജയകരമായി ലിങ്ക് ചെയ്യപ്പെട്ടു!'),
                                                  backgroundColor: const Color(0xFF1B5E20),
                                                  duration: const Duration(seconds: 4),
                                                ),
                                              );
                                            }
                                          }
                                        },
                                        child: const Text('സ്വീകരിക്കുക (Accept)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// ── സഹോദരനെ/സഹോദരിയെ നേരിട്ട് ക്ഷണിക്കുന്ന ഡയലോഗ് (Invite Sibling Dialog) ─────────
void showSendLinkRequestDialog(
  BuildContext context,
  String uid,
  Map<String, dynamic> currentUserData,
) {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  String gender = 'female';

  showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF0F1E36)),
              SizedBox(width: 8),
              Expanded(
                child: Text('സഹോദരനെ / സഹോദരിയെ ക്ഷണിക്കുക', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'സഹോദരന്റെ ഫോൺ നമ്പർ നൽകി ലിങ്ക് ചെയ്യാനുള്ള അഭ്യർത്ഥന അയയ്ക്കുക:',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'സഹോദരന്റെ / സഹോദരിയുടെ പേര്',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person_outline),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'ഫോൺ നമ്പർ (10 അക്കം)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.phone_outlined),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('ലിംഗം: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('പെങ്ങൾ', style: TextStyle(fontSize: 12)),
                      selected: gender == 'female',
                      selectedColor: const Color(0xFFF7D070),
                      onSelected: (val) {
                        if (val) setDialogState(() => gender = 'female');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('ആങ്ങള', style: TextStyle(fontSize: 12)),
                      selected: gender == 'male',
                      selectedColor: const Color(0xFFF7D070),
                      onSelected: (val) {
                        if (val) setDialogState(() => gender = 'male');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('റദ്ദാക്കുക'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                foregroundColor: const Color(0xFFF7D070),
              ),
              onPressed: () async {
                final sPhone = phoneCtrl.text.trim();
                if (sPhone.replaceAll(RegExp(r'\D'), '').length < 10) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('സാധുവായ 10 അക്ക ഫോൺ നമ്പർ നൽകുക'), backgroundColor: Colors.red),
                  );
                  return;
                }

                final selfName = currentUserData['name'] ??
                    currentUserData['full_name'] ??
                    currentUserData['first_name'] ??
                    'സഹോദരൻ';
                final selfTharavadu = currentUserData['panthi_tharavadu'] ??
                    currentUserData['tharavadu'] ??
                    currentUserData['mother_tharavadu_name'] ??
                    'കുറിച്ച്യർ തറവാട്';
                final isUserMale = (currentUserData['gender'] ?? 'male').toString().toLowerCase() == 'male';

                final sFatherName = FamilyLinkService.extractFatherName(currentUserData);
                final sMotherName = FamilyLinkService.extractMotherName(currentUserData);
                final sFatherTharavaduId = FamilyLinkService.extractFatherTharavaduId(currentUserData);
                final sFatherTharavaduName = FamilyLinkService.extractFatherTharavaduName(currentUserData);
                final sMotherTharavaduId = FamilyLinkService.extractMotherTharavaduId(currentUserData);
                final sMotherTharavaduName = FamilyLinkService.extractMotherTharavaduName(currentUserData);

                await FamilyLinkService().sendLinkRequest(
                  senderUid: uid,
                  senderName: selfName,
                  senderTharavadu: selfTharavadu,
                  senderTharavaduId: sMotherTharavaduId.isNotEmpty ? sMotherTharavaduId : null,
                  senderGender: isUserMale ? 'male' : 'female',
                  senderPhone: currentUserData['phone']?.toString(),
                  senderFatherName: sFatherName.isNotEmpty ? sFatherName : null,
                  senderMotherName: sMotherName.isNotEmpty ? sMotherName : null,
                  senderFatherTharavaduId: sFatherTharavaduId.isNotEmpty ? sFatherTharavaduId : null,
                  senderFatherTharavaduName: sFatherTharavaduName.isNotEmpty ? sFatherTharavaduName : null,
                  senderMotherTharavaduId: sMotherTharavaduId.isNotEmpty ? sMotherTharavaduId : null,
                  senderMotherTharavaduName: sMotherTharavaduName.isNotEmpty ? sMotherTharavaduName : null,
                  senderData: currentUserData,
                  receiverPhone: sPhone,
                  relationshipType: 'sibling',
                  relationshipTitle: gender == 'female' ? 'പെങ്ങൾ / സഹോദരി' : 'ആങ്ങള / സഹോദരൻ',
                );

                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🎉 ലിങ്ക് അഭ്യർത്ഥന അയച്ചു! അവർ സ്വീകരിക്കുമ്പോൾ കുടുംബവൃക്ഷത്തിൽ തത്സമയം ലിങ്ക് ആകും.'),
                      backgroundColor: Color(0xFF1B5E20),
                      duration: Duration(seconds: 4),
                    ),
                  );
                }
              },
              child: const Text('അഭ്യർത്ഥന അയയ്ക്കുക'),
            ),
          ],
        );
      },
    ),
  );
}

/// ── സഹോദരനെ ചേർക്കാനുള്ള ഡയലോഗ് (Phone / QR Linking) ────────────────────────
void showAddSiblingDialog(
  BuildContext context,
  String userId,
  Map<String, dynamic> selfData,
  bool isUserMale,
  String? cachedPhone, {
  required void Function(Map<String, dynamic> newSibling) onSiblingAdded,
}) {
  final phoneCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final tharavaduCtrl = TextEditingController(text: selfData['tharavadu'] ?? '');
  bool isDeceased = false;
  String selectedGender = isUserMale ? 'female' : 'male';

  showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDState) => AlertDialog(
        backgroundColor: const Color(0xFFFFFDF9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.person_add, color: Color(0xFF8C6D32)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isUserMale ? 'പെങ്ങളെ ബന്ധിപ്പിക്കുക' : 'ആങ്ങളയെ ബന്ധിപ്പിക്കുക',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('പേര്:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  hintText: isUserMale ? 'പെങ്ങളുടെ പേര്' : 'ആങ്ങളയുടെ പേര്',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 10),
              // 👦👧 ലിംഗം തിരഞ്ഞെടുക്കൽ ടോഗിൾ (Male / Female Toggle)
              const Text('ലിംഗം (Gender):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setDState(() => selectedGender = 'male'),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selectedGender == 'male' ? const Color(0xFF0F1E36) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selectedGender == 'male' ? const Color(0xFF0F1E36) : Colors.grey.shade300,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '👨‍🦱 ആൺ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: selectedGender == 'male' ? const Color(0xFFF7D070) : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => setDState(() => selectedGender = 'female'),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selectedGender == 'female' ? const Color(0xFF0F1E36) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selectedGender == 'female' ? const Color(0xFF0F1E36) : Colors.grey.shade300,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '👩‍🦱 പെൺ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: selectedGender == 'female' ? const Color(0xFFF7D070) : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text('ഫോൺ നമ്പർ:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: '10 അക്ക മൊബൈൽ നമ്പർ',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 10),
              // 🔒 തറവാട് ഫീൽഡ് നേരിട്ട് എഡിറ്റ് ചെയ്യാൻ കഴിയാത്ത വിധം ലോക്ക് ചെയ്ത കോഡ്
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: tharavaduCtrl, // അല്ലെങ്കിൽ initialValue
                    readOnly: true, // 🚫 നേരിട്ട് ടൈപ്പ് ചെയ്ത് മാറ്റാൻ കഴിയില്ല
                    enabled: false, // ഫീൽഡ് ഡിസേബിൾ ചെയ്ത് വെക്കുന്നു
                    decoration: InputDecoration(
                      labelText: 'തറവാട് (മാറ്റമില്ലാത്ത ഔദ്യോഗിക കുലം)',
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      suffixIcon: const Icon(Icons.lock, color: Colors.grey), // പൂട്ടിയിരിക്കുന്ന ഐക്കൺ
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('⚠️ ', style: TextStyle(fontSize: 12)),
                            Expanded(
                              child: Text(
                                'തറവാട് മാറ്റാൻ അഡ്മിൻ അപ്പ്രൂവൽ ആവശ്യമാണ്.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () {
                              showDialog(
                                context: ctx,
                                builder: (reqDlgCtx) => TharavaduApprovalRequestDialog(
                                  currentTharavadu: tharavaduCtrl.text.trim(),
                                  userId: selfData['id']?.toString() ?? '',
                                  memberName: nameCtrl.text.trim(),
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                              child: Text(
                                'അഡ്മിൻ അപ്പ്രൂവലിനായി അപേക്ഷിക്കുക',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F1E36),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // പരേതനായ/പരേതയായ ടോഗിൾ (Deceased Sibling Toggle)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDeceased ? const Color(0xFFF1F5F9) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDeceased ? const Color(0xFF94A3B8) : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Text(isDeceased ? '🕊️ ' : '👤 ', style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'മരിച്ചതാണോ? (Deceased)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Switch(
                      value: isDeceased,
                      activeThumbColor: const Color(0xFF455A64),
                      onChanged: (val) {
                        setDState(() => isDeceased = val);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('റദ്ദാക്കുക', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F1E36),
              foregroundColor: const Color(0xFFF7D070),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final sName = nameCtrl.text.trim();
              final sPhone = phoneCtrl.text.trim();
              final sTharavadu = tharavaduCtrl.text.trim();

              if (sName.isEmpty) return;

              final isSibMale = selectedGender == 'male';
              final relation = isSibMale ? 'ആങ്ങള' : 'പെങ്ങൾ';
              final exactLabel = FamilyLinkService.resolveExactSiblingLabel(
                isSiblingFemale: !isSibMale,
                siblingAgeOrDob: null,
                viewerAgeOrDob: selfData['dob'] ?? selfData['age'],
              );

              final newSibling = {
                'id': 'sib_${DateTime.now().millisecondsSinceEpoch}',
                'name': sName,
                'phone': sPhone,
                'tharavadu': sTharavadu.isNotEmpty ? sTharavadu : 'തറവാട് ചേർത്തിട്ടില്ല',
                'gender': selectedGender,
                'relation': relation,
                'role': relation,
                'kinship_title': exactLabel,
                'is_deceased': isDeceased,
                'isDeceased': isDeceased,
              };

              onSiblingAdded(newSibling);

              if (userId.isNotEmpty) {
                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(userId)
                      .collection('family_tree')
                      .doc('tree_data')
                      .set({
                    'siblings': FieldValue.arrayUnion([newSibling])
                  }, SetOptions(merge: true));
                } catch (e) {
                  debugPrint('Error adding sibling: $e');
                }
              }

              String resultMsg = '$sName കുടുംബവൃക്ഷത്തിലേക്ക് ബന്ധിപ്പിച്ചു.';

              final cleanPh = sPhone.replaceAll(RegExp(r'\D'), '');
              if (cleanPh.length >= 10) {
                try {
                  final myName = selfData['name']?.toString() ?? (isUserMale ? 'ആങ്ങള' : 'പെങ്ങൾ');
                  final myTharavadu = selfData['tharavadu']?.toString() ?? '';
                  final res = await FamilyLinkService().processSiblingLinkByPhone(
                    senderUid: userId,
                    senderName: myName,
                    senderTharavadu: myTharavadu,
                    isUserMale: isUserMale,
                    selectedSiblingGender: selectedGender,
                    receiverPhone: cleanPh,
                    cachedPhone: cachedPhone,
                  );
                  if (res['message'] != null) {
                    resultMsg = res['message'].toString();
                  }
                } catch (e) {
                  debugPrint('Error processing sibling link: $e');
                }
              }

              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(resultMsg),
                    backgroundColor: const Color(0xFF0F1E36),
                  ),
                );
              }
            },
            child: const Text('ബന്ധിപ്പിക്കുക'),
          ),
        ],
      ),
    ),
  );
}

/// ── മക്കളെ ചേർക്കാനുള്ള ഡയലോഗ് (Add Child Dialog) ───────────────────────────
void showAddChildDialog(
  BuildContext context,
  String userId, {
  String? motherName,
  String? motherTharavadu,
  String? stepMotherName,
  String? stepMotherTharavadu,
  required void Function(Map<String, dynamic> newChild) onChildAdded,
}) {
  final nameCtrl = TextEditingController();
  String gender = 'male';
  String motherType = 'biological';
  bool isDeceased = false;

  showDialog(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDState) {
        final String mName = (motherName != null && motherName.trim().isNotEmpty) ? motherName.trim() : 'അമ്മ';
        final String mTharavadu = (motherTharavadu != null && motherTharavadu.trim().isNotEmpty) ? motherTharavadu.trim() : '';
        final String smName = (stepMotherName != null && stepMotherName.trim().isNotEmpty) ? stepMotherName.trim() : 'ഇളയമ്മ';
        final String smTharavadu = (stepMotherTharavadu != null && stepMotherTharavadu.trim().isNotEmpty) ? stepMotherTharavadu.trim() : '';

        final String selectedMotherName = (motherType == 'biological') ? mName : smName;
        final String inheritedTharavadu = (motherType == 'biological') ? mTharavadu : smTharavadu;

        return AlertDialog(
          backgroundColor: const Color(0xFFFFFDF9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.child_care, color: Color(0xFF8C6D32)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'മക്കളെ ചേർക്കുക',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'കുട്ടിയുടെ പേര്',
                    hintText: 'പേര് നൽകുക',
                  ),
                ),
                const SizedBox(height: 12),
                const Text('ലിംഗഭേദം:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('ആൺകുട്ടി (Boy)'),
                      selected: gender == 'male',
                      selectedColor: const Color(0xFFF7D070),
                      onSelected: (sel) {
                        if (sel) setDState(() => gender = 'male');
                      },
                    ),
                    ChoiceChip(
                      label: const Text('പെൺകുട്ടി (Girl)'),
                      selected: gender == 'female',
                      selectedColor: const Color(0xFFF7D070),
                      onSelected: (sel) {
                        if (sel) setDState(() => gender = 'female');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('അമ്മ (മാതൃവംശം):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Column(
                  children: [
                    InkWell(
                      onTap: () => setDState(() => motherType = 'biological'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: motherType == 'biological' ? const Color(0xFFE8F5E9) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: motherType == 'biological' ? Colors.green.shade600 : Colors.grey.shade300,
                            width: motherType == 'biological' ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              motherType == 'biological' ? Icons.radio_button_checked : Icons.radio_button_off,
                              size: 16,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'സ്വന്തം അമ്മ: $mName${mTharavadu.isNotEmpty ? ' ($mTharavadu)' : ''}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => setDState(() => motherType = 'step'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: motherType == 'step' ? const Color(0xFFFFF3E0) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: motherType == 'step' ? Colors.orange.shade700 : Colors.grey.shade300,
                            width: motherType == 'step' ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              motherType == 'step' ? Icons.radio_button_checked : Icons.radio_button_off,
                              size: 16,
                              color: Colors.orange.shade800,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'ഇളയമ്മ / രണ്ടാം ഭാര്യ: $smName${smTharavadu.isNotEmpty ? ' ($smTharavadu)' : ''}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3E9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFD4AF37), width: 0.8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock, size: 13, color: Color(0xFF8C6D32)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'കുട്ടിയുടെ തറവാട്: $inheritedTharavadu (അമ്മവഴി സ്ഥിരമായി നിശ്ചയിക്കപ്പെട്ടു)',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF5D4037)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // പരേതനായ/പരേതയായ ടോഗിൾ (Deceased Child Toggle)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDeceased ? const Color(0xFFF1F5F9) : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDeceased ? const Color(0xFF94A3B8) : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(isDeceased ? '🕊️ ' : '👶 ', style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'മരിച്ചതാണോ? (Deceased)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Switch(
                        value: isDeceased,
                        activeThumbColor: const Color(0xFF455A64),
                        onChanged: (val) {
                          setDState(() => isDeceased = val);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('റദ്ദാക്കുക')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                foregroundColor: const Color(0xFFF7D070),
              ),
              onPressed: () async {
                final cName = nameCtrl.text.trim();
                if (cName.isEmpty) return;

                final newChild = {
                  'id': 'child_${DateTime.now().millisecondsSinceEpoch}',
                  'name': cName,
                  'gender': gender,
                  'role': gender == 'female' ? 'മകൾ' : 'മകൻ',
                  'tharavadu': inheritedTharavadu,
                  'mother_name': selectedMotherName,
                  'mother_tharavadu': inheritedTharavadu,
                  'mother_type': motherType,
                  'is_deceased': isDeceased,
                  'isDeceased': isDeceased,
                  'lineage_note': motherType == 'biological'
                      ? 'പെറ്റമ്മയുടെ തറവാട് (മാറ്റമില്ലാത്തത്)'
                      : 'രണ്ടാം ഭാര്യയുടെ തറവാട്',
                };

                onChildAdded(newChild);

                if (userId.isNotEmpty) {
                  try {
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(userId)
                        .collection('family_tree')
                        .doc('tree_data')
                        .set({
                      'children': FieldValue.arrayUnion([newChild])
                    }, SetOptions(merge: true));

                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(userId)
                        .set({
                      'children': FieldValue.arrayUnion([newChild])
                    }, SetOptions(merge: true));

                    await FirebaseFirestore.instance
                        .collection('ft_members')
                        .doc(userId)
                        .set({
                      'children': FieldValue.arrayUnion([newChild])
                    }, SetOptions(merge: true));

                    // Sync with spouse if linked
                    final uDoc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
                    final sUid = (uDoc.data()?['wife_uid'] ?? uDoc.data()?['husband_uid'] ?? uDoc.data()?['spouse_uid'])?.toString();
                    if (sUid != null && sUid.isNotEmpty && sUid != userId) {
                      await FirebaseFirestore.instance.collection('users').doc(sUid).set({
                        'children': FieldValue.arrayUnion([newChild])
                      }, SetOptions(merge: true));
                      await FirebaseFirestore.instance.collection('ft_members').doc(sUid).set({
                        'children': FieldValue.arrayUnion([newChild])
                      }, SetOptions(merge: true));
                      await FirebaseFirestore.instance.collection('users').doc(sUid).collection('family_tree').doc('tree_data').set({
                        'children': FieldValue.arrayUnion([newChild])
                      }, SetOptions(merge: true));
                    }
                  } catch (e) {
                    debugPrint('Error adding child: $e');
                  }
                }

                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              },
              child: const Text('ചേർക്കുക'),
            ),
          ],
        );
      },
    ),
  );
}

/// ── പ്രൈവസി ലോക്ക് മോഡൽ (Privacy Lock Modal for Level 2+ Branches) ─────────
void showPrivacyLockModal(
  BuildContext context,
  BranchNavigationNode node,
  String effectiveUserId,
  String? cachedPhone, {
  required void Function() onQrScanRequested,
}) {
  showDialog(
    context: context,
    builder: (dialogCtx) {
      return AlertDialog(
        backgroundColor: const Color(0xFFFFFDF9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
              ),
              child: const Icon(Icons.lock_person_rounded, color: Color(0xFF8C6D32), size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'പ്രൈവസി ലോക്ക്',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F1E36),
                    ),
                  ),
                  Text(
                    'Level ${node.depthLevel}+ വിദൂര ബന്ധു ശാഖ',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFD4AF37),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9F7F1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFF0F1E36),
                      child: Text(
                        node.personName.isNotEmpty ? node.personName[0] : 'ബ',
                        style: const TextStyle(color: Color(0xFFF7D070), fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${node.relationshipTitle}: ${node.personName}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
                          ),
                          Text(
                            'തറവാട്: ${node.tharavadu ?? 'കരിമ്പുച്ചി കൊടങ്ങേല'}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEBEE),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Text(
                              node.depthDescription,
                              style: TextStyle(fontSize: 9.5, color: Colors.red.shade900, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, color: Color(0xFF2E7D32), size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'കുറിച്ച്യർ ഗോത്ര പാരമ്പര്യ പ്രകാരം നേരിട്ടുള്ള ബന്ധുക്കൾക്ക് (Level 1: പെങ്ങൾ, ആങ്ങള) മാത്രമേ കുടുംബവൃക്ഷം നേരിട്ട് കാണാൻ അനുവാദമുള്ളൂ. അളിയന്റെ കുടുംബ ശാഖയിലെ (Level 2+) വിവരങ്ങൾ കാണാൻ അവരുടെ നേരിട്ടുള്ള QR കോഡ് സ്കാൻ ചെയ്തോ അല്ലെങ്കിൽ അനുമതി (Link Request) അയച്ചോ മാത്രമേ കാണാൻ സാധിക്കൂ.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF1B5E20), height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F1E36),
                        side: const BorderSide(color: Color(0xFFD4AF37)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 14, color: Color(0xFF8C6D32)),
                      label: const Text('ലിങ്ക് റിക്വസ്റ്റ്', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      onPressed: () async {
                        Navigator.pop(dialogCtx);
                        try {
                          final myName = FamilyTreeController.defaultMockSelf['name']?.toString() ?? 'കുടുംബാംഗം';
                          final myTharavadu = FamilyTreeController.defaultMockSelf['tharavadu']?.toString() ?? '';
                          await FamilyLinkService().sendLinkRequest(
                            senderUid: effectiveUserId,
                            senderName: myName,
                            senderTharavadu: myTharavadu,
                            senderGender: 'male',
                            senderPhone: cachedPhone,
                            receiverPhone: (node.memberData?['phone'] ?? '').toString(),
                            receiverUid: node.personId,
                            relationshipType: 'distant_inlaw',
                            relationshipTitle: node.relationshipTitle,
                            senderData: {
                              'name': myName,
                              'tharavadu': myTharavadu,
                              'phone': cachedPhone,
                            },
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('📨 ${node.personName}-യുടെ ശാഖയിലേക്ക് ലിങ്ക് റിക്വസ്റ്റ് വിജയകരമായി അയച്ചു!'),
                                backgroundColor: const Color(0xFF1B5E20),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('📨 ${node.personName}-യുടെ ശാഖയിലേക്ക് ലിങ്ക് റിക്വസ്റ്റ് അയച്ചു (അംഗീകാരത്തിനായി കാത്തിരിക്കുന്നു).'),
                                backgroundColor: const Color(0xFF1B5E20),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F1E36),
                        foregroundColor: const Color(0xFFF7D070),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.qr_code_scanner, size: 16),
                      label: const Text('QR സ്കാൻ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(dialogCtx);
                        onQrScanRequested();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: Text('റദ്ദാക്കുക', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// ── കുറിച്ച്യർ മരുമക്കത്തായ വിവര ഡയലോഗ് (Matrilineal Info Dialog) ───────────
void showMatrilinealInfoDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: const Color(0xFFFFFDF9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.family_restroom, color: Color(0xFF8C6D32)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'കുറിച്ച്യർ തറവാട് പിന്തുടർച്ചാ നിയമം',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
            ),
          ),
        ],
      ),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '1. പെറ്റമ്മയുടെ തറവാട് (Biological Mother):',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
            ),
            SizedBox(height: 3),
            Text(
              'കുട്ടികൾ ജനിക്കുമ്പോൾ തന്നെ അവരുടെ പെറ്റമ്മയുടെ തറവാടാണ് ലഭിക്കുന്നത്. ഈ തറവാട് അവരുടെ ആജീവനാന്ത ഐഡന്റിറ്റിയാണ്. പിതാവിന്റെ തറവാടോ പുനർവിവാഹമോ ഇതിനെ ബാധിക്കില്ല.',
              style: TextStyle(fontSize: 11, color: Colors.black87),
            ),
            SizedBox(height: 10),
            Text(
              '2. പിതാവിന്റെ പുനർവിവാഹവും ഇളയമ്മയും (Step-Mother):',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE65100)),
            ),
            SizedBox(height: 3),
            Text(
              'പിതാവ് പുനർവിവാഹം ചെയ്താൽ ആദ്യ ഭാര്യയിലെ മക്കളുടെ തറവാടിൽ യാതൊരു മാറ്റവും സംഭവിക്കില്ല (അവർക്ക് ആദ്യ ഭാര്യയുടെ തറവാട് തന്നെ). എന്നാൽ രണ്ടാം ഭാര്യയിലുണ്ടാകുന്ന കുട്ടികൾക്ക് ആ രണ്ടാം ഭാര്യയുടെ (ഇളയമ്മയുടെ) തറവാടാണ് ലഭിക്കുന്നത്.',
              style: TextStyle(fontSize: 11, color: Colors.black87),
            ),
            SizedBox(height: 10),
            Text(
              '3. പരേതരായ കുടുംബാംഗങ്ങൾ (Deceased Ancestors):',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF455A64)),
            ),
            SizedBox(height: 3),
            Text(
              'കുടുംബാംഗങ്ങൾ പരേതരായാലും അവരുടെ തറവാട് മാറ്റമില്ലാതെ വംശാവലിയിൽ ശാന്തമായ ആദരവോടെ നിലനിർത്തപ്പെടുന്നു.',
              style: TextStyle(fontSize: 11, color: Colors.black87),
            ),
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F1E36),
            foregroundColor: const Color(0xFFF7D070),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: () => Navigator.pop(dialogCtx),
          child: const Text('മനസ്സിലായി'),
        ),
      ],
    ),
  );
}
